package com.basecamp.sdk

import com.basecamp.sdk.generated.attachments
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.generated.services.CreateTodoBody
import com.basecamp.sdk.generated.services.UpdateProjectBody
import com.basecamp.sdk.services.BaseService
import io.ktor.client.engine.mock.*
import io.ktor.client.network.sockets.ConnectTimeoutException
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.*
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC.md §13 "Read-Your-Writes Tokens": the jar, what reads carry, and `require`. */
class FreshAfterTest {

    private val json = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    private fun headers(vararg pairs: Pair<String, String>): Headers = Headers.build {
        append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
        pairs.forEach { (name, value) -> append(name, value) }
    }

    private fun projectJson(id: Long = 1, name: String = "P") = """{
        "id": $id, "status": "active", "name": "$name",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/12345/projects/$id.json",
        "app_url": "https://3.basecamp.com/12345/projects/$id", "people": {"team": {"count": 0, "sample": []}}
    }"""

    private fun client(handler: MockRequestHandler): BasecampClient = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine(handler)
    }

    // -- The jar --

    @Test
    fun aTokenLivesFifteenSeconds() {
        val client = client { respondOk() }
        var t = 1_000L
        client.freshAfter.now = { t }
        client.freshAfter.absorb("v1.a")
        t += 14_999
        assertEquals(listOf("v1.a"), client.freshAfter.tokens())
        t += 1
        assertEquals(emptyList(), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun theJarKeepsTheNewestFourTokens() {
        val client = client { respondOk() }
        listOf("v1.a", "v1.b", "v1.c", "v1.d", "v1.e").forEach(client.freshAfter::absorb)
        assertEquals(listOf("v1.b", "v1.c", "v1.d", "v1.e"), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun absorbTokensAndClear() {
        val client = client { respondOk() }
        val jar = client.freshAfter
        jar.absorb("v1.a")
        jar.absorb("v1.b")
        jar.absorb("v1.a") // an equal token replaces the older entry
        assertEquals(listOf("v1.b", "v1.a"), jar.tokens())
        jar.clear()
        assertEquals(emptyList(), jar.tokens())
        client.close()
    }

    @Test
    fun absorbRefusesATokenOutsideTheGrammar() {
        val client = client { respondOk() }
        for (bad in listOf("", "has space", "a,b", "x".repeat(513), "é")) {
            assertFailsWith<BasecampException.Usage>(bad) { client.freshAfter.absorb(bad) }
        }
        client.freshAfter.absorb("x".repeat(512))
        assertEquals(1, client.freshAfter.tokens().size)
        client.close()
    }

    // -- What a read carries --

    @Test
    fun aReadCarriesLiveTokensOldestFirstWithNoCache() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson(), HttpStatusCode.OK, json)
        }
        client.freshAfter.absorb("v1.a")
        client.freshAfter.absorb("v1.b")
        client.forAccount("12345").projects.get(1)
        assertEquals(listOf("v1.a, v1.b"), sent.single().headers.getAll("Fresh-After"))
        assertEquals(listOf("no-cache"), sent.single().headers.getAll(HttpHeaders.CacheControl))
        client.close()
    }

    @Test
    fun aReadWithNoLiveTokenCarriesNothing() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson(), HttpStatusCode.OK, json)
        }
        client.forAccount("12345").projects.get(1)
        assertNull(sent.single().headers["Fresh-After"])
        assertNull(sent.single().headers[HttpHeaders.CacheControl])
        client.close()
    }

    @Test
    fun theHeaderDropsTheOldestPast2048Bytes() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson(), HttpStatusCode.OK, json)
        }
        // Four 512-byte tokens join to 2,054 bytes: the oldest goes.
        val tokens = listOf('a', 'b', 'c', 'd').map { c -> c.toString().repeat(512) }
        tokens.forEach(client.freshAfter::absorb)
        client.forAccount("12345").projects.get(1)
        assertEquals(tokens.drop(1).joinToString(", "), sent.single().headers["Fresh-After"])
        assertEquals(4, client.freshAfter.tokens().size, "the cap trims the header, not the jar")
        client.close()
    }

    @Test
    fun omitCarriesNoTokensButStillCaptures() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.read"))
        }
        client.freshAfter.absorb("v1.a")
        client.forAccount("12345").projects.get(1, RequestOptions.with(FreshnessMode.Key, FreshnessMode.Omit))
        assertNull(sent.single().headers["Fresh-After"])
        assertNull(sent.single().headers[HttpHeaders.CacheControl])
        // Captured beside v1.a: a newer token replaces no older one.
        assertEquals(listOf("v1.a", "v1.read"), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun aWriteCarriesNoTokens() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson(), HttpStatusCode.OK, json)
        }
        client.freshAfter.absorb("v1.a")
        client.forAccount("12345").projects.update(1, UpdateProjectBody(name = "P"))
        assertNull(sent.single().headers["Fresh-After"])
        client.close()
    }

    // -- Capture --

    @Test
    fun aTokenIsCapturedEvenWhenTheBodyFailsToArrive() = runTest {
        val client = client {
            val cut = io.ktor.utils.io.ByteChannel()
            cut.cancel(kotlinx.io.IOException("connection reset mid-body"))
            respond(cut, HttpStatusCode.OK, headers("Fresh-After" to "v1.written"))
        }
        assertFailsWith<BasecampException> { client.forAccount("12345").projects.update(1, UpdateProjectBody(name = "P")) }
        assertEquals(listOf("v1.written"), client.freshAfter.tokens(), "the headers arrived: the write's token is kept")
        client.close()
    }

    @Test
    fun serialWritesKeepEachToken() = runTest {
        var n = 0
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.w${++n}")) }
        val projects = client.forAccount("12345").projects
        projects.update(1, UpdateProjectBody(name = "P"))
        projects.update(1, UpdateProjectBody(name = "P"))
        assertEquals(listOf("v1.w1", "v1.w2"), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun twoOverlappingWritesAnsweredInReverseOrderKeepBothTokens() = runTest {
        val firstArrived = CompletableDeferred<Unit>()
        val secondAnswered = CompletableDeferred<Unit>()
        val client = client { request ->
            val body = (request.body as io.ktor.http.content.OutgoingContent.ByteArrayContent).bytes().decodeToString()
            if ("first" in body) {
                firstArrived.complete(Unit)
                secondAnswered.await()
                respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.first"))
            } else {
                firstArrived.await()
                respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.second"))
                    .also { secondAnswered.complete(Unit) }
            }
        }
        val projects = client.forAccount("12345").projects
        val first = async { projects.update(1, UpdateProjectBody(name = "first")) }
        val second = async { projects.update(1, UpdateProjectBody(name = "second")) }
        first.await()
        second.await()
        // Both were built before either token arrived: neither covers the other.
        assertEquals(setOf("v1.first", "v1.second"), client.freshAfter.tokens().toSet())
        client.close()
    }

    @Test
    fun aTokenFromACacheOnlyReadIsNeverCaptured() = runTest {
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.cached")) }
        runCatching {
            client.forAccount("12345").projects.get(1, RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly))
        }
        assertEquals(emptyList(), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun aMalformedOrRepeatedFreshAfterIsIgnored() = runTest {
        var reply = 0
        val client = client {
            reply++
            val h = when (reply) {
                1 -> headers("Fresh-After" to "has space")
                else -> headers("Fresh-After" to "v1.a", "Fresh-After" to "v1.b")
            }
            respond(projectJson(), HttpStatusCode.OK, h)
        }
        val projects = client.forAccount("12345").projects
        projects.update(1, UpdateProjectBody(name = "P"))
        projects.update(1, UpdateProjectBody(name = "P"))
        assertEquals(emptyList(), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun anUnrecognisedFreshnessDropsNothing() = runTest {
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Freshness" to "invalid")) }
        client.freshAfter.absorb("v1.a")
        client.freshAfter.absorb("v1.b")
        client.forAccount("12345").projects.get(1)
        assertEquals(listOf("v1.a", "v1.b"), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun aResponseFromAnotherOriginIsNeitherCapturedNorJudged() = runTest {
        // An app executor that followed a redirect off the API origin reports
        // where the answer came from: that answer tells the client nothing.
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { _ ->
                ExecutorResponse(
                    200,
                    headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Fresh-After" to listOf("v1.foreign"),
                    ),
                    projectJson().encodeToByteArray(),
                    url = "https://storage.example.com/12345/projects/1.json",
                )
            }
        }
        client.freshAfter.absorb("v1.a")
        val projects = client.forAccount("12345").projects
        projects.update(1, UpdateProjectBody(name = "P"))
        projects.get(1)
        assertEquals(listOf("v1.a"), client.freshAfter.tokens())
        client.close()
    }

    @Test
    fun accountClientsShareOneJar() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            if (request.method == HttpMethod.Put) {
                respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.w"))
            } else {
                respond(projectJson(), HttpStatusCode.OK, json)
            }
        }
        client.forAccount("12345").projects.update(1, UpdateProjectBody(name = "P"))
        client.forAccount("67890").projects.get(1)
        assertEquals("v1.w", sent.last().headers["Fresh-After"])
        client.close()
    }

    // -- require --

    private val require = RequestOptions.with(FreshnessMode.Key, FreshnessMode.Require)

    @Test
    fun requirePassesAFreshRead() = runTest {
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Freshness" to "fresh")) }
        assertEquals(1L, client.forAccount("12345").projects.get(1, require).id)
        client.close()
    }

    @Test
    fun requireCountsACallersOnlyIfCachedAsUnknown() = runTest {
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Freshness" to "fresh", "Fresh-After" to "v1.cached")) }
        val e = assertFailsWith<NotConfirmedException> {
            client.forAccount("12345").projects.get(1, require.withHeader("Cache-Control", "only-if-cached"))
        }
        assertEquals("unknown", e.freshness, "a cache's answer confirms nothing, whatever it says")
        assertEquals(emptyList(), client.freshAfter.tokens(), "nor is its token a new write")
        client.close()
    }

    // A caller's only-if-cached makes the read cache-only (SPEC §13 "Attach"):
    // it carries no Fresh-After, whatever the jar holds, or an executor that
    // treats a token-bearing read as network-only would go to the origin.
    private val callerOnlyIfCached = listOf(
        "Cache-Control" to "only-if-cached",
        "cache-control" to "max-stale=60, Only-If-Cached",
    )

    @Test
    fun aCallersOnlyIfCachedReadCarriesNoFreshAfter() = runTest {
        for ((name, value) in callerOnlyIfCached) {
            val sent = mutableListOf<HttpRequestData>()
            val client = client { request ->
                sent += request
                if (request.method == HttpMethod.Put) {
                    respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.w"))
                } else {
                    respond(projectJson(), HttpStatusCode.OK, json)
                }
            }
            val account = client.forAccount("12345")
            account.projects.update(1, UpdateProjectBody(name = "P"))
            account.projects.get(1, RequestOptions.Default.withHeader(name, value))
            assertNull(sent.last().headers["Fresh-After"], "$name: $value")
            assertEquals(value, sent.last().headers[HttpHeaders.CacheControl], "the caller's Cache-Control, not no-cache")
            account.projects.get(1)
            assertEquals("v1.w", sent.last().headers["Fresh-After"], "the jar is still live for a plain read")
            client.close()
        }
    }

    @Test
    fun underAnAppExecutorACallersOnlyIfCachedReadCarriesNoFreshAfter() = runTest {
        for ((name, value) in callerOnlyIfCached) {
            val seen = mutableListOf<ExecutorRequest>()
            val client = testBasecampClient {
                accessToken("test-token")
                executor = RequestExecutor { request ->
                    seen += request
                    val token = if (request.method == HttpMethod.Put) listOf("Fresh-After" to listOf("v1.w")) else emptyList()
                    ExecutorResponse(
                        200,
                        headersOf(HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()), *token.toTypedArray()),
                        projectJson().encodeToByteArray(),
                    )
                }
            }
            val account = client.forAccount("12345")
            account.projects.update(1, UpdateProjectBody(name = "P"))
            account.projects.get(1, RequestOptions.Default.withHeader(name, value))
            assertNull(seen.last().headers["Fresh-After"], "$name: $value")
            assertEquals(value, seen.last().headers[HttpHeaders.CacheControl])
            account.projects.get(1)
            assertEquals("v1.w", seen.last().headers["Fresh-After"], "the jar is still live for a plain read")
            client.close()
        }
    }

    // Only a GET or HEAD can be cache-only (SPEC §13): a write carrying a
    // caller's only-if-cached still reached the origin, so its answer's token
    // is captured and its 2xx says what it says about key support. The
    // header still goes out as the caller set it.
    private val writeTodoJson = """{
        "id": 7, "content": "T", "completed": false,
        "status": "active", "title": "T", "type": "Todo",
        "visible_to_clients": false, "inherits_status": true,
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/12345/buckets/1/todos/7.json",
        "app_url": "https://3.basecamp.com/12345/buckets/1/todos/7",
        "creator": {"id": 1, "name": "Test", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "parent": {"id": 2, "title": "Todolist", "type": "Todolist", "url": "https://3.basecampapi.com/12345/buckets/1/todolists/2.json", "app_url": "https://3.basecamp.com/12345/buckets/1/todolists/2"},
        "description_attachments": []
    }"""

    /** Sends a PUT, then two POSTs (the first answered honoured, the second not), each with a caller's only-if-cached. */
    private suspend fun writesWithOnlyIfCached(client: BasecampClient, sentCacheControl: () -> List<String?>) {
        val account = client.forAccount("12345")
        val options = RequestOptions.Default.withHeader("Cache-Control", "only-if-cached")
        account.projects.update(1, UpdateProjectBody(name = "P"), options)
        assertEquals(listOf("v1.put"), client.freshAfter.tokens(), "a PUT's token is captured whatever its Cache-Control")
        account.todos.create(2, CreateTodoBody(content = "T"), options)
        assertEquals(listOf("v1.put", "v1.post1"), client.freshAfter.tokens(), "so is a POST's")
        assertTrue(account.httpClient.idempotency.honoured, "an honoured header on a write's answer counts")
        account.todos.create(2, CreateTodoBody(content = "T"), options)
        assertEquals(IdempotencySupport.State.NotHonoured, account.httpClient.idempotency.current, "and a write's 2xx without it withdraws support")
        assertEquals(listOf("only-if-cached", "only-if-cached", "only-if-cached"), sentCacheControl(), "the caller's header goes out unchanged")
    }

    private fun writeAnswer(method: HttpMethod, posts: Int): Pair<String, List<Pair<String, String>>> = when {
        method == HttpMethod.Put -> projectJson() to listOf("Fresh-After" to "v1.put")
        posts == 1 -> writeTodoJson to listOf("Fresh-After" to "v1.post1", "Idempotency-Key-Honored" to "?1")
        else -> writeTodoJson to emptyList()
    }

    @Test
    fun aWriteCarryingACallersOnlyIfCachedStillCapturesItsTokenAndKeySupport() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var posts = 0
        val client = client { request ->
            sent += request
            if (request.method == HttpMethod.Post) posts++
            val (body, extra) = writeAnswer(request.method, posts)
            respond(body, if (request.method == HttpMethod.Post) HttpStatusCode.Created else HttpStatusCode.OK, headers(*extra.toTypedArray()))
        }
        writesWithOnlyIfCached(client) { sent.map { it.headers[HttpHeaders.CacheControl] } }
        client.close()
    }

    @Test
    fun underAnAppExecutorAWriteCarryingACallersOnlyIfCachedStillCapturesItsTokenAndKeySupport() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        var posts = 0
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                if (request.method == HttpMethod.Post) posts++
                val (body, extra) = writeAnswer(request.method, posts)
                ExecutorResponse(
                    if (request.method == HttpMethod.Post) 201 else 200,
                    headers(*extra.toTypedArray()),
                    body.encodeToByteArray(),
                )
            }
        }
        writesWithOnlyIfCached(client) { seen.map { it.headers[HttpHeaders.CacheControl] } }
        client.close()
    }

    @Test
    fun aReadWhoseOnlyIfCachedComesFromConfigureIsCacheOnly() = runTest {
        // Cache-only as the request was sent (SPEC §13): the stub stands in for
        // a cache answering only-if-cached with a stored response, whose old
        // headers confirm nothing and tell the client nothing.
        val client = client { request ->
            assertEquals("only-if-cached", request.headers[HttpHeaders.CacheControl])
            respond(
                projectJson(), HttpStatusCode.OK,
                headers("Freshness" to "fresh", "Fresh-After" to "v1.stored", "Idempotency-Key-Honored" to "?1"),
            )
        }
        client.freshAfter.absorb("v1.mine")
        val options = require.withConfigure { headers[HttpHeaders.CacheControl] = "only-if-cached" }
        val e = assertFailsWith<NotConfirmedException> { client.forAccount("12345").projects.get(1, options) }
        assertEquals("unknown", e.freshness)
        assertEquals(listOf("v1.mine"), client.freshAfter.tokens(), "the jar is unchanged")
        assertTrue(client.forAccount("12345").httpClient.idempotency.unknown, "support is unchanged")
        client.close()
    }

    @Test
    fun requireFailsAStaleOrUnmarkedReadOnce() = runTest {
        for ((freshness, expected) in listOf("stale" to "stale", "invalid" to "unknown", null to "unknown", "Fresh" to "unknown")) {
            var requests = 0
            val client = client {
                requests++
                respond(projectJson(), HttpStatusCode.OK, if (freshness == null) json else headers("Freshness" to freshness))
            }
            val e = assertFailsWith<NotConfirmedException> { client.forAccount("12345").projects.get(1, require) }
            assertEquals(expected, e.freshness)
            assertEquals(200, e.httpStatus)
            assertEquals("not_confirmed", e.code)
            assertEquals(7, e.exitCode, "api_error's exit code")
            assertEquals(false, e.retryable)
            assertEquals(1, requests, "a not-confirmed read is never resent")
            client.close()
        }
    }

    @Test
    fun requireCountsAnOffOriginFreshAsUnknown() = runTest {
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { _ ->
                ExecutorResponse(
                    200,
                    headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Freshness" to listOf("fresh"),
                    ),
                    projectJson().encodeToByteArray(),
                    url = "https://replica.example.com/12345/projects/1.json",
                )
            }
        }
        val e = assertFailsWith<NotConfirmedException> { client.forAccount("12345").projects.get(1, require) }
        assertEquals("unknown", e.freshness)
        client.close()
    }

    @Test
    fun requireOnAWalkFailsOnTheFirstNonFreshPage() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            if (request.url.parameters["page"] == null) {
                respond(
                    "[${projectJson(1)}]", HttpStatusCode.OK,
                    headers(
                        "Freshness" to "fresh",
                        "Link" to "<https://3.basecampapi.com/12345/projects.json?page=2>; rel=\"next\"",
                    ),
                )
            } else {
                respond("[${projectJson(2)}]", HttpStatusCode.OK, headers("Freshness" to "stale"))
            }
        }
        val e = assertFailsWith<NotConfirmedException> { client.forAccount("12345").projects.list(requestOptions = require) }
        assertEquals("stale", e.freshness)
        assertEquals(2, sent.size)
        assertTrue(sent.all { it.method == HttpMethod.Get })
        client.close()
    }
}

/** SPEC.md §13 "Idempotency Keys": the key, per-origin support, Gate 2, the probe and the refusals. */
class IdempotencyKeyTest {

    private fun todoJson(id: Long = 7) = """{
        "id": $id, "content": "T", "completed": false,
        "status": "active", "title": "T", "type": "Todo",
        "visible_to_clients": false, "inherits_status": true,
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/1/buckets/1/todos/$id.json",
        "app_url": "https://3.basecamp.com/1/buckets/1/todos/$id",
        "creator": {"id": 1, "name": "Test", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "parent": {"id": 2, "title": "Todolist", "type": "Todolist", "url": "https://3.basecampapi.com/1/buckets/1/todolists/2.json", "app_url": "https://3.basecamp.com/1/buckets/1/todolists/2"},
        "description_attachments": []
    }"""

    private val personJson = """{"id": 1, "name": "Test", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"}"""

    private val projectJson = """{
        "id": 3, "status": "active", "name": "P",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/1/projects/3.json", "app_url": "https://3.basecamp.com/1/projects/3", "people": {"team": {"count": 0, "sample": []}}
    }"""

    private val v7Key = Regex("\"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\"")

    private val honoured = "Idempotency-Key-Honored" to "?1"

    private fun h(vararg pairs: Pair<String, String>): Headers = Headers.build {
        append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
        pairs.forEach { (name, value) -> append(name, value) }
    }

    private fun refusal(code: String) = """{"error":"Idempotency refusal","code":"$code"}"""

    private fun client(handler: MockRequestHandler): BasecampClient = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine(handler)
    }

    private fun MockRequestHandleScope.created() = respond(todoJson(), HttpStatusCode.Created, h())

    private val body = CreateTodoBody(content = "T")

    private fun keyOf(request: HttpRequestData): String? = request.headers["Idempotency-Key"]

    // -- The key --

    @Test
    fun aMintedKeyIsAVersion7UuidCarryingItsMintTime() {
        val ms = 0x0190f3c27b1eL
        assertEquals("\"0190f3c2-7b1e-7fff-bfff-ffffffffffff\"", IdempotencyKeys.mint(ms, ByteArray(10) { -1 }))
        assertEquals("\"0190f3c2-7b1e-7000-8000-000000000000\"", IdempotencyKeys.mint(ms, ByteArray(10)))
        // Only the version nibble and the variant's two bits replace random bits.
        assertEquals("\"0190f3c2-7b1e-7234-9678-9abcdef01234\"",
            IdempotencyKeys.mint(ms, byteArrayOf(0x12, 0x34, 0x56, 0x78, 0x9a.toByte(), 0xbc.toByte(), 0xde.toByte(), 0xf0.toByte(), 0x12, 0x34)))
        val minted = IdempotencyKeys.mint(nowMillis = 1_700_000_000_123L)
        assertTrue(v7Key.matches(minted), minted)
        assertEquals(1_700_000_000_123L, minted.substring(1, 9).plus(minted.substring(10, 14)).toLong(16))
    }

    @Test
    fun aCreateCarriesAMintedKeyAndA503IsFinalWhileSupportIsUnknown() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond("unavailable", HttpStatusCode.ServiceUnavailable)
        }
        val before = currentWallMillis()
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        val after = currentWallMillis()
        assertEquals(1, sent.size, "no retry and no probe: a 503 is an answer the server gave on purpose")
        val key = sent.single().headers.getAll("Idempotency-Key")!!.single()
        assertTrue(v7Key.matches(key), "minted key: $key")
        assertTrue(key.substring(1, 9).plus(key.substring(10, 14)).toLong(16) in before..after, "minted at the call's first send")
        assertEquals(key, e.idempotencyKey)
        client.close()
    }

    @Test
    fun readsIdempotentPostsAndPutsCarryNoKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            if (request.method == HttpMethod.Put) respond(projectJson, HttpStatusCode.OK, h()) else respond("", HttpStatusCode.NoContent)
        }
        client.forAccount("1").todos.complete(7)
        client.forAccount("1").projects.update(3, UpdateProjectBody(name = "P"))
        assertEquals(listOf(null, null), sent.map { keyOf(it) })
        client.close()
    }

    /** An app's own service, for an endpoint the SDK has no method for. */
    private class WidgetsService(account: AccountClient) : BaseService(account) {
        suspend fun create(): String =
            request(OperationInfo("Widgets", "CreateWidget", "widget", isMutation = true), { httpPost("/widgets.json", "{}") }) { it }

        suspend fun unnamed(): String =
            request(OperationInfo("Widgets", "", "widget", isMutation = true), { httpPost("/widgets.json", "{}") }) { it }
    }

    @Test
    fun aCreateTheAppNamesItselfIsKeyedLikeAnyOther() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                2 -> respond(projectJson, HttpStatusCode.OK, h(honoured))
                3 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                else -> respond("{}", HttpStatusCode.Created, h(honoured))
            }
        }
        val widgets = WidgetsService(client.forAccount("1"))
        val e = assertFailsWith<BasecampException.Api> { widgets.create() }
        assertEquals(1, sent.size, "sent once while support is unknown")
        assertTrue(v7Key.matches(keyOf(sent[0])!!))
        assertEquals(keyOf(sent[0]), e.idempotencyKey)
        client.forAccount("1").projects.get(3)
        widgets.create()
        assertEquals(4, sent.size, "retried its 503 once the origin honours keys")
        assertEquals(keyOf(sent[2]), keyOf(sent[3]))
        widgets.unnamed()
        assertNull(keyOf(sent[4]), "a POST with no operation name carries no key")
        client.close()
    }

    @Test
    fun anAppsOwnExecutorGetsTheKeyOfACreateTheAppNamesItself() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            executor = RequestExecutor { request ->
                seen += request
                ExecutorResponse(201, h(honoured), "{}".encodeToByteArray())
            }
        }
        val widgets = WidgetsService(client.forAccount("1"))
        repeat(2) { widgets.create() }
        assertTrue(seen.all { v7Key.matches(it.headers["Idempotency-Key"]!!) })
        assertEquals(listOf(false, true), seen.map { it.idempotent }, "safe to resend once the origin honours keys")
        client.close()
    }

    // -- Support, per origin --

    @Test
    fun anHonouredOriginRetriesUnderOneKeyPerCallAndAccountClientsShareIt() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(projectJson, HttpStatusCode.OK, h(honoured))
                2 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                3 -> respond(todoJson(), HttpStatusCode.Created, h(honoured))
                else -> respond(todoJson(), HttpStatusCode.Created, h(honoured))
            }
        }
        client.forAccount("1").projects.get(3)
        // Another account client of the same client: the support is the client's.
        client.forAccount("2").todos.create(2, body)
        client.forAccount("2").todos.create(2, body)
        assertEquals(4, sent.size, "the first create retried its 503")
        assertEquals(keyOf(sent[1]), keyOf(sent[2]), "one key on every attempt of a call")
        assertNotEquals(keyOf(sent[2]), keyOf(sent[3]), "a new key for the next call")
        client.close()
    }

    @Test
    fun a2xxWithoutTheHeaderWithdrawsSupport() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(projectJson, HttpStatusCode.OK, h(honoured))
                2 -> respond(projectJson, HttpStatusCode.OK, h())
                else -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
            }
        }
        client.forAccount("1").projects.get(3)
        client.forAccount("1").projects.get(3)
        assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertEquals(3, sent.size, "not honoured any more: the 503 is final")
        client.close()
    }

    @Test
    fun anErrorStatusWithoutTheHeaderChangesNothing() = runTest {
        var n = 0
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(projectJson, HttpStatusCode.OK, h(honoured))
                2 -> respond("{}", HttpStatusCode.NotFound, h())
                3 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                else -> created()
            }
        }
        client.forAccount("1").projects.get(3)
        assertFailsWith<BasecampException.NotFound> { client.forAccount("1").projects.get(3) }
        client.forAccount("1").todos.create(2, body)
        assertEquals(4, sent.size, "still honoured: the create retried its 503")
        client.close()
    }

    @Test
    fun aNotModifiedSetsSupportWithTheHeaderAndWithdrawsNothingWithout() = runTest {
        val client = client { request ->
            if (request.headers["X-Step"] == "1") respond("", HttpStatusCode.NotModified, h(honoured))
            else respond("", HttpStatusCode.NotModified, h())
        }
        val http = client.forAccount("1").httpClient
        val url = "${client.config.baseUrl}/1/projects/3.json"
        assertTrue(http.idempotency.unknown)
        http.requestWithRetry(HttpMethod.Get, url, requestOptions = RequestOptions.Default.withHeader("X-Step", "1"))
        assertTrue(http.idempotency.honoured, "a 304 carrying ?1 sets support")
        http.requestWithRetry(HttpMethod.Get, url)
        assertTrue(http.idempotency.honoured, "a 304 without the header is not a 2xx: it withdraws nothing")
        client.close()
    }

    @Test
    fun aResponseFromAnotherOriginTellsNothing() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                ExecutorResponse(
                    201, h(honoured), todoJson().encodeToByteArray(),
                    url = "https://elsewhere.example.com/1/todolists/2/todos.json",
                )
            }
        }
        val todos = client.forAccount("1").todos
        todos.create(2, body)
        todos.create(2, body)
        assertEquals(listOf(false, false), seen.map { it.idempotent })
        client.close()
    }

    @Test
    fun underAnAppExecutorAKeyedCreateIsIdempotentWhileHonouredWithItsRetryBlock() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        var n = 0
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                when (++n) {
                    1 -> ExecutorResponse(201, h(), todoJson().encodeToByteArray())
                    // A revalidated 2xx is a 304 answered with a stored response's
                    // headers: honoured by its own header, withdrawing nothing without one.
                    2 -> ExecutorResponse(200, h(honoured), projectJson.encodeToByteArray())
                    3 -> ExecutorResponse(200, h(), projectJson.encodeToByteArray(), notModified = true)
                    else -> ExecutorResponse(201, h(), todoJson().encodeToByteArray())
                }
            }
        }
        val account = client.forAccount("1")
        account.todos.create(2, body)
        account.projects.get(3)
        account.projects.get(3)
        account.todos.create(2, body)
        assertEquals(false, seen[0].idempotent)
        assertEquals(1, seen[0].retryPolicy.maxAttempts)
        assertEquals(true, seen[3].idempotent)
        assertTrue(seen[3].retryPolicy.maxAttempts > 1, "the operation's declared retry block")
        assertEquals(setOf(429, 503), seen[3].retryPolicy.retryOn)
        assertTrue(v7Key.matches(seen[3].headers["Idempotency-Key"]!!))
        client.close()
    }

    // -- A configure hook may not touch the key (SPEC §13 "The key is the SDK's, not configure's") --

    private fun assertKeyRefusal(e: BasecampException.Usage, what: String) =
        assertEquals("Request options configure may not add, remove or change the Idempotency-Key", e.message, what)

    private val removeKey: io.ktor.client.request.HttpRequestBuilder.() -> Unit = { headers.remove("Idempotency-Key") }
    private val replaceKey: io.ktor.client.request.HttpRequestBuilder.() -> Unit = { headers["Idempotency-Key"] = "\"theirs\"" }
    private val addKeyIfAbsent: io.ktor.client.request.HttpRequestBuilder.() -> Unit = {
        if (headers["Idempotency-Key"] == null) headers["Idempotency-Key"] = "\"theirs\""
    }

    @Test
    fun aConfigureThatRemovesOrReplacesTheKeyIsRefusedBeforeAnythingIsSent() = runTest {
        val recase: io.ktor.client.request.HttpRequestBuilder.() -> Unit = {
            val key = headers["Idempotency-Key"]!!
            headers.remove("Idempotency-Key")
            headers["idempotency-key"] = key.uppercase()
        }
        for ((how, change) in listOf("removed" to removeKey, "replaced" to replaceKey, "re-cased" to recase)) {
            // Whatever the origin's support: honoured by a read first, or unknown.
            for (honouredFirst in listOf(true, false)) {
                val posts = mutableListOf<HttpRequestData>()
                val client = client { request ->
                    if (request.method != HttpMethod.Post) return@client respond(projectJson, HttpStatusCode.OK, h(honoured))
                    posts += request
                    created()
                }
                if (honouredFirst) client.forAccount("1").projects.get(3)
                val e = assertFailsWith<BasecampException.Usage> {
                    client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions.Default.withConfigure(change))
                }
                assertKeyRefusal(e, "$how/$honouredFirst")
                assertEquals(0, posts.size, "$how/$honouredFirst: nothing reached the transport")
                assertNull(e.idempotencyKey, "$how/$honouredFirst: no keyed request went out, so no key")
                client.close()
            }
        }
    }

    @Test
    fun aConfigureThatAddsAKeyToARequestCarryingNoneIsRefused() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(projectJson, HttpStatusCode.OK, h(honoured))
        }
        val e = assertFailsWith<BasecampException.Usage> {
            client.forAccount("1").projects.get(3, requestOptions = RequestOptions.Default.withConfigure(addKeyIfAbsent))
        }
        assertKeyRefusal(e, "a GET")
        assertEquals(0, sent.size)
        client.close()
    }

    @Test
    fun aConfigureThatAddsAKeyBackToTheKeylessResendIsRefused() = runTest {
        val posts = mutableListOf<HttpRequestData>()
        val client = client { request ->
            posts += request
            if (posts.size == 1) respond(refusal("idempotency_unsupported"), HttpStatusCode.BadRequest, h()) else created()
        }
        val e = assertFailsWith<BasecampException.Usage> {
            client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions.Default.withConfigure(addKeyIfAbsent))
        }
        assertKeyRefusal(e, "the keyless resend")
        assertEquals(1, posts.size, "only the keyed first attempt went out")
        assertTrue(v7Key.matches(keyOf(posts[0])!!))
        assertEquals(keyOf(posts[0]), e.idempotencyKey, "the refusal carries the key the first attempt sent")
        client.close()
    }

    /** A configure that keeps the SDK's key on its first call and does [second] on every later one. */
    private fun keyOnlyOnFirst(second: io.ktor.client.request.HttpRequestBuilder.() -> Unit): RequestOptions {
        var calls = 0
        return RequestOptions.Default.withConfigure { if (++calls > 1) second() }
    }

    @Test
    fun aRetryWhoseConfigureChangesTheKeyEndsTheCallWithUsageAndIsNeverSent() = runTest {
        for ((how, change) in listOf("replaced" to replaceKey, "removed" to removeKey)) {
            // Attempt 1's failure, on an honoured origin, would be retried: a 503 and a lost answer.
            for (failure in listOf("503", "reset")) {
                val posts = mutableListOf<HttpRequestData>()
                val client = client { request ->
                    if (request.method != HttpMethod.Post) return@client respond(projectJson, HttpStatusCode.OK, h(honoured))
                    posts += request
                    when {
                        posts.size > 1 -> created()
                        failure == "503" -> respond("unavailable", HttpStatusCode.ServiceUnavailable, h(honoured))
                        else -> throw kotlinx.io.IOException("connection reset")
                    }
                }
                client.forAccount("1").projects.get(3)
                val e = assertFailsWith<BasecampException.Usage> {
                    client.forAccount("1").todos.create(2, body, requestOptions = keyOnlyOnFirst(change))
                }
                assertKeyRefusal(e, "$how/$failure")
                assertEquals(1, posts.size, "$how/$failure: the retry never reached the transport")
                assertTrue(v7Key.matches(keyOf(posts[0])!!), "$how/$failure: attempt 1 carried the SDK's key")
                assertEquals(keyOf(posts[0]), e.idempotencyKey, "$how/$failure: the refusal carries the key attempt 1 sent")
                client.close()
            }
        }
    }

    /** A hand-built keyed create, idempotent by its key, as a wrapper hands it to the default executor. */
    private fun handBuiltKeyed(options: RequestOptions) = ExecutorRequest(
        OperationInfo(service = "Todos", operation = "CreateTodo", resourceType = "todo", isMutation = true),
        HttpMethod.Post,
        "https://3.basecampapi.com/1/buckets/1/todolists/2/todos.json",
        Headers.build {
            append(HttpHeaders.Accept, "application/json")
            append("Idempotency-Key", "\"minted\"")
        },
        RequestBody.bytes("{}".encodeToByteArray(), "application/json"),
        true,
        options,
        RetryPolicy(3, setOf(503), 1, RetryPolicy.Backoff.Constant),
    )

    @Test
    fun theDefaultExecutorRefusesAConfigureThatTouchesTheKeyOnAnyAttempt() = runTest {
        // A client refuses configure under an app executor, so this is a
        // hand-built request handed to the default executor: under its own
        // loop, under retrying() around it, and under retrying() whose
        // predicate would resend anything.
        val cases = listOf<Pair<String, () -> RequestOptions>>(
            // Removed on every attempt.
            "removed" to { RequestOptions(configure = removeKey) },
            // Removed on attempt 1 only, restored after: the wrapper's resend
            // would carry the key the first attempt never sent (Copilot's shape).
            "removed on attempt 1 only" to {
                var calls = 0
                RequestOptions(configure = { if (++calls == 1) headers.remove("Idempotency-Key") })
            },
        )
        for (wrap in listOf("none", "retrying", "retrying(any)")) {
            for ((how, options) in cases) {
                val sent = mutableListOf<HttpRequestData>()
                val stack = DefaultExecutor {
                    accessToken("test-token")
                    timeout = kotlin.time.Duration.INFINITE
                    engine = MockEngine { request ->
                        sent += request
                        if (sent.size == 1) respond("unavailable", HttpStatusCode.ServiceUnavailable, h(honoured)) else created()
                    }
                }
                val executor = when (wrap) {
                    "none" -> stack
                    "retrying" -> stack.retrying()
                    else -> stack.retrying { true }
                }
                val e = assertFailsWith<BasecampException.Usage> { executor.execute(handBuiltKeyed(options())) }
                assertKeyRefusal(e, "$wrap/$how")
                assertEquals(0, sent.size, "$wrap/$how: nothing was sent")
                stack.close()
            }
        }
    }

    @Test
    fun theDefaultExecutorSendsOnceWhenARetrysConfigureChangesTheKey() = runTest {
        // Kept on attempt 1, changed on attempt 2 only, then kept again: under
        // retrying() whose predicate would resend anything, attempt 3 would go
        // out unless the refusal ends the call.
        for (wrap in listOf("none", "retrying", "retrying(any)")) {
            val sent = mutableListOf<HttpRequestData>()
            val stack = DefaultExecutor {
                accessToken("test-token")
                timeout = kotlin.time.Duration.INFINITE
                engine = MockEngine { request ->
                    sent += request
                    if (sent.size == 1) respond("unavailable", HttpStatusCode.ServiceUnavailable, h(honoured)) else created()
                }
            }
            val executor = when (wrap) {
                "none" -> stack
                "retrying" -> stack.retrying()
                else -> stack.retrying { true }
            }
            var calls = 0
            val options = RequestOptions(configure = { if (++calls == 2) headers["Idempotency-Key"] = "\"theirs\"" })
            val e = assertFailsWith<BasecampException.Usage> { executor.execute(handBuiltKeyed(options)) }
            assertKeyRefusal(e, wrap)
            assertEquals(1, sent.size, "$wrap: only attempt 1 went out")
            assertEquals("\"minted\"", keyOf(sent[0]))
            stack.close()
        }
    }

    @Test
    fun aWrapperOverTheDefaultExecutorSeesACreatesLostAnswerUnretryableWithItsKey() = runTest {
        // A wrapper with its own resend rule reads the error before the client
        // does: a retryable one here would have it send the create twice.
        val posts = mutableListOf<HttpRequestData>()
        val stack = DefaultExecutor {
            accessToken("test-token")
            timeout = kotlin.time.Duration.INFINITE
            engine = MockEngine { request ->
                if (request.method == HttpMethod.Post) posts += request
                throw RuntimeException("connection reset")
            }
        }
        val seen = mutableListOf<BasecampException.Network>()
        val client = testBasecampClient {
            enableRetry = false
            executor = RequestExecutor { request ->
                try {
                    stack.execute(request)
                } catch (e: BasecampException.Network) {
                    seen += e
                    if (e.retryable && request.method == HttpMethod.Post) stack.execute(request) else throw e
                }
            }
        }
        val account = client.forAccount("1")
        val e = assertFailsWith<BasecampException.Network> { account.todos.create(2, body) }
        assertEquals(1, posts.size, "the wrapper did not resend it")
        assertEquals(false, seen.single().retryable)
        assertEquals(keyOf(posts[0]), seen.single().idempotencyKey)
        assertEquals(keyOf(posts[0]), e.idempotencyKey)
        // A read's stays retryable and names no key.
        assertFailsWith<BasecampException.Network> { account.projects.get(3) }
        assertEquals(true, seen.last().retryable)
        assertNull(seen.last().idempotencyKey)
        client.close()
        stack.close()
    }

    @Test
    fun retryingOverTheDefaultExecutorResendsAnHonouredCreatesLostAnswerUnderItsKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val stack = DefaultExecutor {
            accessToken("test-token")
            timeout = kotlin.time.Duration.INFINITE
            engine = MockEngine { request ->
                sent += request
                if (sent.size == 1) throw RuntimeException("connection reset")
                created()
            }
        }
        assertEquals(201, stack.retrying().execute(handBuiltKeyed(RequestOptions.Default)).status)
        assertEquals(listOf<String?>("\"minted\"", "\"minted\""), sent.map(::keyOf))
        stack.close()
    }

    @Test
    fun retryingOverTheDefaultExecutorRetriesAKeyedCreates409InProgressUnderItsKey() = runTest {
        val posts = mutableListOf<Pair<HttpRequestData, Long>>()
        val scheduler = testScheduler
        val stack = DefaultExecutor {
            accessToken("test-token")
            timeout = kotlin.time.Duration.INFINITE
            engine = MockEngine { request ->
                if (request.method != HttpMethod.Post) return@MockEngine respond(projectJson, HttpStatusCode.OK, h(honoured))
                posts += request to scheduler.currentTime
                if (posts.size == 1) {
                    respond(refusal("idempotency_in_progress"), HttpStatusCode.Conflict, h(honoured, "Retry-After" to "7"))
                } else {
                    created()
                }
            }
        }
        val client = testBasecampClient { executor = stack.retrying() }
        val account = client.forAccount("1")
        account.projects.get(3)
        assertEquals(7, account.todos.create(2, body).id)
        assertEquals(2, posts.size, "the 409 in progress was resent")
        assertTrue(v7Key.matches(keyOf(posts[0].first)!!))
        assertEquals(keyOf(posts[0].first), keyOf(posts[1].first), "under the same key")
        assertTrue(posts[1].second - posts[0].second >= 7_000, "after its Retry-After")
        client.close()
        stack.close()
    }

    @Test
    fun retryingResendsA409InProgressOnlyForAKeyedPost() = runTest {
        // A plain 409, and a 409 in progress on a request carrying no key, are final.
        for ((keyed, code) in listOf(true to "idempotency_conflict", false to "idempotency_in_progress")) {
            var n = 0
            val inner = RequestExecutor { _ ->
                n++
                ExecutorResponse(409, h(), refusal(code).encodeToByteArray())
            }
            val request = handBuiltKeyed(RequestOptions.Default).let {
                if (keyed) it else ExecutorRequest(
                    it.operation, it.method, it.url, Headers.build { append(HttpHeaders.Accept, "application/json") },
                    it.body, it.idempotent, it.requestOptions, it.retryPolicy,
                )
            }
            assertEquals(409, inner.retrying().execute(request).status)
            assertEquals(1, n, "keyed=$keyed/$code: sent once")
        }
    }

    @Test
    fun underAnAppExecutorAWriteFlaggedNotModifiedStillWithdrawsSupport() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        var n = 0
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                when (++n) {
                    1 -> ExecutorResponse(200, h(honoured), projectJson.encodeToByteArray())
                    // notModified counts on a GET answered 2xx only: on a
                    // create's 201 it is the executor's mistake, and the 2xx
                    // without the header withdraws support.
                    2 -> ExecutorResponse(201, h(), todoJson().encodeToByteArray(), notModified = true)
                    else -> ExecutorResponse(201, h(), todoJson().encodeToByteArray())
                }
            }
        }
        val account = client.forAccount("1")
        account.projects.get(3)
        account.todos.create(2, body)
        account.todos.create(2, body)
        assertEquals(true, seen[1].idempotent, "honoured by the read")
        assertEquals(false, seen[2].idempotent, "withdrawn by the flagged 201")
        client.close()
    }

    // -- The probe --

    @Test
    fun aLostResponseSendsOneBareProbeAndItsErrorCarriesTheKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> throw java.io.IOException("connection reset")
                // The probe's own token is not captured: it captures nothing but support.
                else -> respond(personJson, HttpStatusCode.OK, h("Fresh-After" to "v1.probe"))
            }
        }
        client.freshAfter.absorb("v1.mine")
        val e = assertFailsWith<BasecampException.Network> {
            client.forAccount("1").todos.create(
                2, body, requestOptions = RequestOptions.Default.withHeader("X-Trace", "t-1"),
            )
        }
        assertEquals(2, sent.size)
        val probe = sent[1]
        assertEquals(HttpMethod.Get, probe.method)
        assertEquals("/1/my/profile.json", probe.url.encodedPath)
        assertNull(probe.headers["Fresh-After"], "the probe carries no Fresh-After")
        assertNull(probe.headers["Idempotency-Key"])
        assertNull(probe.headers["X-Trace"], "none of the create's options")
        assertEquals(listOf("v1.mine"), client.freshAfter.tokens())
        assertEquals(keyOf(sent[0]), e.idempotencyKey)
        assertEquals(false, e.retryable, "a create's lost answer is not resent blind")
        client.close()
    }

    @Test
    fun aProbeThatAdvertisesResendsTheCreateUnderTheSameKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> throw java.io.IOException("connection reset")
                2 -> respond(personJson, HttpStatusCode.OK, h(honoured))
                else -> created()
            }
        }
        client.forAccount("1").todos.create(2, body)
        assertEquals(3, sent.size)
        assertEquals(HttpMethod.Post, sent[2].method)
        assertEquals(keyOf(sent[0]), keyOf(sent[2]))
        client.close()
    }

    @Test
    fun noProbeAfterAStatusAConnectFailureOrARequestTimeout() = runTest {
        // A status is an answer, never a lost response; a connection never made
        // sent nothing; a request timeout is a failure this client never resends.
        fun f(name: String, answer: MockRequestHandleScope.(HttpRequestData) -> HttpResponseData) = name to answer
        val failures = listOf(
            f("500") { respond("", HttpStatusCode.InternalServerError) },
            f("502") { respond("", HttpStatusCode.BadGateway) },
            f("504") { respond("", HttpStatusCode.GatewayTimeout) },
            f("429") { respond("", HttpStatusCode.TooManyRequests) },
            f("connect") { throw ConnectTimeoutException("connect timeout") },
            f("request timeout") { request -> throw HttpRequestTimeoutException(request.url.toString(), 1000L) },
        )
        for ((name, answer) in failures) {
            val sent = mutableListOf<HttpRequestData>()
            val client = client { request ->
                sent += request
                if (request.method == HttpMethod.Get) respond(personJson, HttpStatusCode.OK, h(honoured)) else answer(request)
            }
            val e = assertFailsWith<BasecampException>(name) { client.forAccount("1").todos.create(2, body) }
            assertEquals(listOf(HttpMethod.Post), sent.map { it.method }, "$name sends no probe")
            assertEquals(keyOf(sent[0]), e.idempotencyKey, name)
            client.close()
        }
    }

    @Test
    fun noProbeWhenTheClientNeverRetries() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = testBasecampClient {
            accessToken("test-token")
            enableRetry = false
            engine = MockEngine { request ->
                sent += request
                if (request.method == HttpMethod.Get) respond(personJson, HttpStatusCode.OK, h(honoured))
                else throw java.io.IOException("connection reset")
            }
        }
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("1").todos.create(2, body) }
        assertEquals(listOf(HttpMethod.Post), sent.map { it.method }, "a call that cannot resend sends no probe")
        assertEquals(keyOf(sent[0]), e.idempotencyKey)
        assertEquals(false, e.retryable)
        client.close()
    }

    @Test
    fun underAnAppExecutorAKeyedCreatesNetworkErrorIsNotRetryableAndCarriesTheKey() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                throw ExecutorException.Timeout()
            }
        }
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("1").todos.create(2, body) }
        assertEquals(1, seen.size, "no probe under an app executor")
        assertEquals(seen[0].headers["Idempotency-Key"], e.idempotencyKey)
        assertEquals(false, e.retryable)
        // A read's executor timeout stays retryable and names no key.
        val read = assertFailsWith<BasecampException.Network> { client.forAccount("1").projects.get(3) }
        assertEquals(true, read.retryable)
        assertNull(read.idempotencyKey)
        client.close()
    }

    @Test
    fun noProbeWhileSupportIsKnown() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(projectJson, HttpStatusCode.OK, h())
                else -> throw java.io.IOException("connection reset")
            }
        }
        client.forAccount("1").projects.get(3)
        assertFailsWith<BasecampException.Network> { client.forAccount("1").todos.create(2, body) }
        assertEquals(2, sent.size)
        client.close()
    }

    @Test
    fun noProbeUnderAnAppExecutor() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                throw java.io.IOException("connection reset")
            }
        }
        // The executor's own failure is passed through as the instance it threw
        // (SPEC §13 "Request Executor"), and no probe follows: its retries are its own.
        assertFailsWith<java.io.IOException> { client.forAccount("1").todos.create(2, body) }
        assertEquals(1, seen.size)
        assertTrue(v7Key.matches(seen[0].headers["Idempotency-Key"]!!))
        client.close()
    }

    // -- Refusals --

    @Test
    fun aRefusedMintedKeyIsResentOnceWithoutOne() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(refusal("idempotency_unsupported"), HttpStatusCode.BadRequest, h(honoured))
        }
        // The keyless resend is refused too: it is never retried, and names no key.
        val e = assertFailsWith<BasecampException.Validation> { client.forAccount("1").todos.create(2, body) }
        assertEquals(2, sent.size)
        assertTrue(v7Key.matches(keyOf(sent[0])!!))
        assertNull(keyOf(sent[1]))
        assertNull(e.idempotencyKey)
        client.close()
    }

    @Test
    fun aRefusedMintedKeyOnABinaryOrStreamedCreateIsResentOnceWithoutOne() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val bodies = mutableListOf<ByteArray>()
        val client = client { request ->
            sent += request
            bodies += request.body.toByteArray()
            if (request.headers["Idempotency-Key"] != null) {
                respond(refusal("idempotency_unsupported"), HttpStatusCode.BadRequest, h(honoured))
            } else {
                respond("""{"attachable_sgid":"s"}""", HttpStatusCode.OK, h())
            }
        }
        // Bytes, through requestBinaryWithRetry.
        client.forAccount("1").attachments.create("xy".encodeToByteArray(), "text/plain", "a.txt")
        // A streamed RequestBody, through requestBodyWithRetry: reopened for the resend.
        val streamed = RequestBody.stream("image/png", length = 3) { io.ktor.utils.io.ByteReadChannel(byteArrayOf(1, 2, 3)) }
        client.forAccount("1").attachments.create(streamed, "a.png")
        assertEquals(4, sent.size)
        assertTrue(v7Key.matches(keyOf(sent[0])!!))
        assertNull(keyOf(sent[1]))
        assertTrue(v7Key.matches(keyOf(sent[2])!!))
        assertNull(keyOf(sent[3]))
        assertEquals("xy", bodies[1].decodeToString(), "the resend carries the whole body")
        assertEquals(listOf<Byte>(1, 2, 3), bodies[3].toList())
        client.close()
    }

    @Test
    fun underAnAppExecutorAStatusAnswerCarriesTheKey() = runTest {
        var answer: ExecutorResponse = ExecutorResponse(500, h(), "{}".encodeToByteArray())
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                answer
            }
        }
        val api = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertEquals(seen.last().headers["Idempotency-Key"], api.idempotencyKey)

        answer = ExecutorResponse(409, h(honoured), refusal("idempotency_outcome_unknown").encodeToByteArray())
        val unknown = assertFailsWith<OutcomeUnknownException> { client.forAccount("1").todos.create(2, body) }
        assertEquals(seen.last().headers["Idempotency-Key"], unknown.idempotencyKey)
        assertEquals(409, unknown.httpStatus)
        assertEquals(2, seen.size)
        client.close()
    }

    @Test
    fun aRefusedCallersKeyFailsAsAny400() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(refusal("idempotency_unsupported"), HttpStatusCode.BadRequest, h(honoured))
        }
        val e = assertFailsWith<BasecampException.Validation> {
            client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions.Default.withHeader("idempotency-key", "\"mine\""))
        }
        assertEquals(1, sent.size)
        assertEquals("\"mine\"", e.idempotencyKey)
        client.close()
    }

    @Test
    fun underAnAppExecutorARefusedMintedKeyIsHandedOverAgainWithoutIt() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                if (seen.size == 1) {
                    ExecutorResponse(400, h(), refusal("idempotency_unsupported").encodeToByteArray())
                } else {
                    ExecutorResponse(201, h(), todoJson().encodeToByteArray())
                }
            }
        }
        client.forAccount("1").todos.create(2, body)
        assertEquals(2, seen.size)
        assertTrue(v7Key.matches(seen[0].headers["Idempotency-Key"]!!))
        assertNull(seen[1].headers["Idempotency-Key"])
        client.close()
    }

    // A keyed create's 2xx whose body fails to decode is a lost answer (SPEC
    // §13 "The key on an ambiguous failure"): the create may have happened, so
    // its error names the key its request carried, to resend under it.
    private val malformed = "{\"id\": \"not a todo\""

    @Test
    fun aKeyedCreatesMalformed201CarriesTheKeyItsRequestCarried() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond(malformed, HttpStatusCode.Created, h())
        }
        val minted = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertTrue(minted.decodeFailure != null, "a malformed body: $minted")
        assertTrue(v7Key.matches(keyOf(sent[0])!!))
        assertEquals(keyOf(sent[0]), minted.idempotencyKey)
        val callers = assertFailsWith<BasecampException.Api> {
            client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions.Default.withHeader("Idempotency-Key", "\"mine\""))
        }
        assertEquals("\"mine\"", callers.idempotencyKey)
        assertEquals(2, sent.size, "a malformed 2xx is never resent")
        client.close()
    }

    @Test
    fun underAnAppExecutorAKeyedCreatesMalformed201CarriesTheKeyItsRequestCarried() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                ExecutorResponse(201, h(), malformed.encodeToByteArray())
            }
        }
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertTrue(e.decodeFailure != null, "a malformed body: $e")
        assertTrue(v7Key.matches(seen.single().headers["Idempotency-Key"]!!))
        assertEquals(seen.single().headers["Idempotency-Key"], e.idempotencyKey)
        client.close()
    }

    @Test
    fun theKeylessResendsMalformed201CarriesNoKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            if (keyOf(request) != null) {
                respond(refusal("idempotency_unsupported"), HttpStatusCode.BadRequest, h())
            } else {
                respond(malformed, HttpStatusCode.Created, h())
            }
        }
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertTrue(e.decodeFailure != null, "a malformed body: $e")
        assertEquals(2, sent.size)
        assertNull(keyOf(sent[1]))
        assertNull(e.idempotencyKey, "the answer is the keyless resend's own")
        client.close()
    }

    @Test
    fun underAnAppExecutorTheKeylessResendsMalformed201CarriesNoKey() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                if (request.headers["Idempotency-Key"] != null) {
                    ExecutorResponse(400, h(), refusal("idempotency_unsupported").encodeToByteArray())
                } else {
                    ExecutorResponse(201, h(), malformed.encodeToByteArray())
                }
            }
        }
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertTrue(e.decodeFailure != null, "a malformed body: $e")
        assertEquals(2, seen.size)
        assertNull(seen[1].headers["Idempotency-Key"])
        assertNull(e.idempotencyKey, "the answer is the keyless resend's own")
        client.close()
    }

    @Test
    fun aPutsMalformed2xxCarriesNoKey() = runTest {
        val client = client { _ -> respond(malformed, HttpStatusCode.OK, h()) }
        // A caller's Idempotency-Key on a PUT does not make it a keyed create.
        val put = assertFailsWith<BasecampException.Api> {
            client.forAccount("1").projects.update(
                3, UpdateProjectBody(name = "P"), requestOptions = RequestOptions.Default.withHeader("Idempotency-Key", "k"),
            )
        }
        assertTrue(put.decodeFailure != null, "a malformed body: $put")
        assertNull(put.idempotencyKey)
        client.close()
    }

    @Test
    fun outcomeUnknownRefusalsFailWithTheKey() = runTest {
        for ((status, code) in listOf(
            HttpStatusCode.Conflict to "idempotency_outcome_unknown",
            HttpStatusCode.Conflict to "idempotency_unreplayable",
            HttpStatusCode.Gone to "idempotency_key_expired",
        )) {
            var requests = 0
            val client = client { _ ->
                requests++
                respond(refusal(code), status, h(honoured, "X-Request-Id" to "req-1"))
            }
            val e = assertFailsWith<OutcomeUnknownException>(code) { client.forAccount("1").todos.create(2, body) }
            assertEquals(1, requests, code)
            assertTrue(v7Key.matches(e.idempotencyKey), e.idempotencyKey)
            assertEquals(status.value, e.httpStatus)
            assertEquals("outcome_unknown", e.code)
            assertEquals(false, e.retryable)
            assertEquals(7, e.exitCode)
            assertEquals("req-1", e.requestId)
            assertEquals("Idempotency refusal", e.message)
            client.close()
        }
    }

    @Test
    fun aRefusalCodeOnAnotherStatusOrAnUnkeyedRequestMapsAsItsStatus() = runTest {
        val client = client { _ -> respond(refusal("idempotency_key_expired"), HttpStatusCode.Conflict, h()) }
        val keyed = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertEquals(409, keyed.httpStatus)
        assertTrue(keyed.idempotencyKey != null)
        // A PUT carrying a caller's Idempotency-Key is no keyed create: no key on its error.
        val other = client { _ -> respond(refusal("idempotency_outcome_unknown"), HttpStatusCode.Conflict, h()) }
        val put = assertFailsWith<BasecampException.Api> {
            other.forAccount("1").projects.update(
                3, UpdateProjectBody(name = "P"), requestOptions = RequestOptions.Default.withHeader("Idempotency-Key", "k"),
            )
        }
        assertNull(put.idempotencyKey)
        client.close()
        other.close()
    }

    @Test
    fun anHonouredOriginRetriesA409InProgressAndAPlain409IsFinal() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(projectJson, HttpStatusCode.OK, h(honoured))
                2 -> respond(refusal("idempotency_in_progress"), HttpStatusCode.Conflict, h(honoured, "Retry-After" to "1"))
                3 -> created()
                4 -> respond("""{"error":"Conflict"}""", HttpStatusCode.Conflict, h(honoured))
                else -> created()
            }
        }
        client.forAccount("1").projects.get(3)
        client.forAccount("1").todos.create(2, body)
        assertEquals(3, sent.size)
        assertEquals(keyOf(sent[1]), keyOf(sent[2]))
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertEquals(4, sent.size, "a plain 409 is final")
        assertEquals(keyOf(sent[3]), e.idempotencyKey)
        client.close()
    }

    @Test
    fun anExhausted409InProgressSurfacesAsA409CarryingTheKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            if (request.method == HttpMethod.Get) {
                respond(projectJson, HttpStatusCode.OK, h(honoured))
            } else {
                respond(refusal("idempotency_in_progress"), HttpStatusCode.Conflict, h(honoured))
            }
        }
        client.forAccount("1").projects.get(3)
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("1").todos.create(2, body) }
        assertEquals(409, e.httpStatus)
        assertTrue(sent.size > 2, "retried")
        assertEquals(1, sent.drop(1).map { keyOf(it) }.toSet().size)
        assertEquals(keyOf(sent[1]), e.idempotencyKey)
        // The body the loop read for its code is still the error's message.
        assertEquals("Idempotency refusal", e.message)
        client.close()
    }

    // -- A caller's key --

    @Test
    fun aCallersKeyIsSentAsGivenAndNotMinted() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            created()
        }
        // Quoted or bare, a caller's key is neither quoted nor unquoted.
        val keys = listOf("\"order-42\"", "0b6c8a1e-8a3f-4a59-9a43-2f1c2a9d1b7e", "k".repeat(257))
        for (key in keys) {
            client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions(headers = mapOf("Idempotency-Key" to key)))
        }
        assertEquals(keys.map { listOf(it) }, sent.map { it.headers.getAll("Idempotency-Key") })
        client.close()
    }

    @Test
    fun aCallersKeyNoHeaderCanCarryIsRefusedBeforeSending() = runTest {
        var requests = 0
        val client = client { _ ->
            requests++
            created()
        }
        for (bad in listOf("", "k".repeat(258), "café", "a\tb")) {
            assertFailsWith<BasecampException.Usage>(bad) {
                client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions(headers = mapOf("Idempotency-Key" to bad)))
            }
        }
        assertEquals(0, requests)
        client.close()
    }

    private fun currentWallMillis(): Long = com.basecamp.sdk.http.currentTimeMillis()
}
