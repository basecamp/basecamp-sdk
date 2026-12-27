package com.basecamp.sdk

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandleScope
import io.ktor.client.engine.mock.respond
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteChannel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC §14 "Temporary Download URL Handoff": [resolveDownloadURL] stops at hop 1's redirect. */
class ResolveDownloadTest {
    private val api = "https://3.basecampapi.com"
    private val source = "https://storage.3.basecamp.com/12345/blobs/k/download/my%20video.mp4?attachment=true"
    private val signed = "https://storage.example.com/bucket/file?signature=S1GNED"

    private val requests = mutableListOf<HttpRequestData>()

    private fun client(
        base: String = api,
        configure: BasecampClientBuilder.() -> Unit = {},
        handler: suspend MockRequestHandleScope.(HttpRequestData) -> HttpResponseData,
    ) = testBasecampClient {
        accessToken("test-token")
        baseUrl = base
        enableRetry = false
        engine = MockEngine { requests += it; handler(it) }
        configure()
    }

    private fun MockRequestHandleScope.redirect(location: String?, status: Int = 302) = respond(
        "", HttpStatusCode.fromValue(status),
        if (location == null) headersOf() else headersOf(HttpHeaders.Location, location),
    )

    private fun rendering(t: Throwable): String =
        generateSequence(t) { it.cause }.joinToString(" | ") { "$it ${(it as? BasecampException)?.hint}" }

    @Test
    fun answersTheAuthorizedAddressAndNeverContactsStorage() = runTest {
        client { redirect(signed) }.use { c ->
            val location = c.forAccount("12345").resolveDownloadURL(source)

            assertEquals(signed, location.url)
            assertEquals("my video.mp4", location.filename)
            val request = requests.single()
            assertEquals("$api/12345/blobs/k/download/my%20video.mp4?attachment=true", request.url.toString())
            assertEquals("Bearer test-token", request.headers[HttpHeaders.Authorization])
        }
    }

    @Test
    fun anAddressRendersRedacted() {
        val location = DownloadLocation(signed, "video.mp4")
        assertEquals("DownloadLocation(url=[REDACTED], filename=video.mp4)", "$location")
        assertEquals(signed, location.url)
    }

    @Test
    fun acceptsOnlyAnAddressSafeToHandOut() = runTest {
        class Case(val name: String, val base: String, val location: String?, val status: Int = 302, val resolved: String? = null)
        val local = "http://localhost:3000"
        for (case in listOf(
            Case("301", api, signed, 301, signed),
            Case("302", api, signed, 302, signed),
            Case("303", api, signed, 303, signed),
            Case("307", api, signed, 307, signed),
            Case("308", api, signed, 308, signed),
            Case("relative", api, "/signed/file?s=S1GNED", resolved = "$api/signed/file?s=S1GNED"),
            Case("local HTTP", local, "http://127.0.0.1/f?s=S1GNED", resolved = "http://127.0.0.1/f?s=S1GNED"),
            Case("development host", local, "http://storage.test/f?s=S1GNED", resolved = "http://storage.test/f?s=S1GNED"),
            Case("missing", api, null),
            Case("empty", api, ""),
            Case("malformed", api, "https://storage.example.com:port/S1GNED"),
            Case("no host", api, "https:///S1GNED"),
            Case("no host, query", api, "https://?s=S1GNED"),
            Case("no host, port", api, "https://:443/S1GNED"),
            Case("userinfo", api, "https://user:S1GNED@storage.example.com/file"),
            Case("non HTTP", api, "file:///tmp/S1GNED"),
            Case("downgrade", api, "http://storage.example.com/S1GNED"),
            Case("local downgrade", api, "http://localhost/S1GNED"),
            Case("remote HTTP", local, "http://storage.example.com/S1GNED"),
        )) {
            requests.clear()
            client(case.base, { developmentHttpHosts = setOf("storage.test") }) { redirect(case.location, case.status) }.use { c ->
                val account = c.forAccount("12345")
                if (case.resolved != null) {
                    assertEquals(case.resolved, account.resolveDownloadURL(source).url, case.name)
                } else {
                    val e = assertFailsWith<BasecampException.Api>(case.name) { account.resolveDownloadURL(source) }
                    assertEquals(case.status, e.httpStatus, case.name)
                    assertFalse("S1GNED" in rendering(e), "${case.name}: ${rendering(e)}")
                }
                assertEquals(1, requests.size, case.name)
            }
        }
    }

    /** No body here ever ends, so reading it would hang rather than answer. */
    @Test
    fun aRedirectOrAFileServedDirectlyIsLeftUnread() = runTest {
        var status = HttpStatusCode.OK
        val file: suspend MockRequestHandleScope.(HttpRequestData) -> HttpResponseData =
            { respond(ByteChannel(), status, headersOf(HttpHeaders.Location, signed)) }
        val direct = client(handler = file)
        val stack = DefaultExecutor {
            accessToken("test-token")
            userAgent = "test"
            baseUrl = api
            engine = MockEngine { file(it) }
        }
        val wrapped = testBasecampClient {
            baseUrl = api
            executor = RequestExecutor { stack.execute(it) }
        }
        for (c in listOf(direct, wrapped)) {
            // On a real clock: runTest's would run out at once.
            suspend fun resolve() = withContext(Dispatchers.Default) {
                withTimeout(5_000) { c.forAccount("12345").resolveDownloadURL(source) }
            }
            status = HttpStatusCode.OK
            val e = assertFailsWith<BasecampException.Usage> { resolve() }
            assertTrue("downloadURL" in e.hint!!, "${e.hint}")
            status = HttpStatusCode.Found
            assertEquals(signed, resolve().url)
            c.close()
        }
        stack.close()
    }

    @Test
    fun refusesAnUnusableUrlBeforeSending() = runTest {
        client { redirect(signed) }.use { c ->
            for (input in listOf("", "/relative", "://bad", "file:///tmp/f", "https:///f", "https://?f", "https://:443/f", "https:/f")) {
                assertFailsWith<BasecampException.Usage>(input) { c.forAccount("12345").resolveDownloadURL(input) }
            }
        }
        assertEquals(0, requests.size)
    }

    @Test
    fun retriesAsADownloadsFirstHopDoesAndShowsHooksNoQuery() = runTest {
        for (status in listOf(401, 403, 404, 429, 500, 502, 503, 504)) {
            requests.clear()
            val operations = mutableListOf<OperationInfo>()
            val urls = mutableListOf<String>()
            var ends = 0
            var retries = 0
            val spy = object : BasecampHooks {
                override fun onOperationStart(info: OperationInfo) { operations += info }
                override fun onOperationEnd(info: OperationInfo, result: OperationResult) { ends++ }
                override fun onRequestStart(info: RequestInfo) { urls += info.url }
                override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) {
                    retries++
                    urls += info.url
                }
            }
            client(configure = { hooks = spy; enableRetry = true; maxRetries = 2 }) {
                if (requests.size == 1) respond("""{"error":"refused"}""", HttpStatusCode.fromValue(status)) else redirect(signed)
            }.use { c ->
                val outcome = runCatching { c.forAccount("12345").resolveDownloadURL("$api/12345/blobs/k/download/f.mp4?s=S1GNED") }
                val retried = status in setOf(429, 502, 503, 504)
                assertEquals(if (retried) signed else null, outcome.getOrNull()?.url, "$status")
                if (!retried) assertEquals(status, (outcome.exceptionOrNull() as BasecampException).httpStatus)
                assertEquals(if (retried) 2 else 1, requests.size, "$status")
                assertEquals(if (retried) 1 else 0, retries, "$status")
            }
            assertEquals(listOf("ResolveDownloadURL" to false), operations.map { it.operation to it.isMutation })
            assertEquals(1, ends, "$status")
            assertTrue(urls.none { "S1GNED" in it }, "$status: $urls")
        }
    }

    // -- Under an app executor --

    private fun executorClient(answer: suspend (ExecutorRequest) -> ExecutorResponse) = testBasecampClient {
        baseUrl = api
        executor = RequestExecutor { answer(it) }
    }

    @Test
    fun anExecutorSendsTheHopOnceAndItsRedirectIsTheAnswer() = runTest {
        val seen = mutableListOf<ExecutorRequest>()
        executorClient { seen += it; ExecutorResponse(302, headersOf(HttpHeaders.Location, signed), ByteArray(0)) }.use { c ->
            assertEquals(signed, c.forAccount("12345").resolveDownloadURL(source).url)
            assertFalse(c.downloadClientBuilt, "storage is never contacted, so no client is built for it")
        }
        assertEquals("ResolveDownloadURL", seen.single().operation.operation)
        assertEquals(DOWNLOAD_RETRY_ON, seen.single().retryPolicy.retryOn)
        assertNull(seen.single().headers[HttpHeaders.Authorization])
    }

    @Test
    fun anExecutorThatFollowedTheRedirectIsAUsageErrorWithoutTheAddress() = runTest {
        executorClient { ExecutorResponse(200, headersOf(), "file".encodeToByteArray(), url = signed) }.use { c ->
            val e = assertFailsWith<BasecampException.Usage> { c.forAccount("12345").resolveDownloadURL(source) }
            assertTrue("RequestExecutor" in e.hint!!, "${e.hint}")
            assertFalse("S1GNED" in rendering(e))
        }
    }

    @Test
    fun anExecutorsFailureNeverCarriesTheAddress() = runTest {
        executorClient { throw IllegalStateException("failed at $signed", Exception(signed)) }.use { c ->
            val e = assertFailsWith<BasecampException.Network> { c.forAccount("12345").resolveDownloadURL(source) }
            assertFalse("S1GNED" in rendering(e))
        }
    }

    /** A wrapped default executor knows the hop by its operation: it returns the redirect and retries by §14's set. */
    @Test
    fun aWrappedDefaultExecutorHandsBackTheRedirect() = runTest {
        var sends = 0
        val stack = DefaultExecutor {
            accessToken("test-token")
            userAgent = "test"
            baseUrl = api
            engine = MockEngine { request ->
                assertEquals("3.basecampapi.com", request.url.host, "storage is never contacted")
                if (++sends == 1) respond("", HttpStatusCode.BadGateway) else redirect(signed)
            }
        }
        // Rebuilt from public fields, with no policy of its own.
        executorClient {
            stack.execute(ExecutorRequest(it.operation, it.method, it.url, it.headers, null, true, RequestOptions.Default))
        }.use { c -> assertEquals(signed, c.forAccount("12345").resolveDownloadURL(source).url) }
        assertEquals(2, sends, "502 is in the download set: retried once")
        stack.close()
    }
}

private suspend fun BasecampClient.use(block: suspend (BasecampClient) -> Unit) =
    try { block(this) } finally { close() }
