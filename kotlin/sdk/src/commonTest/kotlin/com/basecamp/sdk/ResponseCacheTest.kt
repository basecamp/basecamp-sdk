package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.*
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import com.basecamp.sdk.services.BaseService
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC.md §17 "Response Cache and Reactive Reads". */
class ResponseCacheTest {

    private fun project(name: String) =
        """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
            """"updated_at":"2025-01-01T00:00:00Z","name":"$name","url":"https://x/1.json","app_url":"https://x/1"}"""

    private val base = "http://localhost:3000"
    private val projectUrl = "$base/12345/projects/1"

    private class Recorded : BasecampHooks {
        val requestEnds = mutableListOf<RequestResult>()
        val operationEnds = mutableListOf<OperationResult>()
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { requestEnds.add(result) }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { operationEnds.add(result) }
    }

    /** A scripted engine: answers in order, recording every request it receives. */
    private class Server(vararg val answers: MockRequestHandleScope.(HttpRequestData) -> HttpResponseData) {
        val requests = mutableListOf<HttpRequestData>()
        val engine = MockEngine { request ->
            requests.add(request)
            val answer = answers.getOrNull(requests.size - 1) ?: error("unexpected request #${requests.size}: ${request.url}")
            answer(request)
        }
    }

    private fun ok(body: String, vararg headers: Pair<String, String>): MockRequestHandleScope.(HttpRequestData) -> HttpResponseData = {
        respond(body, HttpStatusCode.OK, headersOf(*(listOf(HttpHeaders.ContentType to "application/json") + headers.toList())
            .map { it.first to listOf(it.second) }.toTypedArray()))
    }

    private fun status(code: Int, vararg headers: Pair<String, String>): MockRequestHandleScope.(HttpRequestData) -> HttpResponseData = {
        respond("", HttpStatusCode.fromValue(code), headersOf(*headers.map { it.first to listOf(it.second) }.toTypedArray()))
    }

    private fun client(
        server: Server,
        store: ResponseCache? = InMemoryCache(),
        token: String = "token-a",
        identity: String? = null,
        hooks: BasecampHooks = NoopHooks,
    ) = testBasecampClient {
        accessToken(token)
        baseUrl = base
        engine = server.engine
        cache = store
        cacheIdentity = identity
        enableRetry = false
        this.hooks = hooks
    }

    private val cacheOnly = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly)
    private val networkOnly = RequestOptions.with(CachePolicy.Key, CachePolicy.NetworkOnly)

    // (1) observe ---------------------------------------------------------

    @Test
    fun observeEmitsCacheThenNetworkWhenAnEntryExists() = runTest {
        val server = Server(ok(project("Old"), "ETag" to "\"v1\""), ok(project("New"), "ETag" to "\"v2\""))
        val client = client(server)
        val account = client.forAccount("12345")
        account.projects.get(1L)

        val emissions = client.observe { options -> account.projects.get(1L, requestOptions = options) }.toList()

        assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), emissions.map { it.source })
        assertEquals("Old", emissions[0].value.name)
        assertEquals("New", emissions[1].value.name)
        assertFalse(emissions[1].notModified)
        // The cache pass sent nothing: two requests in all, the second revalidating.
        assertEquals(2, server.requests.size)
        assertEquals("\"v1\"", server.requests[1].headers[HttpHeaders.IfNoneMatch])
    }

    @Test
    fun observeEmitsOnlyTheNetworkWhenNothingIsStored() = runTest {
        val server = Server(ok(project("New"), "ETag" to "\"v1\""))
        val client = client(server)
        val account = client.forAccount("12345")

        val emissions = client.observe { options -> account.projects.get(1L, requestOptions = options) }.toList()

        assertEquals(listOf(ObservedSource.Network), emissions.map { it.source })
        assertEquals(1, server.requests.size)
    }

    @Test
    fun observeEmitsOnceWithNoStore() = runTest {
        val server = Server(ok(project("New")))
        val client = client(server, store = null)
        val account = client.forAccount("12345")

        val emissions = client.observe { options -> account.projects.get(1L, requestOptions = options) }.toList()

        assertEquals(listOf(ObservedSource.Network), emissions.map { it.source })
        assertEquals(1, server.requests.size)
        // The network pass runs under the default policy: no directive goes out.
        assertNull(server.requests[0].headers[HttpHeaders.CacheControl])
    }

    @Test
    fun observeReportsNotModifiedWhenEveryRequestWas304() = runTest {
        val server = Server(ok(project("Old"), "ETag" to "\"v1\""), status(304, "ETag" to "\"v1\""))
        val client = client(server)
        val account = client.forAccount("12345")
        account.projects.get(1L)

        val emissions = client.observe { options -> account.projects.get(1L, requestOptions = options) }.toList()

        assertEquals(2, emissions.size)
        assertTrue(emissions[1].notModified)
        assertEquals("Old", emissions[1].value.name)
    }

    // (2) 304 reuse ------------------------------------------------------

    @Test
    fun a304IsAnsweredFromTheStoreAndReportedFromCache() = runTest {
        val hooks = Recorded()
        val server = Server(ok(project("Stored"), "ETag" to "\"v1\""), status(304))
        val client = client(server, hooks = hooks)
        val account = client.forAccount("12345")

        account.projects.get(1L)
        val second = account.projects.get(1L)

        assertEquals("Stored", second.name)
        assertNull(server.requests[0].headers[HttpHeaders.IfNoneMatch])
        assertEquals("\"v1\"", server.requests[1].headers[HttpHeaders.IfNoneMatch])
        assertEquals(listOf(false, true), hooks.requestEnds.map { it.fromCache })
        assertEquals(listOf(200, 200), hooks.requestEnds.map { it.statusCode })
        assertTrue(hooks.operationEnds.all { it.error == null })
    }

    @Test
    fun aWalkWhosePagesAll304StillReturnsEveryPage() = runTest {
        val p1 = project("One")
        val p2 = project("Two").replace("\"id\":1", "\"id\":2")
        val server = Server(
            ok("[$p1]", "ETag" to "\"p1\"", "Link" to "<$base/12345/projects.json?page=2>; rel=\"next\"", "X-Total-Count" to "2"),
            ok("[$p2]", "ETag" to "\"p2\"", "X-Total-Count" to "2"),
            status(304),
            status(304),
        )
        val client = client(server)
        val account = client.forAccount("12345")

        val first = account.projects.list()
        val second = account.projects.list()

        assertEquals(listOf("One", "Two"), first.map { it.name })
        assertEquals(listOf("One", "Two"), second.map { it.name })
        assertEquals(2, second.meta.totalCount)
        assertEquals(4, server.requests.size)
        assertEquals("\"p1\"", server.requests[2].headers[HttpHeaders.IfNoneMatch])
        assertEquals("\"p2\"", server.requests[3].headers[HttpHeaders.IfNoneMatch])
        assertEquals("2", server.requests[3].url.parameters["page"])
    }

    @Test
    fun lastModifiedIsSentBackAsIfModifiedSince() = runTest {
        val lm = "Wed, 01 Jan 2025 00:00:00 GMT"
        val server = Server(ok(project("A"), "Last-Modified" to lm), status(304))
        val client = client(server)
        val account = client.forAccount("12345")
        account.projects.get(1L)
        assertEquals("A", account.projects.get(1L).name)
        assertEquals(lm, server.requests[1].headers[HttpHeaders.IfModifiedSince])
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
    }

    @Test
    fun only_allowlisted_headers_are_stored() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("A"), "ETag" to "\"v1\"", "Set-Cookie" to "s=1", "X-Total-Count" to "1"))
        val client = client(server, store = store, identity = "u1")
        client.forAccount("12345").projects.get(1L)
        val entry = assertNotNull(store.get("u1", projectUrl))
        val names = entry.headers.keys.map { it.lowercase() }.toSet()
        assertTrue("set-cookie" !in names)
        assertTrue("x-total-count" in names && "etag" in names && "content-type" in names)
    }

    // (3) identity isolation ---------------------------------------------

    @Test
    fun twoCredentialsOverOneStoreNeverReadEachOthersEntries() = runTest {
        val store = InMemoryCache()
        val serverA = Server(ok(project("A"), "ETag" to "\"a\""))
        val serverB = Server(ok(project("B"), "ETag" to "\"b\""))
        val a = client(serverA, store = store, token = "token-a").forAccount("12345")
        val b = client(serverB, store = store, token = "token-b").forAccount("12345")

        a.projects.get(1L)
        assertFailsWith<BasecampException.CacheMiss> { b.projects.get(1L, requestOptions = cacheOnly) }
        b.projects.get(1L)
        // B revalidated nothing of A's: its first network read carried no validator.
        assertNull(serverB.requests[0].headers[HttpHeaders.IfNoneMatch])
        assertEquals("A", a.projects.get(1L, requestOptions = cacheOnly).name)
        assertEquals("B", b.projects.get(1L, requestOptions = cacheOnly).name)
        assertEquals(2, store.size())
    }

    @Test
    fun clearingOneIdentityLeavesAnothersEntries() = runTest {
        val store = InMemoryCache()
        val a = client(Server(ok(project("A"), "ETag" to "\"a\"")), store = store, identity = "A")
        val b = client(Server(ok(project("B"), "ETag" to "\"b\"")), store = store, identity = "B")
        a.forAccount("12345").projects.get(1L)
        b.forAccount("12345").projects.get(1L)

        store.clear("A")

        assertFailsWith<BasecampException.CacheMiss> { a.forAccount("12345").projects.get(1L, requestOptions = cacheOnly) }
        assertEquals("B", b.forAccount("12345").projects.get(1L, requestOptions = cacheOnly).name)
    }

    @Test
    fun aGetInFlightWhenTheCacheIsClearedStoresNothingAfterwards() = runTest {
        for (identity in listOf(null, "u1")) {
            val sent = CompletableDeferred<Unit>()
            val release = CompletableDeferred<Unit>()
            var sends = 0
            val engine = MockEngine { _ ->
                val n = ++sends
                if (n == 1) {
                    sent.complete(Unit)
                    release.await()
                }
                respond(
                    project(if (n == 1) "Before" else "After"), HttpStatusCode.OK,
                    headersOf(HttpHeaders.ContentType to listOf("application/json"), HttpHeaders.ETag to listOf("\"v$n\"")),
                )
            }
            val client = testBasecampClient {
                accessToken("token-a")
                baseUrl = base
                this.engine = engine
                cache = InMemoryCache()
                cacheIdentity = identity
                enableRetry = false
            }
            val account = client.forAccount("12345")
            val read = async { account.projects.get(1L) }
            sent.await()
            client.clearCache()
            release.complete(Unit)
            assertEquals("Before", read.await().name, "identity $identity")
            assertFailsWith<BasecampException.CacheMiss>("identity $identity") {
                account.projects.get(1L, requestOptions = cacheOnly)
            }
            // A GET that begins after the clear stores as usual.
            account.projects.get(1L)
            assertEquals("After", account.projects.get(1L, requestOptions = cacheOnly).name)
        }
    }

    @Test
    fun aResponseThatSaysNoStoreIsNotStoredAndEvictsWhatWas() = runTest {
        val server = Server(
            ok(project("Old"), "ETag" to "\"v1\""),
            ok(project("New"), "ETag" to "\"v2\"", "Cache-Control" to "private, no-store"),
        )
        val account = client(server).forAccount("12345")
        account.projects.get(1L)
        assertEquals("New", account.projects.get(1L).name)
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }
    }

    @Test
    fun aNotModifiedThatSaysNoStoreAnswersFromTheEntryThenEvictsIt() = runTest {
        val server = Server(ok(project("Old"), "ETag" to "\"v1\""), status(304, "Cache-Control" to "no-store"))
        val account = client(server).forAccount("12345")
        account.projects.get(1L)
        assertEquals("Old", account.projects.get(1L).name)
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }
    }

    @Test
    fun aResponseVaryingOnAHeaderTheKeyCannotTellApartIsNotStored() = runTest {
        val server = Server(
            ok(project("Tagged"), "ETag" to "\"v1\"", "Vary" to "Accept, X-Request-Tag"),
            ok(project("Plain"), "ETag" to "\"v2\"", "Vary" to "Accept, Accept-Encoding, Authorization"),
        )
        val account = client(server).forAccount("12345")
        account.projects.get(1L)
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }
        account.projects.get(1L)
        assertEquals("Plain", account.projects.get(1L, requestOptions = cacheOnly).name)
    }

    @Test
    fun aCacheOnlyReadWithConfigureMissesUnlessAnIdentityBindsThePartition() = runTest {
        val noop: io.ktor.client.request.HttpRequestBuilder.() -> Unit = {}
        val unbound = client(Server(ok(project("Mine"), "ETag" to "\"v1\""))).forAccount("12345")
        unbound.projects.get(1L)
        assertFailsWith<BasecampException.CacheMiss> {
            unbound.projects.get(1L, requestOptions = cacheOnly.withConfigure(noop))
        }
        val bound = client(Server(ok(project("Mine"), "ETag" to "\"v1\"")), identity = "u1").forAccount("12345")
        bound.projects.get(1L)
        assertEquals("Mine", bound.projects.get(1L, requestOptions = cacheOnly.withConfigure(noop)).name)
    }

    @Test
    fun clearCacheClearsOnlyTheClientsOwnDerivedPartition() = runTest {
        val store = InMemoryCache()
        val a = client(Server(ok(project("A"), "ETag" to "\"a\"")), store = store, token = "token-a")
        val b = client(Server(ok(project("B"), "ETag" to "\"b\"")), store = store, token = "token-b")
        a.forAccount("12345").projects.get(1L)
        b.forAccount("12345").projects.get(1L)

        a.clearCache()

        assertFailsWith<BasecampException.CacheMiss> { a.forAccount("12345").projects.get(1L, requestOptions = cacheOnly) }
        assertEquals("B", b.forAccount("12345").projects.get(1L, requestOptions = cacheOnly).name)
        // The derived partition is "credential:" + 16 hex of SHA-256(Authorization).
        assertNotNull(store.get(credentialPartition("Bearer token-b"), projectUrl))
        assertEquals(
            "credential:" + sha256Hex("Bearer token-b".encodeToByteArray()).take(16),
            credentialPartition("Bearer token-b"),
        )
    }

    @Test
    fun sha256IsTheRealDigest() {
        assertEquals(
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            sha256Hex(ByteArray(0)),
        )
    }

    // (4) stale on error ---------------------------------------------------

    @Test
    fun aFailedRevalidationEmitsTheCachedValueThenTheErrorAndKeepsTheEntry() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("Old"), "ETag" to "\"v1\""), status(503))
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)

        val emitted = mutableListOf<Observed<String>>()
        var failure: Throwable? = null
        client.observe { options -> account.projects.get(1L, requestOptions = options).name }
            .catch { failure = it }
            .collect { emitted.add(it) }

        assertEquals(listOf(Observed("Old", ObservedSource.Cache)), emitted)
        val api = assertIs<BasecampException.Api>(failure)
        assertEquals(503, api.httpStatus)
        assertTrue(api.retryable)
        assertNotNull(store.get("u1", projectUrl))
    }

    @Test
    fun a404RemovesTheEntry() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("Old"), "ETag" to "\"v1\""), status(404))
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)

        assertFailsWith<BasecampException.NotFound> { account.projects.get(1L) }
        assertNull(store.get("u1", projectUrl))
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }
    }

    @Test
    fun a401RemovesTheEntry() = runTest {
        val store = InMemoryCache()
        val client = client(Server(ok(project("Old"), "ETag" to "\"v1\""), status(401)), store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)
        assertFailsWith<BasecampException.Auth> { account.projects.get(1L) }
        assertNull(store.get("u1", projectUrl))
    }

    @Test
    fun a2xxWithoutValidatorsRemovesTheEntry() = runTest {
        val store = InMemoryCache()
        val client = client(Server(ok(project("Old"), "ETag" to "\"v1\""), ok(project("New"))), store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)
        assertEquals("New", account.projects.get(1L).name)
        assertNull(store.get("u1", projectUrl))
    }

    // (5) cacheOnly ------------------------------------------------------

    @Test
    fun cacheOnlyHitSendsNothingAndFiresNoRequestHook() = runTest {
        val hooks = Recorded()
        val server = Server(ok(project("Stored"), "ETag" to "\"v1\""))
        val client = client(server, hooks = hooks)
        val account = client.forAccount("12345")
        account.projects.get(1L)

        assertEquals("Stored", account.projects.get(1L, requestOptions = cacheOnly).name)
        assertEquals(1, server.requests.size)
        assertEquals(1, hooks.requestEnds.size)
        assertEquals(2, hooks.operationEnds.size)
        assertNull(hooks.operationEnds[1].error)
    }

    @Test
    fun cacheOnlyMissThrowsCacheMissAndSendsNothing() = runTest {
        val hooks = Recorded()
        val server = Server()
        val client = client(server, hooks = hooks)

        val e = assertFailsWith<BasecampException.CacheMiss> {
            client.forAccount("12345").projects.get(1L, requestOptions = cacheOnly)
        }
        assertEquals("cache_miss", e.code)
        assertEquals(11, e.exitCode)
        assertFalse(e.retryable)
        assertEquals(0, server.requests.size)
        assertEquals(0, hooks.requestEnds.size)
        assertIs<BasecampException.CacheMiss>(hooks.operationEnds.single().error)
    }

    // (6) networkOnly ----------------------------------------------------

    @Test
    fun networkOnlySendsNoValidatorsAndStoresTheResult() = runTest {
        val store = InMemoryCache()
        val server = Server(
            ok(project("Old"), "ETag" to "\"v1\""),
            ok(project("New"), "ETag" to "\"v2\""),
            status(304),
        )
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)

        assertEquals("New", account.projects.get(1L, requestOptions = networkOnly).name)
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
        // With a store, the policy is the SDK's to act on: no directive goes out.
        assertNull(server.requests[1].headers[HttpHeaders.CacheControl])
        assertEquals("\"v2\"", store.get("u1", projectUrl)?.etag)
        assertEquals("New", account.projects.get(1L).name)
        assertEquals("\"v2\"", server.requests[2].headers[HttpHeaders.IfNoneMatch])
    }

    // (7) corrupt entries ----------------------------------------------------

    private fun corrupt(etag: String = "\"v1\"") =
        CachedResponse(etag, null, "not json at all".encodeToByteArray(), mapOf("Content-Type" to listOf("application/json")))

    @Test
    fun aCorruptEntryIsAMissThatIsRemovedAndRefetchedUnconditionally() = runTest {
        val store = InMemoryCache()
        store.set("u1", projectUrl, corrupt())
        val server = Server(status(304), ok(project("Fresh"), "ETag" to "\"v2\""))
        val client = client(server, store = store, identity = "u1")

        val result = client.forAccount("12345").projects.get(1L)

        assertEquals("Fresh", result.name)
        assertEquals(2, server.requests.size)
        assertEquals("\"v1\"", server.requests[0].headers[HttpHeaders.IfNoneMatch])
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
        assertEquals("\"v2\"", store.get("u1", projectUrl)?.etag)
    }

    @Test
    fun aCorruptEntryUnderCacheOnlyIsACacheMissAndIsRemoved() = runTest {
        val store = InMemoryCache()
        store.set("u1", projectUrl, corrupt())
        val server = Server()
        val client = client(server, store = store, identity = "u1")

        assertFailsWith<BasecampException.CacheMiss> {
            client.forAccount("12345").projects.get(1L, requestOptions = cacheOnly)
        }
        assertNull(store.get("u1", projectUrl))
        assertEquals(0, server.requests.size)
    }

    @Test
    fun aCorruptPageOfAWalkIsRefetchedAndTheWalkFollowsTheFreshLink() = runTest {
        val store = InMemoryCache()
        val p1 = project("One")
        val p2 = project("Two").replace("\"id\":1", "\"id\":2")
        val page2Url = "$base/12345/projects.json?page=2"
        val server = Server(
            ok("[$p1]", "ETag" to "\"p1\"", "Link" to "<$page2Url>; rel=\"next\""),
            ok("[$p2]", "ETag" to "\"p2\""),
            status(304),
            status(304),
            ok("[$p2]", "ETag" to "\"p2b\""),
        )
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.list()
        store.set("u1", page2Url, corrupt("\"p2\""))

        assertEquals(listOf("One", "Two"), account.projects.list().map { it.name })
        assertEquals(5, server.requests.size)
        assertNull(server.requests[4].headers[HttpHeaders.IfNoneMatch])
    }

    @Test
    fun aStoreThatThrowsIsAMiss() = runTest {
        val throwing = object : ResponseCache {
            override val persistent = false
            override suspend fun get(partition: String, url: String): CachedResponse? = error("disk on fire")
            override suspend fun set(partition: String, url: String, response: CachedResponse) = error("disk on fire")
            override suspend fun remove(partition: String, url: String) = error("disk on fire")
            override suspend fun clear(partition: String) {}
            override suspend fun clearAll() {}
        }
        val server = Server(ok(project("A"), "ETag" to "\"v1\""))
        val client = client(server, store = throwing)
        assertEquals("A", client.forAccount("12345").projects.get(1L).name)
        assertNull(server.requests[0].headers[HttpHeaders.IfNoneMatch])
    }

    // (8) no store ---------------------------------------------------------

    @Test
    fun noStoreSendsThePolicyAsCacheControlAndTheTransportSeesTheKey() = runTest {
        val server = Server(ok(project("A")), ok(project("A")), ok(project("A")), ok(project("A")))
        val account = client(server, store = null).forAccount("12345")

        account.projects.get(1L, requestOptions = cacheOnly)
        account.projects.get(1L, requestOptions = networkOnly)
        account.projects.get(1L, requestOptions = cacheOnly.withHeader("Cache-Control", "max-age=0"))
        account.projects.get(1L)

        assertEquals("only-if-cached", server.requests[0].headers[HttpHeaders.CacheControl])
        assertEquals(CachePolicy.CacheOnly, server.requests[0].attributes[CachePolicy.Key])
        assertEquals("no-cache", server.requests[1].headers[HttpHeaders.CacheControl])
        assertEquals(listOf("max-age=0"), server.requests[2].headers.getAll(HttpHeaders.CacheControl))
        assertNull(server.requests[3].headers[HttpHeaders.CacheControl])
    }

    @Test
    fun aCallerIfNoneMatchMakesTheStoreStepAside() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("A"), "ETag" to "\"v1\""), status(304))
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L, requestOptions = RequestOptions().withHeader("If-None-Match", "\"mine\""))
        assertEquals(0, store.size())
        // A 304 with no entry is surfaced as §11 surfaces it, not answered from a store.
        assertFailsWith<BasecampException> {
            account.projects.get(1L, requestOptions = RequestOptions().withHeader("if-none-match", "\"mine\""))
        }
        assertEquals("\"mine\"", server.requests[1].headers[HttpHeaders.IfNoneMatch])
    }

    @Test
    fun cacheOnlyWithACallerIfNoneMatchStillSendsNothing() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("Stored"), "ETag" to "\"v1\""))
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)
        val withCallerValidator = cacheOnly.withHeader("If-None-Match", "\"mine\"")

        assertEquals("Stored", account.projects.get(1L, requestOptions = withCallerValidator).name)
        store.clearAll()
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = withCallerValidator) }
        // Only the seeding read went out.
        assertEquals(1, server.requests.size)
    }

    @Test
    fun aCallerIfModifiedSinceStepsTheStoreAsideExceptUnderCacheOnly() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("Stored"), "ETag" to "\"v1\""), ok(project("Fresh"), "ETag" to "\"v2\""))
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        account.projects.get(1L)
        val since = "Wed, 01 Jan 2025 00:00:00 GMT"

        val fresh = account.projects.get(1L, requestOptions = RequestOptions().withHeader("if-modified-since", since))

        assertEquals("Fresh", fresh.name)
        // The store sent no validator of its own and kept what it held.
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
        assertEquals(since, server.requests[1].headers[HttpHeaders.IfModifiedSince])
        assertEquals("\"v1\"", store.get("u1", projectUrl)?.etag)
        // Under cacheOnly it still answers from the store, sending nothing.
        assertEquals("Stored", account.projects.get(1L, requestOptions = cacheOnly.withHeader("If-Modified-Since", since)).name)
        assertEquals(2, server.requests.size)
    }

    @Test
    fun withACacheIdentityCacheOnlyAndClearCacheNeverRunTheAuthStrategy() = runTest {
        var authCalls = 0
        val server = Server(ok(project("Stored"), "ETag" to "\"v1\""))
        val client = testBasecampClient {
            auth(AuthStrategy { authCalls++; it.headers.append(HttpHeaders.Authorization, "Bearer t") })
            baseUrl = base
            engine = server.engine
            enableCache = true
            cacheIdentity = "u1"
            enableRetry = false
        }
        val account = client.forAccount("12345")
        account.projects.get(1L)
        assertEquals(1, authCalls)

        assertEquals("Stored", account.projects.get(1L, requestOptions = cacheOnly).name)
        client.clearCache()
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }

        assertEquals(1, authCalls)
        assertEquals(1, server.requests.size)
    }

    /** Stands in for a generated streaming list, which no service emits yet. */
    private class FlowService(client: AccountClient) : BaseService(client) {
        fun names(options: RequestOptions) = requestPaginatedAsFlow(
            OperationInfo("Projects", "ListProjects", "project", false),
            options,
            { httpGet("/projects.json") },
        ) { body -> Json.parseToJsonElement(body).jsonArray.map { it.jsonObject["name"]!!.jsonPrimitive.content } }
    }

    @Test
    fun aFlowWalkCarriesTheCallsOptionsToEveryPage() = runTest {
        val store = InMemoryCache()
        val page2 = "$base/12345/projects.json?page=2"
        val server = Server(
            ok("[${project("One")}]", "ETag" to "\"p1\"", "Link" to "<$page2>; rel=\"next\""),
            ok("[${project("Two")}]", "ETag" to "\"p2\""),
        )
        val client = client(server, store = store, identity = "u1")
        val service = FlowService(client.forAccount("12345"))

        assertEquals(listOf("One", "Two"), service.names(RequestOptions().withHeader("X-Probe", "1")).toList())
        assertEquals(listOf("1", "1"), server.requests.map { it.headers["X-Probe"] })

        // A cacheOnly walk is the store's, page 2 included: nothing more is sent.
        assertEquals(listOf("One", "Two"), service.names(cacheOnly).toList())
        assertEquals(2, server.requests.size)
    }

    @Test
    fun aConfigureThatReaddressesTheReadLeavesTheStoreOutOfIt() = runTest {
        val store = InMemoryCache()
        val server = Server(
            ok(project("One"), "ETag" to "\"one\""),
            ok(project("Two"), "ETag" to "\"two\""),
            status(304),
            ok(project("One again"), "ETag" to "\"one-2\""),
        )
        val client = client(server, store = store, identity = "u1")
        val account = client.forAccount("12345")
        val toTwo = RequestOptions().withConfigure { url.encodedPath = url.encodedPath.replace("/projects/1", "/projects/2") }
        account.projects.get(1L)

        assertEquals("Two", account.projects.get(1L, requestOptions = toTwo).name)
        assertTrue(server.requests[1].url.encodedPath.endsWith("/projects/2"))
        // None of 1's validators went with it, and 1's entry is untouched.
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
        assertEquals("One", account.projects.get(1L, requestOptions = cacheOnly).name)
        // A 304 to the readdressed request is the wire's, not 1's stored body.
        assertFailsWith<BasecampException> { account.projects.get(1L, requestOptions = toTwo) }
        assertEquals(1, store.size())

        // A configure that leaves the URL alone still revalidates and stores.
        val untouched = RequestOptions().withConfigure { headers.append("X-Probe", "1") }
        assertEquals("One again", account.projects.get(1L, requestOptions = untouched).name)
        assertEquals("\"one\"", server.requests[3].headers[HttpHeaders.IfNoneMatch])
        assertEquals("\"one-2\"", store.get("u1", projectUrl)?.etag)
    }

    @Test
    fun aConfigureThatSwapsTheCredentialLeavesTheStoreOutOfIt() = runTest {
        for (identity in listOf(null, "u1")) {
            val store = InMemoryCache()
            val server = Server(
                ok(project("Mine"), "ETag" to "\"mine\""),
                ok(project("Theirs"), "ETag" to "\"theirs\""),
                status(304, "ETag" to "\"mine\""),
            )
            val client = client(server, store = store, identity = identity)
            val account = client.forAccount("12345")
            val asOther = RequestOptions().withConfigure { headers[HttpHeaders.Authorization] = "Bearer other" }
            account.projects.get(1L)

            assertEquals("Theirs", account.projects.get(1L, requestOptions = asOther).name)
            assertEquals("Bearer other", server.requests[1].headers[HttpHeaders.Authorization])
            // None of the plan's validators went with it, and nothing was stored.
            assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
            assertEquals(1, store.size())
            assertEquals("Mine", account.projects.get(1L, requestOptions = cacheOnly).name)
            // A 304 to the other credential is the wire's, not the plan's stored body.
            assertFailsWith<BasecampException> { account.projects.get(1L, requestOptions = asOther) }
            assertNull(server.requests[2].headers[HttpHeaders.IfNoneMatch])
            client.close()
        }
    }

    @Test
    fun aValidatorOfConfiguresOwnIsNotAnsweredFromTheStore() = runTest {
        for (policy in listOf(CachePolicy.Default, CachePolicy.NetworkOnly)) {
            val store = InMemoryCache()
            val server = Server(ok(project("One"), "ETag" to "\"v1\""), status(304, "ETag" to "\"v2\""))
            val client = client(server, store = store, identity = "u1")
            val account = client.forAccount("12345")
            account.projects.get(1L)
            val own = RequestOptions.with(CachePolicy.Key, policy).withConfigure { headers[HttpHeaders.IfNoneMatch] = "\"v2\"" }
            assertFailsWith<BasecampException> { account.projects.get(1L, requestOptions = own) }
            assertEquals("\"v2\"", server.requests[1].headers[HttpHeaders.IfNoneMatch])
            assertEquals("\"v1\"", store.get("u1", projectUrl)?.etag)
            client.close()
        }
    }

    @Test
    fun aConfigureThatRemovesTheCredentialUnderAnIdentityStoresNothing() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("Anon"), "ETag" to "\"anon\""))
        val client = client(server, store = store, identity = "u1")
        val anonymous = RequestOptions().withConfigure { headers.remove(HttpHeaders.Authorization) }
        client.forAccount("12345").projects.get(1L, requestOptions = anonymous)
        assertNull(server.requests[0].headers[HttpHeaders.Authorization])
        assertEquals(0, store.size())
    }

    @Test
    fun aConfigureThatChangesTheMethodIsNotStoredAsTheGet() = runTest {
        val store = InMemoryCache()
        val server = Server(ok(project("One"), "ETag" to "\"one\""), ok(project("Other"), "ETag" to "\"other\""))
        val client = client(server, store = store)
        val account = client.forAccount("12345")
        account.projects.get(1L)
        account.projects.get(1L, requestOptions = RequestOptions().withConfigure { method = HttpMethod.Put })
        assertEquals(HttpMethod.Put, server.requests[1].method)
        assertNull(server.requests[1].headers[HttpHeaders.IfNoneMatch])
        assertEquals("One", account.projects.get(1L, requestOptions = cacheOnly).name)
    }

    @Test
    fun aCachedGetAuthenticatesOncePerAttempt() = runTest {
        var tokenCalls = 0
        val server = Server(ok(project("A"), "ETag" to "\"v1\""), status(503), status(304))
        val client = testBasecampClient {
            accessToken { tokenCalls++; "token-a" }
            baseUrl = base
            engine = server.engine
            enableCache = true
        }
        val account = client.forAccount("12345")
        account.projects.get(1L)
        assertEquals(1, tokenCalls)
        assertEquals("A", account.projects.get(1L).name)
        // Two attempts (503, then 304), one token call each: none spent deriving the partition.
        assertEquals(3, tokenCalls)
        assertEquals("\"v1\"", server.requests[2].headers[HttpHeaders.IfNoneMatch])
    }

    @Test
    fun anAuthFailureOnACachedGetIsMappedAsOnAnyRequest() = runTest {
        val hooks = Recorded()
        val boom = IllegalStateException("keychain locked")
        val server = Server()
        val client = testBasecampClient {
            auth(AuthStrategy { throw boom })
            baseUrl = base
            engine = server.engine
            enableCache = true
            this.hooks = hooks
        }
        val thrown = assertFailsWith<IllegalStateException> { client.forAccount("12345").projects.get(1L) }
        assertEquals(boom, thrown)
        // The request-level hooks saw the failed attempt, as for an uncached request.
        assertEquals(boom, hooks.requestEnds.single().error)
        assertEquals(0, server.requests.size)
    }

    @Test
    fun observeOnAClientWithNoPartitionSendsOneRequestAndEmitsNothingFromTheStore() = runTest {
        val server = Server(ok(project("Fresh"), "ETag" to "\"v1\""))
        // Signs with nothing and names no cacheIdentity: there is no partition to read.
        val client = testBasecampClient {
            auth(AuthStrategy { })
            baseUrl = base
            engine = server.engine
            enableCache = true
            enableRetry = false
        }
        val account = client.forAccount("12345")

        val emissions = client.observe { options -> account.projects.get(1L, requestOptions = options) }.toList()

        assertEquals(listOf(ObservedSource.Network), emissions.map { it.source })
        assertEquals(1, server.requests.size)
        assertFailsWith<BasecampException.CacheMiss> { account.projects.get(1L, requestOptions = cacheOnly) }
        assertEquals(1, server.requests.size)
    }

    @Test
    fun anInMemoryEntryIsUnchangedByItsCallersArrays() = runTest {
        val store = InMemoryCache()
        val body = byteArrayOf(1, 2, 3)
        val links = mutableListOf("a")
        store.set("p", "u", CachedResponse("\"v1\"", null, body, mapOf("Link" to links)))
        body[0] = 9
        links.add("b")
        store.get("p", "u")!!.body[1] = 9

        val held = store.get("p", "u")!!
        assertContentEquals(byteArrayOf(1, 2, 3), held.body)
        assertEquals(listOf("a"), held.headers["Link"])
    }

    @Test
    fun theCacheHoldsNoNonGet() = runTest {
        val store = InMemoryCache()
        val server = Server(status(204, "ETag" to "\"v1\""))
        client(server, store = store, identity = "u1").forAccount("12345").projects.trash(1L)
        assertEquals(0, store.size())
    }

    // (9) configuration ------------------------------------------------------

    private class PersistentStore : ResponseCache {
        override val persistent = true
        override suspend fun get(partition: String, url: String): CachedResponse? = null
        override suspend fun set(partition: String, url: String, response: CachedResponse) {}
        override suspend fun remove(partition: String, url: String) {}
        override suspend fun clear(partition: String) {}
        override suspend fun clearAll() {}
    }

    @Test
    fun aPersistentStoreWithoutAnIdentityIsAUsageError() {
        assertFailsWith<BasecampException.Usage> {
            BasecampClient { accessToken("t"); cache = PersistentStore() }
        }
        BasecampClient { accessToken("t"); cache = PersistentStore(); cacheIdentity = "user-1" }.close()
    }

    @Test
    fun anEmptyOrCredentialPrefixedIdentityIsAUsageError() {
        assertFailsWith<BasecampException.Usage> { BasecampClient { accessToken("t"); enableCache = true; cacheIdentity = "" } }
        assertFailsWith<BasecampException.Usage> {
            BasecampClient { accessToken("t"); enableCache = true; cacheIdentity = "credential:abc" }
        }
    }

    @Test
    fun enableCacheTurnsOnAnInMemoryStore() = runTest {
        val server = Server(ok(project("A"), "ETag" to "\"v1\""))
        val client = testBasecampClient {
            accessToken("t"); baseUrl = base; engine = server.engine; enableCache = true
        }
        client.forAccount("12345").projects.get(1L)
        assertEquals("A", client.forAccount("12345").projects.get(1L, requestOptions = cacheOnly).name)
    }

    @Test
    fun inMemoryCacheEvictsTheOldestInserted() = runTest {
        val store = InMemoryCache(maxEntries = 2)
        val e = CachedResponse("\"e\"", null, ByteArray(0))
        store.set("p", "1", e)
        store.set("p", "2", e)
        store.set("q", "3", e)
        assertNull(store.get("p", "1"))
        assertNotNull(store.get("p", "2"))
        assertNotNull(store.get("q", "3"))
    }
}
