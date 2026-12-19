package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.generated.services.CreateTodoBody
import com.basecamp.sdk.generated.services.UpdateProjectBody
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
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
        "app_url": "https://3.basecamp.com/12345/projects/$id"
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
        // Captured, and since the read was built after v1.a arrived, its
        // server state covers v1.a: the supersession rule replaces it.
        assertEquals(listOf("v1.read"), client.freshAfter.tokens())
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
    fun aLaterWriteSupersedesTheTokensItsRequestAlreadyCovered() = runTest {
        var n = 0
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Fresh-After" to "v1.w${++n}")) }
        val projects = client.forAccount("12345").projects
        projects.update(1, UpdateProjectBody(name = "P"))
        projects.update(1, UpdateProjectBody(name = "P"))
        assertEquals(listOf("v1.w2"), client.freshAfter.tokens())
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
    fun aReadAnsweredInvalidDropsTheTokensItCarried() = runTest {
        val client = client { respond(projectJson(), HttpStatusCode.OK, headers("Freshness" to "invalid")) }
        client.freshAfter.absorb("v1.a")
        client.freshAfter.absorb("v1.b")
        client.forAccount("12345").projects.get(1)
        assertEquals(emptyList(), client.freshAfter.tokens())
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
                        "Freshness" to listOf("invalid"),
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
    fun requireFailsAStaleOrUnmarkedReadOnce() = runTest {
        for ((freshness, expected) in listOf("stale" to "stale", "invalid" to "invalid", null to "unknown", "Fresh" to "unknown")) {
            var requests = 0
            val client = client {
                requests++
                respond(projectJson(), HttpStatusCode.OK, if (freshness == null) json else headers("Freshness" to freshness))
            }
            val e = assertFailsWith<NotConfirmedException> { client.forAccount("12345").projects.get(1, require) }
            assertEquals(expected, e.freshness)
            assertEquals(200, e.httpStatus)
            assertEquals("not_confirmed", e.code)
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

/** SPEC.md §13 "Idempotency Keys": the minted key, a caller's key, and Gate 2. */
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

    private val uuidKey = Regex("\"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\"")

    private fun client(handler: MockRequestHandler): BasecampClient = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine(handler)
    }

    private fun MockRequestHandleScope.created(request: HttpRequestData, echo: Boolean) = respond(
        todoJson(), HttpStatusCode.Created,
        Headers.build {
            append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
            if (echo) request.headers["Idempotency-Key"]?.let { append("Idempotency-Key", it) }
        },
    )

    private val body = CreateTodoBody(content = "T")

    @Test
    fun aCreateCarriesAMintedKeyAndAnUnconfirmedOneIsSentOnce() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond("unavailable", HttpStatusCode.ServiceUnavailable)
        }
        assertFailsWith<BasecampException> { client.forAccount("1").todos.create(2, body) }
        assertEquals(1, sent.size, "a POST is not retried before the server confirms the operation")
        val key = sent.single().headers.getAll("Idempotency-Key")
        assertEquals(1, key?.size)
        assertTrue(uuidKey.matches(key!!.single()), "minted key: $key")
        client.close()
    }

    @Test
    fun readsAndIdempotentWritesCarryNoKey() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            respond("", HttpStatusCode.NoContent)
        }
        client.forAccount("1").todos.complete(7)
        assertNull(sent.single().headers["Idempotency-Key"])
        client.close()
    }

    @Test
    fun aConfirmedOperationRetriesUnderOneKeyPerCall() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> created(request, echo = true)
                2 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                else -> created(request, echo = false)
            }
        }
        val todos = client.forAccount("1").todos
        todos.create(2, body)
        todos.create(2, body)
        assertEquals(3, sent.size, "the second call retried its 503")
        val keys = sent.map { it.headers["Idempotency-Key"] }
        assertEquals(keys[1], keys[2], "one key on every attempt of a call")
        assertNotEquals(keys[0], keys[1], "a new key for the next call")
        client.close()
    }

    @Test
    fun honoredConfirmsAndAccountClientsShareIt() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> respond(
                    todoJson(), HttpStatusCode.Created,
                    headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Idempotency-Key-Honored" to listOf("?1"),
                    ),
                )
                2 -> respond("unavailable", HttpStatusCode.ServiceUnavailable)
                else -> created(request, echo = false)
            }
        }
        client.forAccount("1").todos.create(2, body)
        client.forAccount("2").todos.create(2, body)
        assertEquals(3, sent.size, "another account client of the same client retried")
        client.close()
    }

    @Test
    fun aConfirming409IsRetried() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        var n = 0
        val client = client { request ->
            sent += request
            when (++n) {
                1 -> created(request, echo = true)
                2 -> respond(
                    "in flight", HttpStatusCode.Conflict,
                    headersOf("Idempotency-Key" to listOf(request.headers["Idempotency-Key"]!!), "Retry-After" to listOf("1")),
                )
                else -> created(request, echo = false)
            }
        }
        val todos = client.forAccount("1").todos
        todos.create(2, body)
        todos.create(2, body)
        assertEquals(3, sent.size)
        assertEquals(sent[1].headers["Idempotency-Key"], sent[2].headers["Idempotency-Key"])
        client.close()
    }

    @Test
    fun aCallersKeyIsSentAsGivenAndNotMinted() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val client = client { request ->
            sent += request
            created(request, echo = false)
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
        val client = client { request ->
            requests++
            created(request, echo = false)
        }
        for (bad in listOf("", "k".repeat(258), "caf\u00e9", "a\tb")) {
            assertFailsWith<BasecampException.Usage>(bad) {
                client.forAccount("1").todos.create(2, body, requestOptions = RequestOptions(headers = mapOf("Idempotency-Key" to bad)))
            }
        }
        assertEquals(0, requests)
        client.close()
    }

    @Test
    fun aResponseFromAnotherOriginConfirmsNothing() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                ExecutorResponse(
                    201,
                    headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Idempotency-Key" to listOf(request.headers["Idempotency-Key"]!!),
                        "Idempotency-Key-Honored" to listOf("?1"),
                    ),
                    todoJson().encodeToByteArray(),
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
    fun underAnAppExecutorAConfirmedCreateIsIdempotentWithItsRetryBlock() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            accessToken("test-token")
            executor = RequestExecutor { request ->
                seen += request
                ExecutorResponse(
                    201,
                    headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Idempotency-Key" to listOf(request.headers["Idempotency-Key"]!!),
                    ),
                    todoJson().encodeToByteArray(),
                )
            }
        }
        val todos = client.forAccount("1").todos
        todos.create(2, body)
        todos.create(2, body)
        assertEquals(false, seen[0].idempotent)
        assertEquals(1, seen[0].retryPolicy.maxAttempts)
        assertEquals(true, seen[1].idempotent)
        assertTrue(seen[1].retryPolicy.maxAttempts > 1, "the operation's declared retry block")
        assertEquals(setOf(429, 503), seen[1].retryPolicy.retryOn)
        assertTrue(seen.all { uuidKey.matches(it.headers["Idempotency-Key"]!!) })
        client.close()
    }
}
