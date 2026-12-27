package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.http.BasecampHttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.Url
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Duration

/**
 * The default stack under an [ExecutorRequest] it is handed, and its redirect
 * errors: the request's backoff curve, the auth strategy's headers, a body's
 * content type, what the hooks see of a download's hop 1, an executor's
 * final URL, and the redirect cap and errors (SPEC §6, §7, §9, §13).
 */
class DefaultExecutorStackTest {

    private val base = "https://3.basecampapi.com"
    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1","people":{"team":{"count":0,"sample":[]}}}"""
    private val json = headersOf(HttpHeaders.ContentType, "application/json")

    /** Hooks that record what they are shown. */
    private class Seen : BasecampHooks {
        val starts = mutableListOf<RequestInfo>()
        val ends = mutableListOf<Pair<RequestInfo, RequestResult>>()
        val retries = mutableListOf<Pair<RequestInfo, Long>>()
        override fun onRequestStart(info: RequestInfo) { starts += info }
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { ends += info to result }
        override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) { retries += info to delayMs }
    }

    private fun stack(
        seen: Seen = Seen(),
        sent: MutableList<HttpRequestData> = mutableListOf(),
        block: BasecampClientBuilder.() -> Unit = { accessToken("t") },
        answer: MockRequestHandleScope.(Int) -> HttpResponseData,
    ) = DefaultExecutor {
        block()
        baseUrl = base
        timeout = Duration.INFINITE
        hooks = seen
        engine = MockEngine { req ->
            sent += req
            answer(sent.size)
        }
    }

    private fun request(
        path: String = "/12345/projects.json",
        operation: String = "ListProjects",
        method: HttpMethod = HttpMethod.Get,
        headers: Headers = Headers.Empty,
        body: RequestBody? = null,
        policy: RetryPolicy = RetryPolicy.OPERATION_DEFAULT,
    ) = ExecutorRequest(
        OperationInfo(service = "Projects", operation = operation, resourceType = "project", isMutation = false),
        method, "$base$path", headers, body, true, RequestOptions.Default, policy,
    )

    // -- A7 / H6: the request's backoff curve --

    private suspend fun delaysUnder(backoff: RetryPolicy.Backoff, transport: Boolean): List<Long> {
        val seen = Seen()
        stack(seen) { n ->
            when {
                n == 4 -> respond("[]", HttpStatusCode.OK, json)
                transport -> throw RuntimeException("connection reset")
                else -> respond("", HttpStatusCode.ServiceUnavailable, json)
            }
        }.use { it.execute(request(policy = RetryPolicy(4, setOf(503), 1000, backoff))) }
        return seen.retries.map { it.second }
    }

    @Test
    fun theDefaultExecutorBacksOffOnTheRequestsCurve() = runTest {
        for (transport in listOf(false, true)) {
            val constant = delaysUnder(RetryPolicy.Backoff.Constant, transport)
            assertEquals(3, constant.size, "transport=$transport")
            assertTrue(constant.all { it in 1000L..1100L }, "constant, transport=$transport: $constant")

            val linear = delaysUnder(RetryPolicy.Backoff.Linear, transport)
            assertEquals(listOf(1000L, 2000L, 3000L), linear.map { it / 1000 * 1000 }, "linear, transport=$transport: $linear")

            val exponential = delaysUnder(RetryPolicy.Backoff.Exponential, transport)
            assertEquals(listOf(1000L, 2000L, 4000L), exponential.map { it / 1000 * 1000 }, "exponential, transport=$transport: $exponential")
        }
    }

    @Test
    fun aLinearOrConstantDelayIsHeldUnderTheCeiling() {
        assertTrue(BasecampHttpClient.calculateBackoffDelay(60_000L, 1, RetryPolicy.Backoff.Constant) <= 30_100L)
        assertTrue(BasecampHttpClient.calculateBackoffDelay(20_000L, 5, RetryPolicy.Backoff.Linear) <= 30_100L)
    }

    // -- H7: the auth strategy's headers win; a bad content type is usage --

    @Test
    fun theAuthStrategysHeaderWinsOverTheRequests() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        stack(sent = sent, block = { auth { it.headers[HttpHeaders.Authorization] = "Bearer real" } }) {
            respond("[]", HttpStatusCode.OK, json)
        }.use {
            it.execute(request(headers = Headers.build { append(HttpHeaders.Authorization, "Bearer stale"); append("X-Other", "kept") }))
        }
        assertEquals(listOf("Bearer real"), sent.single().headers.getAll(HttpHeaders.Authorization))
        assertEquals("kept", sent.single().headers["X-Other"])
    }

    @Test
    fun aBodyContentTypeThatDoesNotParseIsUsageAndNeverSent() = runTest {
        val sent = mutableListOf<HttpRequestData>()
        val e = assertFailsWith<BasecampException.Usage> {
            stack(sent = sent) { respond("{}", HttpStatusCode.OK, json) }.use {
                it.execute(request(method = HttpMethod.Post, body = RequestBody.bytes("x".encodeToByteArray(), "not a mime")))
            }
        }
        assertTrue("content type" in e.message!!, e.message)
        assertEquals(0, sent.size)
    }

    // -- M1: a download's hop 1 shows the hooks no query --

    @Test
    fun aDownloadHopOnesQueryNeverReachesTheDefaultExecutorsHooks() = runTest {
        val seen = Seen()
        stack(seen) { n ->
            if (n == 1) respond("", HttpStatusCode.ServiceUnavailable, json)
            else respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://storage.example/f?sig=SECRET"))
        }.use {
            it.execute(request(path = "/12345/blobs/a/download/r.pdf?sig=SECRET", operation = "DownloadURL"))
        }
        val urls = seen.starts.map { it.url } + seen.ends.map { it.first.url } + seen.retries.map { it.first.url }
        assertEquals(2, seen.starts.size)
        assertTrue(urls.isNotEmpty() && urls.none { "SECRET" in it }, "$urls")
        assertTrue(urls.all { it.endsWith("/12345/blobs/a/download/r.pdf") }, "$urls")
    }

    // -- M10: an executor's final URL --

    private fun executorClient(seen: Seen, answer: (ExecutorRequest, Int) -> ExecutorResponse): Pair<BasecampClient, MutableList<ExecutorRequest>> {
        val requests = mutableListOf<ExecutorRequest>()
        val client = testBasecampClient {
            baseUrl = base
            hooks = seen
            executor = RequestExecutor { r -> requests += r; answer(r, requests.size) }
        }
        return client to requests
    }

    @Test
    fun aFinalUrlThatIsNotAbsoluteIsUsageAndTheHookSeesIt() = runTest {
        for (bad in listOf("https://bad:port/x", "/relative/x", "not a url")) {
            val seen = Seen()
            val (client, _) = executorClient(seen) { _, _ -> ExecutorResponse(200, json, project.encodeToByteArray(), bad) }
            val e = assertFailsWith<BasecampException.Usage>(bad) { client.forAccount("12345").projects.get(1L) }
            assertFalse(bad in e.message!!, e.message)
            assertTrue(seen.ends.single().second.error is BasecampException.Usage, bad)
        }
    }

    @Test
    fun anEmptyFinalUrlIsNoneAndALinkResolvesAgainstTheRequest() = runTest {
        val (client, requests) = executorClient(Seen()) { _, n ->
            val headers = Headers.build { appendAll(json); if (n == 1) append("Link", "<?page=2>; rel=\"next\"") }
            ExecutorResponse(200, headers, "[$project]".encodeToByteArray(), "")
        }
        assertEquals(2, client.forAccount("12345").projects.list().size)
        assertEquals("$base/12345/projects.json?page=2", requests[1].url)
    }

    // -- M11: redirects the stack does not follow --

    private fun redirectingClient(seen: Seen, redirects: Int) = testBasecampClient {
        accessToken("t")
        baseUrl = base
        hooks = seen
        enableRetry = false
        var n = 0
        engine = MockEngine {
            n++
            if (n <= redirects) {
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$base/12345/projects.json?hop=$n"))
            } else {
                respond("[$project]", HttpStatusCode.OK, json)
            }
        }
    }

    @Test
    fun tenRedirectsAreFollowedAndAnEleventhIsRefusedWithItsStatus() = runTest {
        assertEquals(1, redirectingClient(Seen(), 10).forAccount("12345").projects.list().size)

        val seen = Seen()
        val e = assertFailsWith<BasecampException.Api> { redirectingClient(seen, 11).forAccount("12345").projects.list() }
        assertEquals(302, e.httpStatus)
        assertTrue("more than 10 redirects" in e.message!!, e.message)
        assertEquals(302, seen.ends.single().second.statusCode)
    }

    @Test
    fun anUnfollowedRedirectCarriesItsRequestIdAndRetryAfter() = runTest {
        val client = testBasecampClient {
            accessToken("t")
            baseUrl = base
            enableRetry = false
            engine = MockEngine {
                respond("", HttpStatusCode.Found, headersOf("X-Request-Id" to listOf("req-1"), HttpHeaders.RetryAfter to listOf("7")))
            }
        }
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(302, e.httpStatus)
        assertEquals("req-1", e.requestId)
        assertEquals(7, e.retryAfterSeconds)
    }

    @Test
    fun aLocationsOriginIsHttpOnlyAndKeepsAnIpv6HostsBrackets() {
        assertNull(BasecampHttpClient.locationOrigin(Url(base), "data:text/plain,SECRET"))
        assertNull(BasecampHttpClient.locationOrigin(Url(base), "about:SECRET"))
        assertEquals("http://[::1]:8080", BasecampHttpClient.locationOrigin(Url(base), "http://[::1]:8080/x?sig=s"))
        assertEquals("https://storage.example", BasecampHttpClient.locationOrigin(Url(base), "https://storage.example/f?sig=s"))
    }
}
