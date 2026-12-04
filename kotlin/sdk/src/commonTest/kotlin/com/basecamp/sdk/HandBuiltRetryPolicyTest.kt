package com.basecamp.sdk

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.time.Duration

/**
 * SPEC §13 item 2: a request an app builds by hand with no retryPolicy gets
 * the operation's declared policy from the default executor, never silently
 * none; one that sets maxAttempts 1 is sent once.
 */
class HandBuiltRetryPolicyTest {

    private val base = "https://3.basecampapi.com"

    /** A default executor whose server answers [answers] in turn (the last one repeats). */
    private fun stack(answers: List<Int>, sent: MutableList<String>) = DefaultExecutor {
        accessToken("t")
        baseUrl = base
        timeout = Duration.INFINITE
        engine = MockEngine { req ->
            sent += req.url.encodedPath
            val status = answers[minOf(sent.size - 1, answers.size - 1)]
            respond("[]", HttpStatusCode.fromValue(status), headersOf(HttpHeaders.ContentType, "application/json"))
        }
    }

    private fun handBuilt(operation: String, path: String) = ExecutorRequest(
        OperationInfo(service = "Projects", operation = operation, resourceType = "project", isMutation = false),
        HttpMethod.Get,
        "$base$path",
        Headers.build { append(HttpHeaders.Accept, "application/json") },
        null,
        true,
        RequestOptions.Default,
    )

    private fun capped(request: ExecutorRequest, maxAttempts: Int) = ExecutorRequest(
        request.operation, request.method, request.url, request.headers, request.body, request.idempotent,
        request.requestOptions,
        RetryPolicy(maxAttempts, request.retryPolicy.retryOn, request.retryPolicy.baseDelayMs, request.retryPolicy.backoff),
    )

    @Test
    fun aHandBuiltGetWithNoPolicyIsRetriedPerItsOperation() = runTest {
        val sent = mutableListOf<String>()
        val response = stack(listOf(503, 200), sent).use { it.execute(handBuilt("ListProjects", "/12345/projects.json")) }
        assertEquals(200, response.status)
        assertEquals(2, sent.size, "ListProjects declares 503 retryable: the 503 is retried")
    }

    @Test
    fun aHandBuiltDownloadHopOneWithNoPolicyRetriesTheDownloadSet() = runTest {
        val sent = mutableListOf<String>()
        val response = stack(listOf(502, 200), sent).use {
            it.execute(handBuilt("DownloadURL", "/12345/attachments/abc/download/report.pdf"))
        }
        assertEquals(200, response.status)
        assertEquals(2, sent.size, "SPEC §14's set retries a 502 on hop 1")
    }

    @Test
    fun aHandBuiltGetOutsideAnOperationRetriesTheClientDefault() = runTest {
        val sent = mutableListOf<String>()
        val response = stack(listOf(503, 200), sent).use { it.execute(handBuilt("", "/12345/whatever.json")) }
        assertEquals(200, response.status)
        assertEquals(2, sent.size, "the client default retries a 503 on a GET")
    }

    @Test
    fun aHandBuiltRequestCappedAtOneAttemptIsSentOnce() = runTest {
        val sent = mutableListOf<String>()
        val response = stack(listOf(503, 200), sent).use {
            it.execute(capped(handBuilt("ListProjects", "/12345/projects.json"), maxAttempts = 1))
        }
        assertEquals(503, response.status)
        assertEquals(1, sent.size)
    }

    @Test
    fun anAppReadsANonNullPolicyAndCanTellAHandBuiltRequestHasNone() {
        val unset = handBuilt("ListProjects", "/12345/projects.json")
        assertSame(RetryPolicy.OPERATION_DEFAULT, unset.retryPolicy)
        assertNotSame(RetryPolicy.OPERATION_DEFAULT, capped(unset, 3).retryPolicy, "an explicit policy is not the sentinel")
    }
}
