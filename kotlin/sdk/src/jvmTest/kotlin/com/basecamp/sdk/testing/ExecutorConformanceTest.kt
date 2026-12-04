package com.basecamp.sdk.testing

import com.basecamp.sdk.DefaultExecutor
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.RequestExecutor
import io.ktor.http.Headers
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
