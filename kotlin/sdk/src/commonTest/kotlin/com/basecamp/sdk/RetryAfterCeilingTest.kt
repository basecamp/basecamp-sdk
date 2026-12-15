package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Duration

/**
 * A Retry-After past [RETRY_AFTER_CEILING_SECONDS] is not waited out (SPEC §6,
 * parity with fizzy-sdk): one request, no onRetry, and the response's own
 * error carrying the server's value. At or under the ceiling it is waited.
 * Waits run on the test scheduler, so elapsed time is virtual.
 */
class RetryAfterCeilingTest {

    private val base = "http://localhost:3000"

    /** onRetry delays, in the order they fired. */
    private class Retries : BasecampHooks {
        val delays = mutableListOf<Long>()
        override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) { delays += delayMs }
    }

    private class Run(val sent: Int, val elapsedMs: Long, val retries: List<Long>, val error: Throwable?)

    /** ListProjects against a [status] carrying [retryAfter] first, then an empty 200. */
    private suspend fun TestScope.listProjects(status: HttpStatusCode, retryAfter: String): Run {
        var sent = 0
        val retries = Retries()
        val client = testBasecampClient {
            accessToken("t")
            baseUrl = base
            hooks = retries
            engine = MockEngine { _ ->
                sent++
                if (sent == 1) {
                    respond("{}", status, headersOf(HttpHeaders.RetryAfter, retryAfter))
                } else {
                    respond("[]", HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
                }
            }
        }
        val start = testScheduler.currentTime
        val error = try {
            client.forAccount("12345").projects.list()
            null
        } catch (e: BasecampException) {
            e
        } finally {
            client.close()
        }
        return Run(sent, testScheduler.currentTime - start, retries.delays, error)
    }

    @Test
    fun aRetryAfterPastTheCeilingOnA429IsNotWaitedOut() = runTest {
        val run = listProjects(HttpStatusCode.TooManyRequests, "86400")
        assertEquals(1, run.sent)
        assertEquals(0L, run.elapsedMs)
        assertEquals(emptyList(), run.retries)
        val e = assertIs<BasecampException.RateLimit>(run.error)
        assertEquals(BasecampException.CODE_RATE_LIMIT, e.code)
        assertEquals(86400, e.retryAfterSeconds)
    }

    @Test
    fun aRetryAfterPastTheCeilingOnA503IsNotWaitedOut() = runTest {
        val run = listProjects(HttpStatusCode.ServiceUnavailable, "86400")
        assertEquals(1, run.sent)
        assertEquals(0L, run.elapsedMs)
        assertEquals(emptyList(), run.retries)
        val e = assertIs<BasecampException.Api>(run.error)
        assertEquals(BasecampException.CODE_API, e.code)
        assertEquals(503, e.httpStatus)
        assertEquals(86400, e.retryAfterSeconds)
    }

    @Test
    fun aSaturatedRetryAfterIsNotWaitedOut() = runTest {
        for (header in listOf("99999999999", "1234567890123456789012345", "Fri, 31 Dec 9999 23:59:59 GMT")) {
            val run = listProjects(HttpStatusCode.TooManyRequests, header)
            assertEquals(1, run.sent, "Retry-After $header was resent")
            assertEquals(0L, run.elapsedMs, "Retry-After $header was waited on")
            assertEquals(Int.MAX_VALUE, assertIs<BasecampException.RateLimit>(run.error).retryAfterSeconds, "Retry-After $header")
        }
    }

    @Test
    fun aRetryAfterAtTheCeilingIsWaitedOut() = runTest {
        for (seconds in listOf(1, 2, RETRY_AFTER_CEILING_SECONDS)) {
            val run = listProjects(HttpStatusCode.TooManyRequests, "$seconds")
            assertEquals(null, run.error)
            assertEquals(2, run.sent)
            assertEquals(listOf(seconds * 1000L), run.retries)
            assertEquals(seconds * 1000L, run.elapsedMs)
        }
    }

    @Test
    fun aRetryAfterOneSecondPastTheCeilingIsNotWaitedOut() = runTest {
        val run = listProjects(HttpStatusCode.TooManyRequests, "${RETRY_AFTER_CEILING_SECONDS + 1}")
        assertEquals(1, run.sent)
        assertEquals(0L, run.elapsedMs)
        assertEquals(emptyList(), run.retries)
        assertEquals(RETRY_AFTER_CEILING_SECONDS + 1, assertIs<BasecampException.RateLimit>(run.error).retryAfterSeconds)
    }

    @Test
    fun downloadHop1DoesNotWaitOutARetryAfterPastTheCeiling() = runTest {
        var sent = 0
        val retries = Retries()
        val client = testBasecampClient {
            accessToken("t")
            baseUrl = base
            hooks = retries
            engine = MockEngine { _ ->
                sent++
                if (sent == 1) {
                    respond(ByteReadChannel("{}"), HttpStatusCode.TooManyRequests, headersOf(HttpHeaders.RetryAfter, "86400"))
                } else {
                    respond(ByteReadChannel("content"), HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "text/plain"))
                }
            }
        }
        val start = testScheduler.currentTime
        val e = try {
            assertFailsWith<BasecampException.RateLimit> {
                client.forAccount("12345").downloadURL("$base/12345/attachments/abc/download/file.txt")
            }
        } finally {
            client.close()
        }
        assertEquals(1, sent)
        assertEquals(0L, testScheduler.currentTime - start)
        assertEquals(emptyList(), retries.delays)
        assertEquals(86400, e.retryAfterSeconds)
    }

    @Test
    fun theDefaultExecutorDoesNotWaitOutARetryAfterPastTheCeiling() = runTest {
        var sent = 0
        val retries = Retries()
        val stack = DefaultExecutor {
            accessToken("t")
            baseUrl = base
            timeout = Duration.INFINITE
            hooks = retries
            engine = MockEngine { _ ->
                sent++
                if (sent == 1) {
                    respond("", HttpStatusCode.TooManyRequests, headersOf(HttpHeaders.RetryAfter, "86400"))
                } else {
                    respond("[]", HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
                }
            }
        }
        val start = testScheduler.currentTime
        val response = stack.use {
            it.execute(ExecutorRequest(
                OperationInfo(service = "Projects", operation = "ListProjects", resourceType = "project", isMutation = false),
                HttpMethod.Get, "$base/12345/projects.json", Headers.Empty, null, true, RequestOptions.Default,
                RetryPolicy(3, setOf(429), 1, RetryPolicy.Backoff.Constant),
            ))
        }
        assertEquals(429, response.status)
        assertEquals("86400", response.headers[HttpHeaders.RetryAfter])
        assertEquals(1, sent)
        assertEquals(0L, testScheduler.currentTime - start)
        assertTrue(retries.delays.isEmpty())
    }
}
