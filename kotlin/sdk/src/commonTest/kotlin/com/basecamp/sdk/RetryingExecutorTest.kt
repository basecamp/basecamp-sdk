package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateProjectBody
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runTest
import kotlinx.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** SPEC.md §13 "Retrying an App Executor". */
class RetryingExecutorTest {

    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1","people":{"team":{"count":0,"sample":[]}}}"""

    private val json = headersOf(HttpHeaders.ContentType, "application/json")

    /** Records every request, and the virtual time it arrived at, and answers from [answer]. */
    private class Recording(val answer: suspend (ExecutorRequest, Int) -> ExecutorResponse) : RequestExecutor {
        val requests = mutableListOf<ExecutorRequest>()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            requests.add(request)
            return answer(request, requests.size)
        }
    }

    private class AppOffline : Exception("offline")

    private fun client(executor: RequestExecutor, block: BasecampClientBuilder.() -> Unit = {}): BasecampClient =
        testBasecampClient {
            this.executor = executor
            block()
        }

    private fun ok() = ExecutorResponse(200, json, project.encodeToByteArray())

    private fun status(code: Int, headers: Headers = Headers.Empty) = ExecutorResponse(code, headers)

    /** Answers with [statuses] in turn, then 200. */
    private fun scripted(vararg statuses: Int, headers: Headers = Headers.Empty) =
        Recording { _, n -> if (n <= statuses.size) status(statuses[n - 1], headers) else ok() }

    private fun handBuilt(idempotent: Boolean, policy: RetryPolicy = RetryPolicy.OPERATION_DEFAULT) = ExecutorRequest(
        OperationInfo("Projects", if (idempotent) "GetProject" else "CreateProject", "project", !idempotent),
        if (idempotent) HttpMethod.Get else HttpMethod.Post,
        "https://3.basecampapi.com/1/projects/1.json",
        Headers.Empty, null, idempotent, RequestOptions.Default, policy,
    )

    // -- Statuses --

    @Test
    fun aStatusInRetryOnIsResentUntilItSucceeds() = runTest {
        val inner = scripted(503, 429)
        val got = client(inner.retrying()).forAccount("1").projects.get(1L)

        assertEquals(1L, got.id)
        assertEquals(3, inner.requests.size)
        assertTrue(inner.requests.all { it.retryPolicy.maxAttempts == 1 }, "each attempt is one send beneath")
        assertTrue(
            inner.requests.all { 503 in it.retryPolicy.retryOn && it.retryPolicy.baseDelayMs == 1000L },
            "only the attempt count changes beneath",
        )
    }

    @Test
    fun theBackoffDoublesFromTheBase() = runTest {
        val times = mutableListOf<Long>()
        val inner = Recording { _, n -> times.add(currentTime); if (n <= 2) status(503) else ok() }
        client(inner.retrying()).forAccount("1").projects.get(1L)

        val first = times[1] - times[0]
        val second = times[2] - times[1]
        assertTrue(first in 1000L..1100L, "$first")
        assertTrue(second in 2000L..2100L, "$second")
    }

    @Test
    fun retryAfterReplacesTheBackoff() = runTest {
        val times = mutableListOf<Long>()
        val inner = Recording { _, n ->
            times.add(currentTime)
            if (n == 1) status(503, headersOf("Retry-After", "7")) else ok()
        }
        client(inner.retrying()).forAccount("1").projects.get(1L)

        assertEquals(7000L, times[1] - times[0])
    }

    // -- maxDelay --

    @Test
    fun aRetryAfterOverMaxDelayReturnsTheResponseAtOnce() = runTest {
        val inner = scripted(429, headers = headersOf("Retry-After", "11"))
        val e = assertFailsWith<BasecampException.RateLimit> {
            client(inner.retrying(maxDelay = 10.seconds)).forAccount("1").projects.get(1L)
        }

        assertEquals(11, e.retryAfterSeconds, "the caller can still read the wait")
        assertEquals(1, inner.requests.size)
        assertEquals(0L, currentTime)
    }

    @Test
    fun aRetryAfterOfMaxDelayIsWaitedInFull() = runTest {
        val inner = scripted(429, headers = headersOf("Retry-After", "10"))
        client(inner.retrying(maxDelay = 10.seconds)).forAccount("1").projects.get(1L)

        assertEquals(2, inner.requests.size)
        assertEquals(10_000L, currentTime)
    }

    @Test
    fun withoutMaxDelayAnyRetryAfterIsWaited() = runTest {
        val inner = scripted(429, headers = headersOf("Retry-After", "86401"))
        client(inner.retrying()).forAccount("1").projects.get(1L)

        assertEquals(86_401_000L, currentTime)
    }

    /** GetProject backs off about 1 s, then about 2 s. */
    @Test
    fun maxDelayBoundsTheBackoffToo() = runTest {
        val refused = Recording { _, _ -> status(503) }
        val e = assertFailsWith<BasecampException> {
            client(refused.retrying(maxDelay = 1500.milliseconds)).forAccount("1").projects.get(1L)
        }
        assertEquals(503, e.httpStatus)
        assertEquals(2, refused.requests.size)

        val before = currentTime
        val reset = IOException("reset")
        val offline = Recording { _, _ -> throw reset }
        val caught = assertFailsWith<IOException> {
            offline.retrying(maxDelay = 500.milliseconds).execute(handBuilt(idempotent = true))
        }
        assertSame(reset, caught)
        assertEquals(1, offline.requests.size)
        assertEquals(before, currentTime)
    }

    @Test
    fun cancellingAWaitWithinMaxDelayEndsTheCall() = runTest {
        val inner = scripted(503, headers = headersOf("Retry-After", "30"))
        val job = launch { client(inner.retrying(maxDelay = 30.seconds)).forAccount("1").projects.get(1L) }
        testScheduler.advanceTimeBy(1000)
        job.cancel()
        job.join()

        assertTrue(job.isCancelled)
        assertEquals(1, inner.requests.size)
    }

    @Test
    fun theLastAttemptsAnswerIsReturned() = runTest {
        val inner = Recording { _, _ -> status(503) }
        val e = assertFailsWith<BasecampException> { client(inner.retrying()).forAccount("1").projects.get(1L) }

        assertEquals(503, e.httpStatus)
        assertEquals(3, inner.requests.size, "GetProject allows three attempts")
    }

    @Test
    fun aStatusOutsideRetryOnIsReturnedAtOnce() = runTest {
        for (code in listOf(500, 502, 504, 404, 422)) {
            val inner = scripted(code)
            val e = assertFailsWith<BasecampException> { client(inner.retrying()).forAccount("1").projects.get(1L) }
            assertEquals(code, e.httpStatus)
            assertEquals(1, inner.requests.size, "$code")
        }
    }

    @Test
    fun aNonIdempotentRequestIsSentOnce() = runTest {
        val inner = scripted(503)
        assertFailsWith<BasecampException> {
            client(inner.retrying()).forAccount("1").projects.create(CreateProjectBody(name = "P"))
        }
        assertEquals(1, inner.requests.size)
    }

    @Test
    fun aHandBuiltRequestThatIsNotIdempotentIsSentOnceWhateverItsPolicy() = runTest {
        for (policy in listOf(RetryPolicy.OPERATION_DEFAULT, RetryPolicy(5, setOf(503), 1, RetryPolicy.Backoff.Constant))) {
            val inner = scripted(503)
            assertEquals(503, inner.retrying().execute(handBuilt(idempotent = false, policy)).status)
            assertEquals(1, inner.requests.size, "$policy")
        }
    }

    @Test
    fun aHandBuiltRequestWithNoPolicyGetsItsOperationsDeclaredOne() = runTest {
        val inner = Recording { _, _ -> status(503) }
        assertEquals(503, inner.retrying().execute(handBuilt(idempotent = true)).status)
        assertEquals(3, inner.requests.size, "GetProject declares three attempts")
    }

    @Test
    fun theClientsRetrySwitchReachesThePolicy() = runTest {
        val inner = scripted(503)
        assertFailsWith<BasecampException> {
            client(inner.retrying()) { enableRetry = false }.forAccount("1").projects.get(1L)
        }
        assertEquals(1, inner.requests.size)
    }

    @Test
    fun aCacheOnlyReadIsNeverResent() = runTest {
        val inner = Recording { _, _ -> throw IOException("offline") }
        assertFailsWith<IOException> {
            client(inner.retrying()).forAccount("1").projects.get(
                1L, RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly),
            )
        }
        assertEquals(1, inner.requests.size)
    }

    // -- Thrown exceptions --

    @Test
    fun aConnectionFailureIsResent() = runTest {
        val times = mutableListOf<Long>()
        val inner = Recording { _, n -> times.add(currentTime); if (n == 1) throw IOException("reset") else ok() }
        client(inner.retrying()).forAccount("1").projects.get(1L)

        assertEquals(2, inner.requests.size)
        assertTrue(times[1] - times[0] in 1000L..1100L)
    }

    @Test
    fun theSdksNetworkErrorIsResent() = runTest {
        val inner = Recording { _, n -> if (n == 1) throw BasecampException.Network(cause = IOException("reset")) else ok() }
        client(inner.retrying()).forAccount("1").projects.get(1L)
        assertEquals(2, inner.requests.size)
    }

    @Test
    fun otherExceptionsAreThrownAtOnce() = runTest {
        val thrown = listOf(
            AppOffline(), ExecutorException.Timeout(), ExecutorException.CacheMiss(),
            HttpRequestTimeoutException("https://3.basecampapi.com/1/projects/1.json", 1000),
            BasecampException.Network(cause = HttpRequestTimeoutException("https://3.basecampapi.com", 1000)),
            CancellationException("cancelled"),
            BasecampException.Network(cause = CancellationException("cancelled")),
        )
        for (e in thrown) {
            val inner = Recording { _, _ -> throw e }
            val caught = assertFailsWith<Throwable> { inner.retrying().execute(handBuilt(idempotent = true)) }
            assertSame(e, caught)
            assertEquals(1, inner.requests.size, "$e")
        }
    }

    @Test
    fun anAppPredicateDecidesWhichOfItsExceptionsAreResent() = runTest {
        val inner = Recording { _, n -> if (n == 1) throw AppOffline() else ok() }
        val executor = inner.retrying { it is AppOffline || ExecutorRetry.isNetworkFailure(it) }
        client(executor).forAccount("1").projects.get(1L)
        assertEquals(2, inner.requests.size)
    }

    @Test
    fun cancellingTheWaitEndsTheCall() = runTest {
        val inner = scripted(503, headers = headersOf("Retry-After", "30"))
        val job = launch { client(inner.retrying()).forAccount("1").projects.get(1L) }
        testScheduler.advanceTimeBy(1000)
        job.cancel()
        job.join()

        assertTrue(job.isCancelled)
        assertEquals(1, inner.requests.size)
    }

    // -- Over the default executor, and the seam --

    @Test
    fun overTheDefaultExecutorEachAttemptIsOneSend() = runTest {
        var sends = 0
        val sdkStack = DefaultExecutor {
            accessToken("t")
            engine = MockEngine {
                sends += 1
                if (sends <= 2) {
                    respond("", HttpStatusCode.ServiceUnavailable)
                } else {
                    respond(project, HttpStatusCode.OK, json)
                }
            }
        }
        client(sdkStack.retrying()).forAccount("1").projects.get(1L)
        sdkStack.close()

        assertEquals(3, sends, "three attempts, not three of three")
    }

    @Test
    fun itForwardsPageWalkStagingOnlyWhenTheExecutorStages() = runTest {
        val calls = mutableListOf<String>()
        val staging = object : RequestExecutor, PageWalkStaging {
            override suspend fun execute(request: ExecutorRequest) = status(429, headersOf("Retry-After", "60"))
            override suspend fun beginWalk(id: String) { calls.add("begin:$id") }
            override suspend fun finishWalk(id: String, commit: Boolean) { calls.add("finish:$id:$commit") }
        }
        val wrapped = staging.retrying() as PageWalkStaging
        wrapped.beginWalk("w")
        wrapped.finishWalk("w", true)
        assertEquals(listOf("begin:w", "finish:w:true"), calls)

        val limited = staging.retrying(maxDelay = 10.seconds) { true }
        assertTrue(limited is PageWalkStaging)
        assertEquals(429, limited.execute(handBuilt(idempotent = true)).status)
        assertEquals(0L, currentTime)

        assertNull(Recording { _, _ -> ok() }.retrying() as? PageWalkStaging)
    }

    @Test
    fun itForwardsUploadProgress() {
        val declares = object : RequestExecutor {
            override val supportsUploadProgress = true
            override suspend fun execute(request: ExecutorRequest) = ExecutorResponse(200)
        }
        assertTrue(declares.retrying().supportsUploadProgress)
    }

    @Test
    fun aCacheMissOnlyConfigureMadeCacheOnlyIsNeverResent() = runTest {
        // The request retrying() judges carries no only-if-cached: configure adds
        // it beneath, so only the request as sent says the 504 is "nothing stored".
        var sent = 0
        val stack = DefaultExecutor {
            accessToken("test-token")
            timeout = kotlin.time.Duration.INFINITE
            engine = MockEngine { request ->
                sent++
                assertEquals("only-if-cached", request.headers[HttpHeaders.CacheControl])
                respond("", HttpStatusCode.GatewayTimeout)
            }
        }
        val request = ExecutorRequest(
            OperationInfo("Projects", "GetProject", "project", false),
            HttpMethod.Get, "https://3.basecampapi.com/1/projects/1.json", Headers.Empty, null, true,
            RequestOptions.Default.withConfigure { headers[HttpHeaders.CacheControl] = "only-if-cached" },
            RetryPolicy(3, setOf(504), 1, RetryPolicy.Backoff.Constant),
        )
        assertFailsWith<ExecutorException.CacheMiss> { stack.retrying().execute(request) }
        assertEquals(1, sent, "a cache miss is not resent")
        stack.close()
    }
}
