package com.basecamp.sdk

import com.basecamp.sdk.generated.services.CreateProjectBody
import com.basecamp.sdk.generated.attachments
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.reports
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.*
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.*
import io.ktor.http.content.OutgoingContent
import io.ktor.http.content.TextContent
import io.ktor.util.AttributeKey
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

private typealias HttpRequestBuilderBlock = io.ktor.client.request.HttpRequestBuilder.() -> Unit

/** SPEC.md §13 "Per-Call Request Options". */
class RequestOptionsTest {

    private enum class CachePolicy { NetworkOnly, CacheThenNetwork }

    private val cachePolicyKey = AttributeKey<CachePolicy>("TestCachePolicy")

    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1"}"""

    private val jsonHeaders = headersOf(HttpHeaders.ContentType, "application/json")

    /** Everything the engine saw, plus what an app plugin read from each request's attributes. */
    private class Seen {
        val requests = mutableListOf<HttpRequestData>()
        val pluginPolicies = mutableListOf<Any?>()
    }

    /**
     * An app-owned HttpClient whose plugin reads the cache policy from the
     * request's attributes — the Android app's shape — over [engine].
     */
    private fun appClient(seen: Seen, engine: MockEngine): BasecampClient {
        val key = cachePolicyKey
        val http = HttpClient(engine) {
            install(createClientPlugin("CachePolicyProbe") {
                onRequest { request, _ -> seen.pluginPolicies.add(request.attributes.getOrNull(key)) }
            })
        }
        return testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            httpClient = http
        }
    }

    private fun engine(seen: Seen, vararg responses: (MockRequestHandleScope).() -> HttpResponseData): MockEngine {
        var i = 0
        return MockEngine { request ->
            seen.requests.add(request)
            val r = responses.getOrElse(i++) { responses.last() }
            r()
        }
    }

    private fun ok(body: String): MockRequestHandleScope.() -> HttpResponseData =
        { respond(body, HttpStatusCode.OK, jsonHeaders) }

    private val unavailable: MockRequestHandleScope.() -> HttpResponseData =
        { respond("", HttpStatusCode.ServiceUnavailable, jsonHeaders) }

    private val cacheThenNetwork = RequestOptions.Default
        .with(cachePolicyKey, CachePolicy.CacheThenNetwork)
        .withHeader("X-Request-Tag", "tag")

    @Test
    fun valuesAndHeadersReachEveryRetryAttempt() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, unavailable, ok(project)))
        client.forAccount("12345").projects.get(1L, requestOptions = cacheThenNetwork)

        assertEquals(2, seen.requests.size)
        for (r in seen.requests) {
            assertEquals("tag", r.headers["X-Request-Tag"])
            assertEquals(CachePolicy.CacheThenNetwork, r.attributes[cachePolicyKey])
            assertSame(cacheThenNetwork, r.attributes[RequestOptions.Key])
        }
        assertEquals(listOf<Any?>(CachePolicy.CacheThenNetwork, CachePolicy.CacheThenNetwork), seen.pluginPolicies)
    }

    @Test
    fun valuesAndHeadersReachANetworkErrorRetry() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, { throw RuntimeException("connection reset") }, ok(project)))
        client.forAccount("12345").projects.get(1L, requestOptions = cacheThenNetwork)

        assertEquals(2, seen.requests.size)
        assertTrue(seen.requests.all { it.headers["X-Request-Tag"] == "tag" })
        assertTrue(seen.requests.all { it.attributes[cachePolicyKey] == CachePolicy.CacheThenNetwork })
    }

    @Test
    fun valuesAndHeadersReachEveryPageOfAWalk() = runTest {
        val seen = Seen()
        val page1: MockRequestHandleScope.() -> HttpResponseData = {
            respond("[$project]", HttpStatusCode.OK, headersOf(
                HttpHeaders.ContentType to listOf("application/json"),
                "Link" to listOf("</12345/projects.json?page=2>; rel=\"next\""),
            ))
        }
        val client = appClient(seen, engine(seen, page1, unavailable, ok("[$project]")))
        val result = client.forAccount("12345").projects.list(requestOptions = cacheThenNetwork)

        assertEquals(2, result.size)
        // page 1, page 2's 503, page 2's retry
        assertEquals(3, seen.requests.size)
        assertTrue(seen.requests.all { it.headers["X-Request-Tag"] == "tag" })
        assertTrue(seen.requests.all { it.attributes[cachePolicyKey] == CachePolicy.CacheThenNetwork })
        assertEquals(3, seen.pluginPolicies.count { it == CachePolicy.CacheThenNetwork })
    }

    @Test
    fun mutationAndVoidOperationsCarryOptions() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project), { respond("", HttpStatusCode.NoContent) }))
        val account = client.forAccount("12345")
        account.projects.create(CreateProjectBody(name = "P"), requestOptions = cacheThenNetwork)
        account.projects.trash(1L, requestOptions = cacheThenNetwork)

        assertEquals(2, seen.requests.size)
        assertTrue(seen.requests.all { it.headers["X-Request-Tag"] == "tag" })
        assertTrue(seen.requests.all { it.attributes[cachePolicyKey] == CachePolicy.CacheThenNetwork })
        // The SDK's own Content-Type still goes out on the POST.
        assertEquals(ContentType.Application.Json, seen.requests[0].body.contentType?.withoutParameters())
    }

    @Test
    fun configureRunsOnEveryAttemptAfterTheSdksHeaders() = runTest {
        val seen = Seen()
        val authSeenByConfigure = mutableListOf<String?>()
        val client = appClient(seen, engine(seen, unavailable, ok(project)))
        val options = RequestOptions(configure = {
            authSeenByConfigure.add(headers[HttpHeaders.Authorization])
            headers["X-Configured"] = "yes"
        })
        client.forAccount("12345").projects.get(1L, requestOptions = options)

        assertEquals(listOf<String?>("Bearer test-token", "Bearer test-token"), authSeenByConfigure)
        assertTrue(seen.requests.all { it.headers["X-Configured"] == "yes" })
    }

    @Test
    fun configureMayOverrideAnOwnedHeader() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
            headers[HttpHeaders.UserAgent] = "app-chosen"
        }))
        assertEquals("app-chosen", seen.requests.single().headers[HttpHeaders.UserAgent])
    }

    @Test
    fun aThrowingConfigureSurfacesRawAndIsNotRetried() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        var runs = 0
        // Not assertSame: coroutine stack-trace recovery may hand back a copy of
        // the exception, so the type and message are what identify it.
        val thrown = assertFailsWith<IllegalStateException> {
            client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
                runs++
                throw IllegalStateException("app bug")
            }))
        }
        assertEquals("app bug", thrown.message)
        assertEquals(1, runs, "a throwing configure must not be retried")
        assertEquals(0, seen.requests.size)
    }

    @Test
    fun ownedHeadersAreRefusedBeforeAnyRequestInAnyCase() = runTest {
        for (name in listOf("Authorization", "authorization", "USER-AGENT", "accept", "Content-type")) {
            val seen = Seen()
            val client = appClient(seen, engine(seen, ok("[]")))
            val e = assertFailsWith<BasecampException.Usage>(name) {
                client.forAccount("12345").projects.list(requestOptions = RequestOptions.Default.withHeader(name, "x"))
            }
            assertEquals("usage", e.code)
            assertEquals(0, seen.requests.size, name)
        }
    }

    @Test
    fun transportHeadersAreRefusedAsUsageBeforeAnyRequest() = runTest {
        for (name in listOf("Host", "content-length", "Transfer-Encoding", "connection", "Keep-Alive", "upgrade", "Expect", "te", "Trailer")) {
            val seen = Seen()
            val client = appClient(seen, engine(seen, ok("[]")))
            val e = assertFailsWith<BasecampException.Usage>(name) {
                client.forAccount("12345").projects.list(requestOptions = RequestOptions.Default.withHeader(name, "0"))
            }
            assertEquals("usage", e.code)
            assertEquals(0, seen.requests.size, name)
        }
    }

    @Test
    fun unsafeHeadersAreRefusedBeforeAnyRequest() = runTest {
        val bad = listOf(
            "X-Request-Tag" to "a\r\nX-Injected: 1",
            "X-Request-Tag" to "a\nb",
            "X-Request-Tag" to "a\u0000b",
            "X-Request-Tag" to "a\u0001b",
            "X-Request-Tag" to "a\u007fb",
            "X Bad" to "v",
            "X-Bad:" to "v",
            "" to "v",
        )
        for ((name, value) in bad) {
            val seen = Seen()
            val client = appClient(seen, engine(seen, ok("[]")))
            assertFailsWith<BasecampException.Usage>("$name=$value") {
                client.forAccount("12345").projects.list(requestOptions = RequestOptions(headers = mapOf(name to value)))
            }
            assertEquals(0, seen.requests.size, "$name=$value")
        }
    }

    @Test
    fun headerNamesDifferingOnlyByCaseAreRefusedBeforeAnyRequest() = runTest {
        val cases = listOf(
            RequestOptions(headers = mapOf("X-Trace" to "a", "x-trace" to "b")),
            RequestOptions.Default.withHeader("X-Trace", "a").withHeader("X-TRACE", "b"),
        )
        for (options in cases) {
            val seen = Seen()
            val client = appClient(seen, engine(seen, ok("[]")))
            val e = assertFailsWith<BasecampException.Usage>(options.toString()) {
                client.forAccount("12345").projects.list(requestOptions = options)
            }
            assertEquals("usage", e.code)
            assertEquals(0, seen.requests.size, options.toString())
        }
    }

    @Test
    fun configureMayNotChangeTheMethod() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        val e = assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = { method = HttpMethod.Delete }))
        }
        assertEquals("usage", e.code)
        assertEquals(0, seen.requests.size)
    }

    @Test
    fun configureMayNotMoveTheRequestToAnotherOrigin() = runTest {
        val moves: List<HttpRequestBuilderBlock> = listOf(
            { url.host = "evil.example" },
            { url.protocol = URLProtocol.HTTPS },
            { url.port = 3001 },
            { url.takeFrom("https://evil.example/x.json") },
        )
        for ((i, move) in moves.withIndex()) {
            val seen = Seen()
            val client = appClient(seen, engine(seen, ok(project)))
            val e = assertFailsWith<BasecampException.Usage>("move $i") {
                client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = move))
            }
            assertEquals("usage", e.code)
            assertEquals(0, seen.requests.size, "move $i must send nothing")
        }
    }

    @Test
    fun configureMayChangeAnythingButTheOrigin() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
            url.host = "LOCALHOST"
            url.port = 3000
            url.parameters.append("trace", "1")
        }))
        val sent = seen.requests.single().url
        assertEquals("1", sent.parameters["trace"])
        assertEquals(3000, sent.port)
    }

    @Test
    fun aConfigureThatMovesTheOriginOnARetryIsRefusedOnThatAttempt() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, unavailable, ok(project)))
        var runs = 0
        assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
                if (++runs == 2) url.host = "evil.example"
            }))
        }
        assertEquals(2, runs)
        assertEquals(1, seen.requests.size, "the moved retry must not be sent")
    }

    /**
     * A redirect engine: the API origin 302s to [location]; anything else gets
     * the project. Ktor's HttpRedirect (on by default, on the SDK's client and
     * on an injected one alike) follows it.
     */
    private fun redirectingEngine(seen: Seen, location: String): MockEngine = MockEngine { request ->
        seen.requests.add(request)
        if (!request.url.encodedPath.contains("elsewhere")) {
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, location))
        } else {
            respond(project, HttpStatusCode.OK, jsonHeaders)
        }
    }

    private suspend fun followRedirect(target: String, injected: Boolean): Seen {
        val seen = Seen()
        val engine = redirectingEngine(seen, target)
        val client = if (injected) appClient(seen, engine) else testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            this.engine = engine
        }
        client.forAccount("12345").projects.get(1L, requestOptions = cacheThenNetwork)
        assertEquals(2, seen.requests.size, "the redirect must be followed")
        return seen
    }

    @Test
    fun aCrossOriginRedirectCarriesNeitherAuthorizationNorCallerHeaders() = runTest {
        // The SDK's own client: it owns the redirect policy, so it strips both.
        val hop = followRedirect("http://other.example:4000/elsewhere.json", injected = false).requests[1]
        assertEquals("other.example", hop.url.host)
        assertNull(hop.headers[HttpHeaders.Authorization])
        assertNull(hop.headers["X-Request-Tag"])
    }

    @Test
    fun aCrossOriginRedirectIsNotFollowedWhenConfigureIsSet() = runTest {
        // configure may add a header the SDK does not know by name, so the SDK's
        // own client refuses the hop rather than strip what it can see.
        val seen = Seen()
        val client = testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            engine = redirectingEngine(seen, "http://other.example:4000/elsewhere.json")
        }
        val refused = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
                headers["X-API-Key"] = "secret"
            }))
        }
        assertEquals(1, seen.requests.size, "the cross-origin hop must not be sent")
        // SPEC §13 "Redirect Handling": the unfollowed 3xx is api_error, naming the origin only.
        assertEquals(302, refused.httpStatus)
        assertTrue("http://other.example:4000" in refused.message!!, refused.message)
        assertFalse("elsewhere" in refused.message!!, refused.message)

        // A same-origin hop is still followed, configure and all.
        val same = Seen()
        val sameClient = testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            engine = redirectingEngine(same, "http://localhost:3000/12345/elsewhere.json")
        }
        sameClient.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = {
            headers["X-API-Key"] = "secret"
        }))
        assertEquals("secret", same.requests[1].headers["X-API-Key"])
    }

    @Test
    fun anInjectedClientsCrossOriginRedirectIsNotFollowed() = runTest {
        // Ktor's HttpRedirect drops only Authorization, and the app's plugins
        // run on every hop, so the SDK refuses its requests' hop off the API
        // origin on an injected client rather than strip it (parity with Go
        // under a caller's transport).
        val seen = Seen()
        val client = appClient(seen, redirectingEngine(seen, "http://other.example:4000/elsewhere.json"))
        val refused = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.get(1L, requestOptions = cacheThenNetwork)
        }
        assertEquals(1, seen.requests.size, "the cross-origin hop must not be sent")
        assertEquals(302, refused.httpStatus)
        assertTrue("http://other.example:4000" in refused.message!!, refused.message)
        assertFalse("elsewhere" in refused.message!!, refused.message)
    }

    @Test
    fun aSameOriginRedirectKeepsCallerHeaders() = runTest {
        for (injected in listOf(false, true)) {
            val hop = followRedirect("http://localhost:3000/12345/elsewhere.json", injected).requests[1]
            assertEquals("tag", hop.headers["X-Request-Tag"], "injected=$injected")
            assertEquals("Bearer test-token", hop.headers[HttpHeaders.Authorization], "injected=$injected")
        }
    }

    @Test
    fun emptyOptionsChangeNothing() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        val account = client.forAccount("12345")
        account.projects.get(1L)
        account.projects.get(1L, requestOptions = RequestOptions.Default)
        account.projects.get(1L, requestOptions = RequestOptions())

        assertEquals(3, seen.requests.size)
        val first = seen.requests[0]
        for (r in seen.requests) {
            assertEquals(first.url, r.url)
            assertEquals(first.method, r.method)
            assertEquals(first.headers.entries().map { it.key to it.value }.toSet(),
                r.headers.entries().map { it.key to it.value }.toSet())
            assertNull(r.attributes.getOrNull(RequestOptions.Key))
        }
    }

    @Test
    fun valuesNeverReachTheWire() = runTest {
        val secretKey = AttributeKey<String>("TestSecret")
        val secret = "s3cret-value-never-sent"
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        client.forAccount("12345").projects.create(
            CreateProjectBody(name = "P"),
            requestOptions = RequestOptions.Default.with(secretKey, secret),
        )

        val r = seen.requests.single()
        assertEquals(secret, r.attributes[secretKey])
        assertFalse(r.headers.entries().any { (k, v) -> secret in k || v.any { secret in it } })
        assertFalse(secret in r.url.toString())
        val body = (r.body as? TextContent)?.text ?: (r.body as? OutgoingContent.ByteArrayContent)?.bytes()?.decodeToString()
        assertFalse(body != null && secret in body)
        assertFalse(secret in RequestOptions.Default.with(secretKey, secret).toString())
    }

    @Test
    fun optionsDoNotPersistPastTheCall() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok(project)))
        val account = client.forAccount("12345")
        account.projects.get(1L, requestOptions = cacheThenNetwork)
        account.projects.get(1L)

        assertEquals("tag", seen.requests[0].headers["X-Request-Tag"])
        assertNull(seen.requests[1].headers["X-Request-Tag"])
        assertNull(seen.requests[1].attributes.getOrNull(cachePolicyKey))
        assertEquals(listOf<Any?>(CachePolicy.CacheThenNetwork, null), seen.pluginPolicies)
    }

    @Test
    fun aWrappedWalkThroughTheCompatOverloadCarriesOptionsToEveryPage() = runTest {
        val seen = Seen()
        val wrapped = """{"person":{"id":45678,"name":"Victor Cooper"},"events":[]}"""
        val page1: MockRequestHandleScope.() -> HttpResponseData = {
            respond(wrapped, HttpStatusCode.OK, headersOf(
                HttpHeaders.ContentType to listOf("application/json"),
                "Link" to listOf("</12345/reports/users/progress/7.json?page=2>; rel=\"next\""),
            ))
        }
        val client = appClient(seen, engine(seen, page1, ok(wrapped)))
        // personProgress is wrapped-paginated, and this is its PaginationOptions bridge.
        val result = client.forAccount("12345").reports.personProgress(7L, requestOptions = cacheThenNetwork)

        assertEquals(45678L, result.person.id)
        assertEquals(2, seen.requests.size)
        assertTrue(seen.requests.all { it.headers["X-Request-Tag"] == "tag" })
        assertTrue(seen.requests.all { it.attributes[cachePolicyKey] == CachePolicy.CacheThenNetwork })
    }

    @Test
    fun aBinaryUploadCarriesOptions() = runTest {
        val seen = Seen()
        val client = appClient(seen, engine(seen, ok("""{"attachable_sgid":"x"}""")))
        client.forAccount("12345").attachments.create(
            byteArrayOf(1, 2, 3), "image/png", "a.png", requestOptions = cacheThenNetwork,
        )
        val r = seen.requests.single()
        assertEquals("tag", r.headers["X-Request-Tag"])
        assertEquals(CachePolicy.CacheThenNetwork, r.attributes[cachePolicyKey])
        assertEquals(ContentType.Image.PNG, r.body.contentType?.withoutParameters())
    }

    @Test
    fun aDefaultCallSurfacesTheAuthStrategysOwnExceptionInstance() = runTest {
        // The default path adds no coroutine scope, so nothing between the
        // request builder and the caller copies the exception.
        val boom = IllegalStateException("token store unavailable")
        val seen = Seen()
        val client = testBasecampClient {
            auth(AuthStrategy { throw boom })
            baseUrl = "http://localhost:3000"
            engine = engine(seen, ok(project))
        }
        val thrown = assertFailsWith<IllegalStateException> { client.forAccount("12345").projects.get(1L) }
        assertSame(boom, thrown)
        assertEquals(0, seen.requests.size)
    }

    @Test
    fun theCompanionWithStartsFromTheDefault() {
        val o = RequestOptions.with(cachePolicyKey, CachePolicy.NetworkOnly)
        assertEquals(CachePolicy.NetworkOnly, o[cachePolicyKey])
        assertTrue(o.headers.isEmpty())
    }

    @Test
    fun withIsImmutableAndReplacesSameKey() {
        val a = RequestOptions.Default.with(cachePolicyKey, CachePolicy.NetworkOnly)
        val b = a.with(cachePolicyKey, CachePolicy.CacheThenNetwork)
        assertEquals(CachePolicy.NetworkOnly, a[cachePolicyKey])
        assertEquals(CachePolicy.CacheThenNetwork, b[cachePolicyKey])
        assertEquals(1, b.keys.size)
        assertTrue(RequestOptions.Default.isEmpty)
        assertFalse(a.isEmpty)
    }
}
