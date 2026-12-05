package com.basecamp.sdk.testing

import com.basecamp.sdk.CachePolicy
import com.basecamp.sdk.DefaultExecutor
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestExecutor
import com.basecamp.sdk.RetryPolicy
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlin.time.Duration
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ExecutorConformanceTest {

    private val defaults = mutableListOf<DefaultExecutor>()

    private fun default(baseUrl: String): DefaultExecutor = DefaultExecutor {
        accessToken("conformance-token")
        this.baseUrl = baseUrl
        timeout = Duration.INFINITE
    }.also { defaults.add(it) }

    private fun run(executorFor: (String) -> RequestExecutor): ExecutorConformance.Report =
        try {
            ExecutorConformance.check(executorFor)
        } finally {
            defaults.forEach { it.close() }
            defaults.clear()
        }

    private fun failed(report: ExecutorConformance.Report): Set<String> = report.failures.map { it.name }.toSet()

    @Test
    fun theDefaultExecutorPassesEveryCase() {
        val report = run { default(it) }
        assertTrue(report.passed, report.toString())
        assertEquals(ExecutorConformance.cases, report.results.map { it.name })
    }

    @Test
    fun anExecutorThatRetriesEveryFailureIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val first = inner.execute(request)
                if (first.status >= 500) inner.execute(request) else first
            }
        }
        // The 504 answering only-if-cached is a failure status too, so it is resent.
        assertEquals(setOf("non-idempotent-once", "cache-miss"), failed(report), report.toString())
    }

    @Test
    fun anExecutorThatHonoursTheRequestsRetryPolicyAsGivenPasses() {
        // Sends each request on the default executor once, and retries it
        // itself as request.retryPolicy says, never consulting the operation.
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val policy = request.retryPolicy
                val once = ExecutorRequest(
                    request.operation, request.method, request.url, request.headers,
                    request.body, request.idempotent, request.requestOptions, RetryPolicy.NONE,
                )
                var response = inner.execute(once)
                var attempt = 1
                while (attempt < policy.maxAttempts && response.status in policy.retryOn) {
                    attempt++
                    response = inner.execute(once)
                }
                response
            }
        }
        assertTrue(report.passed, report.toString())
    }

    @Test
    fun anExecutorThatDropsHeadersIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, Headers.Empty,
                        request.body, request.idempotent, request.requestOptions,
                    ),
                )
            }
        }
        assertTrue("sends-as-given" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatSendsAClientsCacheOnlyReadTwiceIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                // Well behaved on the case's own /cached request; on the
                // client's cache-only read it reaches the server twice behind
                // one execute.
                if (request.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly && "/cached" !in request.url) {
                    runCatching { inner.execute(request) }
                }
                inner.execute(request)
            }
        }
        assertEquals(setOf("cache-miss"), failed(report), report.toString())
    }

    @Test
    fun anExecutorThatAddsAParameterToTheContentTypeIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val source = request.body?.source
                val body = if (source is RequestBody.Source.Bytes) {
                    RequestBody.bytes(source.bytes, request.body.contentType + "; charset=utf-8")
                } else {
                    request.body
                }
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, request.headers,
                        body, request.idempotent, request.requestOptions, request.retryPolicy,
                    ),
                )
            }
        }
        assertTrue("sends-as-given" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatThrowsOnAPostAnswered503IsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val response = inner.execute(request)
                if (request.method == HttpMethod.Post && response.status == 503) {
                    throw IllegalStateException("service unavailable")
                }
                response
            }
        }
        assertTrue("non-idempotent-once" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatAppendsASecondUserAgentIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val doubled = Headers.build {
                    appendAll(request.headers)
                    append("User-Agent", "my-app/1.0")
                }
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, doubled,
                        request.body, request.idempotent, request.requestOptions, request.retryPolicy,
                    ),
                )
            }
        }
        assertEquals(setOf("sends-as-given"), failed(report), report.toString())
    }

    @Test
    fun anExecutorThatReplacesTheUserAgentPasses() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val sdkToken = request.headers["User-Agent"]
                val replaced = Headers.build {
                    request.headers.forEach { name, values -> if (!name.equals("User-Agent", true)) appendAll(name, values) }
                    append("User-Agent", "MyApp/5.1 (Android 15) $sdkToken")
                }
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, replaced,
                        request.body, request.idempotent, request.requestOptions, request.retryPolicy,
                    ),
                )
            }
        }
        assertTrue(report.passed, report.toString())
    }

    @Test
    fun anExecutorThatDeclaresProgressItNeverReportsIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            object : RequestExecutor {
                override val supportsUploadProgress = true
                override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
                    val body = request.body ?: return inner.execute(request)
                    val silent = com.basecamp.sdk.RequestBody.stream(body.contentType, body.length) { body.open() }
                    return inner.execute(
                        ExecutorRequest(
                            request.operation, request.method, request.url, request.headers,
                            silent, request.idempotent, request.requestOptions, request.retryPolicy,
                        ),
                    )
                }
            }
        }
        assertEquals(setOf("streaming-body"), failed(report), report.toString())
    }

    private fun withHeader(request: ExecutorRequest, name: String, value: String) = ExecutorRequest(
        request.operation, request.method, request.url,
        Headers.build { appendAll(request.headers); set(name, value) },
        request.body, request.idempotent, request.requestOptions, request.retryPolicy,
    )

    /**
     * Revalidates with its stored ETag; [resolve304] decides whether a 304
     * becomes the stored 200, and [flag] whether that 200 says notModified.
     */
    private fun revalidating(inner: RequestExecutor, resolve304: Boolean, flag: Boolean = false): RequestExecutor {
        val store = java.util.concurrent.ConcurrentHashMap<String, ExecutorResponse>()
        return RequestExecutor { request ->
            val stored = if (request.method.value == "GET") store[request.url] else null
            val etag = stored?.headers?.get("ETag")
            val response = inner.execute(if (etag != null) withHeader(request, "If-None-Match", etag) else request)
            when {
                response.status == 304 && stored != null && resolve304 ->
                    ExecutorResponse(stored.status, stored.headers, stored.body, stored.url, notModified = flag)
                response.status == 200 && response.headers["ETag"] != null -> response.also { store[request.url] = it }
                else -> response
            }
        }
    }

    @Test
    fun aPassThroughExecutorThatSendsNoValidatorsPassesRevalidation() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request -> inner.execute(request) }
        }
        assertTrue(report.passed, report.toString())
    }

    @Test
    fun aCachingExecutorThatResolvesItsOwn304Passes() {
        val report = run { baseUrl -> revalidating(default(baseUrl), resolve304 = true) }
        assertTrue(report.passed, report.toString())
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("revalidated"), report.toString())
    }

    @Test
    fun aCachingExecutorThatFlagsItsRevalidationsPasses() {
        val report = run { baseUrl -> revalidating(default(baseUrl), resolve304 = true, flag = true) }
        assertTrue(report.passed, report.toString())
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("flagged notModified"), report.toString())
    }

    @Test
    fun theDefaultExecutorNeverFlagsTheProbe() {
        // Kotlin's default stack has no store: nothing it returns was revalidated.
        val report = run { default(it) }
        assertFalse(report.results.single { it.name == "revalidation" }.detail.contains("flagged"), report.toString())
    }

    @Test
    fun anExecutorThatFlagsAFresh200IsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val response = inner.execute(request)
                if (request.method == HttpMethod.Get && response.status == 200) {
                    ExecutorResponse(response.status, response.headers, response.body, response.url, notModified = true)
                } else {
                    response
                }
            }
        }
        assertEquals(setOf("revalidation"), failed(report), report.toString())
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("If-None-Match"), report.toString())
    }

    @Test
    fun anExecutorThatFlagsAStoredAnswerWithoutAskingTheOriginIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            val store = java.util.concurrent.ConcurrentHashMap<String, ExecutorResponse>()
            RequestExecutor { request ->
                val stored = if (request.method == HttpMethod.Get) store[request.url] else null
                stored?.let { ExecutorResponse(it.status, it.headers, it.body, it.url, notModified = true) }
                    ?: inner.execute(request).also { if (it.status == 200 && it.headers["ETag"] != null) store[request.url] = it }
            }
        }
        assertEquals(setOf("revalidation"), failed(report), report.toString())
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("saw no request"), report.toString())
    }

    @Test
    fun anExecutorThatHandsBackTheRaw304IsCaught() {
        val report = run { baseUrl -> revalidating(default(baseUrl), resolve304 = false) }
        assertEquals(setOf("revalidation"), failed(report), report.toString())
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("read 2 failed: Api"), report.toString())
    }

    @Test
    fun anExecutorThatSwallowsCancellationIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                try {
                    inner.execute(request)
                } catch (e: kotlinx.coroutines.CancellationException) {
                    ExecutorResponse(499)
                }
            }
        }
        assertEquals(setOf("cancellation"), failed(report), report.toString())
    }

    @Test
    fun anExecutorThatDropsTheResponsesHeadersAndBodyIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request -> ExecutorResponse(inner.execute(request).status) }
        }
        assertTrue("sends-as-given" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatDropsTheResponseHeadersIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request -> inner.execute(request).let { ExecutorResponse(it.status, Headers.Empty, it.body) } }
        }
        assertTrue("sends-as-given" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatDropsTheResponseBodyIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request -> inner.execute(request).let { ExecutorResponse(it.status, it.headers) } }
        }
        assertTrue("sends-as-given" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatThrowsOnAnErrorStatusIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val response = inner.execute(request)
                if (response.status >= 400) error("HTTP ${response.status}") else response
            }
        }
        assertTrue("statuses-pass-through" in failed(report), report.toString())
        assertTrue("cache-miss" in failed(report), report.toString())
    }

    @Test
    fun anExecutorThatIgnoresCancellationIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request -> withContext(NonCancellable) { inner.execute(request) } }
        }
        assertEquals(setOf("cancellation"), failed(report), report.toString())
    }

    @Test
    fun errorsPassThroughRunsAfterCancellationAndPassesWhateverTheAppsExecutorDoes() {
        // The case checks the SDK side of the seam on an executor the suite
        // supplies: an app executor that breaks other cases does not fail it.
        assertEquals(
            ExecutorConformance.cases.indexOf("cancellation") + 1,
            ExecutorConformance.cases.indexOf("errors-pass-through"),
        )
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val response = inner.execute(request)
                if (response.status >= 400) error("HTTP ${response.status}") else response
            }
        }
        val case = report.results.single { it.name == "errors-pass-through" }
        assertTrue(case.passed, report.toString())
    }

    @Test
    fun anExecutorThatTruncatesAStreamIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val body = request.body
                if (body != null && body.length != null && body.length!! > 1024) {
                    ExecutorResponse(200)
                } else {
                    inner.execute(request)
                }
            }
        }
        assertFalse(report.passed)
        assertTrue("streaming-body" in failed(report), report.toString())
    }
}
