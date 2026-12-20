package com.basecamp.sdk.testing

import com.basecamp.sdk.CachePolicy
import com.basecamp.sdk.DefaultExecutor
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestExecutor
import com.basecamp.sdk.RetryPolicy
import com.basecamp.sdk.retrying
import io.ktor.client.HttpClient
import io.ktor.client.engine.cio.CIO
import io.ktor.client.request.header
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsBytes
import io.ktor.http.ContentType
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.http.content.ByteArrayContent
import io.ktor.utils.io.toByteArray
import com.basecamp.sdk.ExecutorException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.util.Collections
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ExecutorConformanceTest {

    private val defaults = mutableListOf<DefaultExecutor>()
    private val raws = mutableListOf<HttpClient>()

    private fun default(baseUrl: String): DefaultExecutor = DefaultExecutor {
        accessToken("conformance-token")
        this.baseUrl = baseUrl
        timeout = Duration.INFINITE
    }.also { defaults.add(it) }

    private fun run(
        caseTimeout: Duration? = null,
        executorFor: (String) -> RequestExecutor,
    ): ExecutorConformance.Report =
        try {
            // No budget given: the public entry point's own default.
            if (caseTimeout == null) ExecutorConformance.check(executorFor) else ExecutorConformance.check(caseTimeout, executorFor)
        } finally {
            defaults.forEach { it.close() }
            defaults.clear()
            raws.forEach { it.close() }
            raws.clear()
        }

    private fun failed(report: ExecutorConformance.Report): Set<String> = report.failures.map { it.name }.toSet()

    private fun detail(report: ExecutorConformance.Report, case: String): String =
        report.results.single { it.name == case }.detail

    private fun cacheOnly(request: ExecutorRequest): Boolean =
        request.headers.getAll("Cache-Control").orEmpty().flatMap { it.split(',') }
            .any { it.trim().equals("only-if-cached", ignoreCase = true) }

    /**
     * Sends a cache-only request as a plain read, throws the 200 away and
     * reports the miss: the outcome the case already accepted, at the cost of
     * a full read from the origin. [breaks] picks the requests it does it to.
     */
    private fun readsPlainThenMisses(baseUrl: String, breaks: (ExecutorRequest) -> Boolean): RequestExecutor {
        val inner = default(baseUrl)
        return RequestExecutor { request ->
            if (cacheOnly(request) && breaks(request)) {
                val plain = Headers.build {
                    request.headers.forEach { name, values -> if (!name.equals("Cache-Control", true)) appendAll(name, values) }
                }
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, plain,
                        request.body, request.idempotent, request.requestOptions, request.retryPolicy,
                    ),
                )
                throw ExecutorException.CacheMiss()
            } else {
                inner.execute(request)
            }
        }
    }

    @Test
    fun anExecutorThatSendsTheCacheOnlyRequestWithoutTheDirectiveIsCaught() {
        val report = run { baseUrl -> readsPlainThenMisses(baseUrl) { "/cached" in it.url } }
        assertEquals(setOf("cache-miss"), failed(report), report.toString())
        assertTrue(detail(report, "cache-miss").contains("/cached reached the server without only-if-cached"), report.toString())
    }

    @Test
    fun anExecutorThatSendsAClientsCacheOnlyReadWithoutTheDirectiveIsCaught() {
        val report = run { baseUrl -> readsPlainThenMisses(baseUrl) { "/cached" !in it.url } }
        assertEquals(setOf("cache-miss"), failed(report), report.toString())
        assertTrue(detail(report, "cache-miss").contains("/1/projects"), report.toString())
        assertTrue(detail(report, "cache-miss").contains("reached the server without only-if-cached"), report.toString())
    }

    @Test
    fun anExecutorThatUploadsAStreamTwiceIsCaught() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                // A stream is a factory, so the second send reopens it whole.
                if (request.body?.source is RequestBody.Source.Stream) {
                    inner.execute(request).also { inner.execute(request) }
                } else {
                    inner.execute(request)
                }
            }
        }
        assertEquals(setOf("streaming-body"), failed(report), report.toString())
        assertTrue(detail(report, "streaming-body").contains("the upload reached the server 2 times, not once"), report.toString())
    }

    @Test
    fun anExecutorThatLeavesACancelledSendRunningIsCaught() {
        // Sends in a scope of its own, so the caller's cancellation ends the
        // await (the case sees a prompt CancellationException) but not the send.
        val detached = CoroutineScope(Dispatchers.IO + SupervisorJob())
        val sends = Collections.synchronizedList(mutableListOf<Deferred<ExecutorResponse>>())
        val report = try {
            ExecutorConformance.check { baseUrl ->
                val inner = default(baseUrl)
                RequestExecutor { request -> detached.async { inner.execute(request) }.also { sends.add(it) }.await() }
            }
        } finally {
            // The suite released the stall, so the detached send finishes;
            // its outcome stays in its Deferred, then the executor closes.
            runBlocking { withTimeoutOrNull(5_000) { sends.toList().forEach { runCatching { it.join() } } } }
            detached.cancel()
            defaults.forEach { it.close() }
            defaults.clear()
        }
        assertEquals(setOf("cancellation"), failed(report), report.toString())
        assertTrue(detail(report, "cancellation").contains("cancelling the call left the request open at the server"), report.toString())
    }

    @Test
    fun anExecutorThatCancelsOnlyOneOfTwoSendsIsCaught() {
        // Hedges the held GET: a second send in a scope of its own, beside the
        // first in the caller's. Cancelled, it ends the first send (whose
        // connection closes) and leaves the second running detached.
        val detached = CoroutineScope(Dispatchers.IO + SupervisorJob())
        val sends = Collections.synchronizedList(mutableListOf<Deferred<ExecutorResponse>>())
        val report = try {
            ExecutorConformance.check { baseUrl ->
                val inner = default(baseUrl)
                RequestExecutor { request ->
                    if (request.url.endsWith("/stall")) {
                        sends.add(detached.async { inner.execute(request) })
                        try {
                            inner.execute(request)
                        } catch (e: kotlinx.coroutines.CancellationException) {
                            // Lets the second send reach the server before
                            // execute ends, so the case's verdict sees it.
                            withContext(NonCancellable) { delay(500) }
                            throw e
                        }
                    } else {
                        inner.execute(request)
                    }
                }
            }
        } finally {
            // The suite released the stall, so the detached send finishes.
            runBlocking { withTimeoutOrNull(5_000) { sends.toList().forEach { runCatching { it.join() } } } }
            detached.cancel()
            defaults.forEach { it.close() }
            defaults.clear()
        }
        assertEquals(setOf("cancellation"), failed(report), report.toString())
        assertTrue(detail(report, "cancellation").contains("cancelling the call left the request open at the server"), report.toString())
    }

    // write-redirect-not-followed, error-keeps-stored, redirected-read-whole

    /**
     * A Ktor client that follows no redirect and validates no status: what an
     * app executor sends on when it is to see every 3xx itself. (The default
     * stack refuses a write's redirect by throwing, so a fixture that is to
     * see the 3xx, or follow it, cannot sit on it.)
     */
    private fun rawClient(): HttpClient = HttpClient(CIO) {
        followRedirects = false
        expectSuccess = false
    }.also { raws.add(it) }

    private suspend fun send(
        client: HttpClient,
        request: ExecutorRequest,
        url: String = request.url,
    ): ExecutorResponse {
        val body = request.body
        val bytes = body?.open()?.toByteArray()
        val response = client.request(url) {
            method = request.method
            request.headers.forEach { name, values ->
                if (!name.equals("Content-Type", true) && !name.equals("Content-Length", true)) {
                    values.forEach { header(name, it) }
                }
            }
            if (body != null && bytes != null) setBody(ByteArrayContent(bytes, ContentType.parse(body.contentType)))
        }
        return ExecutorResponse(response.status.value, response.headers, response.bodyAsBytes())
    }

    /**
     * Follows every redirect it is answered with, writes included, with the
     * same method, headers and body: what an OkHttp client with
     * followRedirects on, or a Ktor HttpRedirect with checkHttpMethod off,
     * does to a PUT.
     */
    private fun followsRedirects(): RequestExecutor {
        val client = rawClient()
        return RequestExecutor { request ->
            var url = request.url
            var response = send(client, request)
            var hops = 0
            while (response.status in 300..399 && hops < 5) {
                val location = response.headers["Location"] ?: break
                url = java.net.URI(url).resolve(location).toString()
                hops++
                response = send(client, request, url)
            }
            response
        }
    }

    /**
     * An app executor with a store of its own, over a client that follows no
     * redirect. A GET under cacheOnly is answered from the store or misses;
     * under networkOnly it goes to the origin; under default the store answers
     * when it holds the URL, unless the GET carries `Fresh-After` (SPEC §13
     * "Reads that carry `Fresh-After`"). What it stores is its [mode]'s, never
     * a `Freshness` or `Fresh-After`.
     */
    private inner class StoringExecutor(
        private val mode: Mode,
        /** Wrong when true: the store answers a default-policy GET carrying `Fresh-After` from a fresh entry. */
        private val answersFreshAfter: Boolean = false,
    ) : RequestExecutor {
        private val client = rawClient()
        private val store = java.util.concurrent.ConcurrentHashMap<String, ExecutorResponse>()
        private val answered = Collections.synchronizedList(mutableListOf<String>())

        /** How many times the store answered a GET of [path]. */
        fun storeAnswers(path: String): Int = synchronized(answered) { answered.count { it == path } }

        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            val get = request.method == HttpMethod.Get
            val policy = request.requestOptions[CachePolicy.Key] ?: CachePolicy.Default
            val freshAfter = request.headers["Fresh-After"] != null && !answersFreshAfter
            val hit = if (get && policy == CachePolicy.CacheOnly || get && policy != CachePolicy.NetworkOnly && !freshAfter) {
                store[request.url]
            } else {
                null
            }
            if (hit != null) {
                answered.add(java.net.URI(request.url).path)
                return hit
            }
            if (get && policy == CachePolicy.CacheOnly) throw ExecutorException.CacheMiss()
            val response = send(client, request)
            if (!get) return response
            val kept = withoutClaims(response)
            // A 304 is no representation of the resource; this store keeps none.
            val keeps = response.status in 200..399 && response.status != 304
            when (mode) {
                Mode.KeepsWhatTheOriginSent -> if (keeps) store[request.url] = kept
                Mode.StoresEveryStatus -> store[request.url] = kept
                Mode.DropsOnError -> if (keeps) store[request.url] = kept else store.remove(request.url)
                Mode.KeepsRedirectsAs200 -> when (response.status) {
                    in 200..299 -> store[request.url] = kept
                    in 300..399 -> store[request.url] = ExecutorResponse(200, kept.headers, response.body)
                }
            }
            return response
        }
    }

    private enum class Mode {
        /** Keeps a 2xx or 3xx as the origin sent it; a 5xx leaves the entry. */
        KeepsWhatTheOriginSent,

        /** Wrong: keeps whatever came back, a 5xx included. */
        StoresEveryStatus,

        /** Wrong: removes the entry on any status but a 2xx or 3xx. */
        DropsOnError,

        /** Wrong: keeps a 3xx as a 200 with the 3xx's (empty) body. */
        KeepsRedirectsAs200,
    }

    private fun passed(report: ExecutorConformance.Report, case: String): Boolean =
        report.results.single { it.name == case }.passed

    @Test
    fun anExecutorThatFollowsAWritesRedirectIsCaught() {
        val report = run { followsRedirects() }
        assertFalse(passed(report, "write-redirect-not-followed"), report.toString())
        val failures = detail(report, "write-redirect-not-followed").split("; ")
        assertTrue(failures.any { it.startsWith("PUT answered 302") && "was followed" in it }, report.toString())
        assertTrue(failures.any { it.startsWith("POST answered 307") && "was followed" in it }, report.toString())
        assertTrue(failures.any { it.startsWith("client:") && "was followed" in it }, report.toString())
    }

    @Test
    fun aStoringExecutorPassesFromItsStore() {
        var executor: StoringExecutor? = null
        val report = run { StoringExecutor(Mode.KeepsWhatTheOriginSent).also { if (executor == null) executor = it } }
        assertTrue(passed(report, "write-redirect-not-followed"), report.toString())
        assertTrue(passed(report, "error-keeps-stored"), report.toString())
        assertTrue(passed(report, "redirected-read-whole"), report.toString())
        assertTrue(detail(report, "error-keeps-stored").startsWith("the stored copy answered"), report.toString())
        val store = executor!!
        assertEquals(3, store.storeAnswers("/1/projects/9.json"), "the cache-only reads came from the store")
        assertEquals(2, store.storeAnswers("/download/hop1"), "reads 2 and 3 were the stored 302")
    }

    @Test
    fun anExecutorThatStoresA5xxIsCaught() {
        val report = run { StoringExecutor(Mode.StoresEveryStatus) }
        assertEquals(
            "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy; " +
                "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
            detail(report, "error-keeps-stored"),
            report.toString(),
        )
    }

    @Test
    fun anExecutorThatDropsItsEntryOnA5xxIsCaught() {
        val report = run { StoringExecutor(Mode.DropsOnError) }
        assertEquals(
            "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone; " +
                "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
            detail(report, "error-keeps-stored"),
            report.toString(),
        )
    }

    /**
     * Resends an idempotent, bodiless request answered 500 to 599 up to
     * [waits].size more times, waiting each of [waits] first: an app
     * executor's own read retry (SPEC §13 rule 2), as Ktor's HttpRequestRetry
     * does, with real waits. It counts each status [inner] answered, per path.
     */
    private class SlowRetrying(
        private val inner: RequestExecutor,
        private val waits: List<Duration> = listOf(100.milliseconds, 200.milliseconds, 400.milliseconds),
    ) : RequestExecutor {
        private val answered = Collections.synchronizedList(mutableListOf<Pair<String, Int>>())

        /** How many of [inner]'s answers to [path] were [status]. */
        fun answers(path: String, status: Int): Int = synchronized(answered) { answered.count { it == path to status } }

        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            var response = send(request)
            for (wait in waits) {
                if (!request.idempotent || request.body != null || response.status !in 500..599) break
                delay(wait)
                response = send(request)
            }
            return response
        }

        private suspend fun send(request: ExecutorRequest): ExecutorResponse =
            inner.execute(request).also { answered.add(java.net.URI(request.url).path to it.status) }
    }

    @Test
    fun anExecutorThatRetriesAFailedReadWithRealWaitsPasses() {
        val bare = run { StoringExecutor(Mode.KeepsWhatTheOriginSent) }
        var retrying: SlowRetrying? = null
        // The default budget: each 5xx read here waits 0.7 s, where a real
        // policy waits about 10 s, both well inside it.
        val report = run { SlowRetrying(StoringExecutor(Mode.KeepsWhatTheOriginSent)).also { if (retrying == null) retrying = it } }
        assertEquals(failed(bare), failed(report), report.toString())
        assertTrue(passed(report, "error-keeps-stored"), report.toString())
        assertTrue(detail(report, "error-keeps-stored").startsWith("the stored copy answered"), report.toString())
        val executor = retrying!!
        // Each 5xx read was sent four times (once, then three retries), and
        // the case still read the stored copy after it.
        assertEquals(4, executor.answers("/1/projects/9.json", 503), report.toString())
        assertEquals(4, executor.answers("/1/projects/9.json", 500), report.toString())
    }

    @Test
    fun eachCaseHasSixtySecondsByDefault() {
        // Room for a read-retry policy like Ktor's defaults: about 10 s for
        // each of error-keeps-stored's two failing reads.
        assertEquals(60.seconds, ExecutorConformance.DEFAULT_CASE_TIMEOUT)
    }

    @Test
    fun aRetryingExecutorRunsOutOfASmallerBudget() {
        // 1.4 s of waits in error-keeps-stored against a 500 ms budget.
        val report = run(500.milliseconds) { SlowRetrying(StoringExecutor(Mode.KeepsWhatTheOriginSent)) }
        assertFalse(passed(report, "error-keeps-stored"), report.toString())
        assertEquals("did not finish within 500ms", detail(report, "error-keeps-stored"), report.toString())
    }

    @Test
    fun aCaseHeldUpPastItsBudgetInABlockingCallFails() {
        // Blocking, not suspending: withTimeout cannot end it, the clock does.
        val storing = StoringExecutor(Mode.KeepsWhatTheOriginSent)
        val report =
            run(100.milliseconds) {
                RequestExecutor { request ->
                    if (request.method == HttpMethod.Post) Thread.sleep(300)
                    storing.execute(request)
                }
            }
        assertEquals("did not finish within 100ms", detail(report, "sends-as-given"), report.toString())
    }

    @Test
    fun aCaseThatThrowsPastItsBudgetSaysItRanOver() {
        val storing = StoringExecutor(Mode.KeepsWhatTheOriginSent)
        val report =
            run(100.milliseconds) {
                RequestExecutor { request ->
                    if (request.method == HttpMethod.Post) {
                        Thread.sleep(300)
                        error("late")
                    }
                    storing.execute(request)
                }
            }
        val detail = detail(report, "sends-as-given")
        assertTrue(detail.startsWith("did not finish within 100ms; then "), report.toString())
    }

    @Test
    fun javaCallersSetTheBudgetWithAJavaDuration() {
        val report =
            ExecutorConformance.check(java.time.Duration.ofMillis(500)) {
                SlowRetrying(StoringExecutor(Mode.KeepsWhatTheOriginSent))
            }
        assertEquals("did not finish within 500ms", detail(report, "error-keeps-stored"), report.toString())
    }

    @Test
    fun aRetryingExecutorThatStoresA5xxIsStillCaught() {
        val report = run { SlowRetrying(StoringExecutor(Mode.StoresEveryStatus)) }
        assertEquals(
            "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy; " +
                "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
            detail(report, "error-keeps-stored"),
            report.toString(),
        )
    }

    @Test
    fun aRetryingExecutorThatDropsItsEntryOnAFailedAttemptIsStillCaught() {
        val report = run { SlowRetrying(StoringExecutor(Mode.DropsOnError)) }
        assertEquals(
            "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone; " +
                "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
            detail(report, "error-keeps-stored"),
            report.toString(),
        )
    }

    @Test
    fun anExecutorThatAnswersACacheOnlyReadWithAnotherBodyIsCaught() {
        // The same project, re-encoded at the same length (a tab for a space,
        // still valid JSON): a hit must be the stored copy whole.
        val report = run {
            val store = StoringExecutor(Mode.KeepsWhatTheOriginSent)
            RequestExecutor { request ->
                val response = store.execute(request)
                if (request.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) {
                    ExecutorResponse(response.status, response.headers, response.body.decodeToString().replaceFirst(": ", ":\t").encodeToByteArray())
                } else {
                    response
                }
            }
        }
        assertEquals(
            "the cache-only read after the first read came back with a body other than the one the server sent; " +
                "503: the cache-only read after it came back with a body other than the stored one; " +
                "500: the cache-only read after it came back with a body other than the stored one",
            detail(report, "error-keeps-stored"),
            report.toString(),
        )
    }

    @Test
    fun anExecutorThatKeepsARedirectAsAnEmpty200IsCaught() {
        val report = run { StoringExecutor(Mode.KeepsRedirectsAs200) }
        assertEquals(
            "read 2: returned 200 with 0 bytes that are not the file; " +
                "a redirect's empty body kept as a 200 is handed to the caller as the file; " +
                "read 3: returned 200 with 0 bytes that are not the file; " +
                "a redirect's empty body kept as a 200 is handed to the caller as the file",
            detail(report, "redirected-read-whole"),
            report.toString(),
        )
    }

    /** Answers a download's hop 1 with [status] and [location] itself; everything else goes to the default stack. */
    private fun answersHopOne(baseUrl: String, status: Int, location: (String) -> String): RequestExecutor {
        val inner = default(baseUrl)
        return RequestExecutor { request ->
            if (request.url.endsWith("/download/hop1")) {
                ExecutorResponse(status, Headers.build { append("Location", location(baseUrl)) })
            } else {
                inner.execute(request)
            }
        }
    }

    @Test
    fun anExecutorThatAnswersHopOneWithAnotherLocationIsCaught() {
        val report = run { baseUrl -> answersHopOne(baseUrl, 302) { "/elsewhere/download/file" } }
        assertEquals(setOf("redirected-read-whole"), failed(report), report.toString())
        assertEquals(
            (1..3).joinToString("; ") {
                "read $it: returned 302 with Location /elsewhere/download/file, not the redirect the server sent"
            },
            detail(report, "redirected-read-whole"),
            report.toString(),
        )
    }

    @Test
    fun anExecutorThatDropsTheRedirectsQueryIsCaught() {
        val report = run { baseUrl -> answersHopOne(baseUrl, 302) { "/download/file" } }
        assertEquals(setOf("redirected-read-whole"), failed(report), report.toString())
        assertEquals(
            (1..3).joinToString("; ") {
                "read $it: returned 302 with Location /download/file, not the redirect the server sent"
            },
            detail(report, "redirected-read-whole"),
            report.toString(),
        )
    }

    @Test
    fun anExecutorThatAddsUserinfoToTheRedirectIsCaught() {
        val report = run { baseUrl ->
            answersHopOne(baseUrl, 302) { it.replace("http://", "http://user@") + "/download/file?sig=conformance" }
        }
        assertEquals(setOf("redirected-read-whole"), failed(report), report.toString())
        assertTrue(
            detail(report, "redirected-read-whole").startsWith("read 1: returned 302 with Location http://user@127.0.0.1:"),
            report.toString(),
        )
        assertTrue(detail(report, "redirected-read-whole").contains("not the redirect the server sent"), report.toString())
    }

    @Test
    fun anExecutorThatAnswersHopOneWithAnotherRedirectStatusIsCaught() {
        val report = run { baseUrl -> answersHopOne(baseUrl, 307) { "$it/download/file?sig=conformance" } }
        assertEquals(setOf("redirected-read-whole"), failed(report), report.toString())
        assertTrue(
            detail(report, "redirected-read-whole").startsWith("read 1: returned 307 with Location http://127.0.0.1:"),
            report.toString(),
        )
        assertTrue(detail(report, "redirected-read-whole").contains("not the redirect the server sent"), report.toString())
    }

    @Test
    fun theDefaultExecutorPassesEveryCase() {
        val report = run { default(it) }
        assertTrue(report.passed, report.toString())
        assertEquals(ExecutorConformance.cases, report.results.map { it.name })
        // The server saw the connection close, not merely its wait run out.
        assertTrue(detail(report, "cancellation").contains("the server saw the request closed"), report.toString())
    }

    // SPEC §13 "Retrying an App Executor": the optional wrapper keeps every
    // case the executor beneath it passes.
    @Test
    fun theDefaultExecutorRetryingPassesEveryCase() {
        val report = run { default(it).retrying() }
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
                response.status == 200 && response.headers["ETag"] != null -> response.also { store[request.url] = withoutClaims(it) }
                else -> response
            }
        }
    }

    /** [response] as a store keeps it: without `Freshness` or `Fresh-After` (SPEC §13). */
    private fun withoutClaims(response: ExecutorResponse) = ExecutorResponse(
        response.status,
        Headers.build {
            response.headers.forEach { name, values ->
                if (!name.equals("Freshness", true) && !name.equals("Fresh-After", true)) appendAll(name, values)
            }
        },
        response.body, response.url, response.notModified, response.walkTag,
    )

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
        // Its store also answers a networkOnly read, so the 5xx never reaches
        // the caller: error-keeps-stored catches that as well. It keeps every
        // 200 with an ETag, a Freshness: stale one too: read-your-writes. And
        // it answers a read carrying Fresh-After from storage: fresh-after-store.
        assertEquals(
            setOf("revalidation", "error-keeps-stored", "read-your-writes", "fresh-after-store"), failed(report), report.toString(),
        )
        assertTrue(report.results.single { it.name == "revalidation" }.detail.contains("saw no request"), report.toString())
        assertTrue(detail(report, "error-keeps-stored").contains("the read answered 503 succeeded"), report.toString())
    }

    @Test
    fun anExecutorThatHandsBackTheRaw304IsCaught() {
        val report = run { baseUrl -> revalidating(default(baseUrl), resolve304 = false) }
        // fresh-after-store's step 6 is answered 304 too, and comes back raw.
        assertEquals(setOf("revalidation", "fresh-after-store"), failed(report), report.toString())
        assertTrue(detail(report, "fresh-after-store").contains("came back 304"), report.toString())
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
        // Last, after cancellation, the page-walk cases, read-your-writes, fresh-after-store and late-304 (SPEC §13's order).
        assertEquals(
            listOf(
                "cancellation", "page-walk-tag", "page-walk-staging", "read-your-writes", "fresh-after-store", "late-304",
                "errors-pass-through",
            ),
            ExecutorConformance.cases.takeLast(7),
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

    // -- read-your-writes (SPEC §13 "Read-Your-Writes Tokens") --

    @Test
    fun theDefaultExecutorPassesReadYourWrites() {
        val report = run { baseUrl -> default(baseUrl) }
        assertTrue(passed(report, "read-your-writes"), report.toString())
    }

    @Test
    fun anExecutorThatDropsFreshAfterFailsReadYourWrites() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            RequestExecutor { request ->
                val response = inner.execute(request)
                val headers = Headers.build {
                    response.headers.entries().filterNot { it.key.equals("Fresh-After", ignoreCase = true) }
                        .forEach { (name, values) -> appendAll(name, values) }
                }
                ExecutorResponse(response.status, headers, response.body, response.url, response.notModified)
            }
        }
        assertFalse(passed(report, "read-your-writes"), report.toString())
        assertTrue(detail(report, "read-your-writes").startsWith("the read after the update carried Fresh-After []"), report.toString())
    }

    @Test
    fun anExecutorThatStoresAStaleReadFailsReadYourWrites() {
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            val store = java.util.concurrent.ConcurrentHashMap<String, ExecutorResponse>()
            RequestExecutor { request ->
                val get = request.method == HttpMethod.Get
                if (get && request.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) {
                    store[request.url] ?: throw ExecutorException.CacheMiss()
                } else {
                    inner.execute(request).also { if (get && it.status == 200) store[request.url] = it }
                }
            }
        }
        assertFalse(passed(report, "read-your-writes"), report.toString())
        assertTrue(detail(report, "read-your-writes").contains("Freshness: stale came back with the project"), report.toString())
    }

    // -- fresh-after-store (SPEC §13 "Reads that carry `Fresh-After`") --

    @Test
    fun theDefaultExecutorPassesFreshAfterStoreByStoringNothing() {
        val report = run { baseUrl -> default(baseUrl) }
        assertTrue(passed(report, "fresh-after-store"), report.toString())
        assertEquals(
            "stores nothing: both cache-only reads missed, and both reads carrying Fresh-After reached the server",
            detail(report, "fresh-after-store"),
        )
    }

    @Test
    fun aConformingStorePassesEveryCase() {
        // The baseline for the broken stores below: each fails fresh-after-store alone.
        val report = run { baseUrl -> com.basecamp.sdk.StagingStore(send = default(baseUrl)::execute) }
        assertTrue(report.passed, report.toString())
        assertEquals(
            "stored a read carrying Fresh-After without its freshness claims, and revalidated it",
            detail(report, "fresh-after-store"),
        )
    }

    @Test
    fun aStoreThatStepsAsideForFreshAfterIsCaught() {
        // bc3-ios's allowlisting store: a GET carrying Fresh-After sent no
        // validator and stored nothing, so the store kept the pre-write body.
        val report = run { baseUrl -> com.basecamp.sdk.StagingStore(skipsFreshAfter = true, send = default(baseUrl)::execute) }
        assertEquals(setOf("fresh-after-store"), failed(report), report.toString())
        val failures = detail(report, "fresh-after-store").split("; ")
        assertTrue(failures.any { it.startsWith("(4)") && "the store stepped aside for it" in it }, report.toString())
        assertTrue(
            failures.any { it == "(5) a cache-only read after (4) answered version 1, not version 2: a GET carrying Fresh-After was not stored" },
            report.toString(),
        )
    }

    @Test
    fun aStoreThatKeepsFreshnessClaimsIsCaught() {
        val report = run { baseUrl -> com.basecamp.sdk.StagingStore(keepsClaims = true, send = default(baseUrl)::execute) }
        assertEquals(setOf("fresh-after-store"), failed(report), report.toString())
        val failures = detail(report, "fresh-after-store").split("; ")
        assertTrue(
            failures.any { it == "(5) a cache-only read after (4) carried Freshness and Fresh-After: the store kept a freshness claim" },
            report.toString(),
        )
        // The 304 merged with the stored headers: the answer carries what the server's did not.
        assertTrue(failures.any { it.startsWith("(6)") && "a stored freshness claim" in it }, report.toString())
    }

    @Test
    fun aStoreThatStripsTheClaimsFromTheAnswerItReturnsIsCaught() {
        // Capture and require read the answer the executor returns: a store
        // that keeps no claim must still hand back the server's.
        val report = run { baseUrl ->
            val store = com.basecamp.sdk.StagingStore(send = default(baseUrl)::execute)
            object : RequestExecutor, com.basecamp.sdk.PageWalkStaging by store {
                override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
                    val response = store.execute(request)
                    if (request.method != HttpMethod.Get) return response
                    val headers = Headers.build {
                        response.headers.forEach { name, values ->
                            val claim = name.equals("Fresh-After", true) ||
                                name.equals("Freshness", true) && values.all { it.equals("fresh", true) }
                            if (!claim) appendAll(name, values)
                        }
                    }
                    return ExecutorResponse(response.status, headers, response.body, response.url, response.notModified, response.walkTag)
                }
            }
        }
        assertEquals(setOf("fresh-after-store"), failed(report), report.toString())
        assertTrue(
            detail(report, "fresh-after-store").startsWith("(4) a read carrying Fresh-After came back without"),
            report.toString(),
        )
    }

    @Test
    fun aStoreThatAnswersAReadCarryingFreshAfterFromAFreshEntryIsCaught() {
        val conforming = run { StoringExecutor(Mode.KeepsWhatTheOriginSent) }
        assertTrue(passed(conforming, "fresh-after-store"), conforming.toString())
        assertEquals(
            "stored a read carrying Fresh-After without its freshness claims (sends no validators)",
            detail(conforming, "fresh-after-store"),
        )
        // It keys on the policy option alone and ignores the request's headers,
        // so step 4's no-cache does not stop it answering from a fresh entry.
        val report = run { StoringExecutor(Mode.KeepsWhatTheOriginSent, answersFreshAfter = true) }
        assertEquals(failed(conforming) + "fresh-after-store", failed(report), report.toString())
        assertTrue(
            detail(report, "fresh-after-store")
                .startsWith("(4) a read carrying Fresh-After never reached the server: it was answered from storage"),
            report.toString(),
        )
    }

    // -- page-walk-tag, page-walk-staging (SPEC §13 "Page walks") --

    @Test
    fun theDefaultExecutorPassesThePageWalkCasesByKeepingNoTagsAndNotStaging() {
        val report = run { baseUrl -> default(baseUrl) }
        assertTrue(passed(report, "page-walk-tag"), report.toString())
        assertEquals("every cache-only read missed (keeps no tags)", detail(report, "page-walk-tag"))
        assertEquals("does not stage (not PageWalkStaging)", detail(report, "page-walk-staging"))
    }

    @Test
    fun aTaggingExecutorPassesThePageWalkCases() {
        val report = run { baseUrl -> com.basecamp.sdk.TaggingStore(send = default(baseUrl)::execute) }
        assertTrue(passed(report, "page-walk-tag"), report.toString())
        assertTrue(detail(report, "page-walk-tag").startsWith("every walk tag returned"), report.toString())
        assertTrue(passed(report, "page-walk-staging"), report.toString())
    }

    @Test
    fun aStagingExecutorPassesThePageWalkCases() {
        val report = run { baseUrl -> com.basecamp.sdk.StagingStore(send = default(baseUrl)::execute) }
        assertTrue(passed(report, "page-walk-tag"), report.toString())
        assertTrue(passed(report, "page-walk-staging"), report.toString())
        assertEquals(
            "held a begun walk unseen, dropped an abandoned one, kept the later-begun of two, and kept a 404's removal through a commit",
            detail(report, "page-walk-staging"),
        )
    }

    @Test
    fun aStagingExecutorThatKeepsNoTagsPassesThePageWalkCases() {
        val report = run { baseUrl ->
            val store = com.basecamp.sdk.StagingStore(send = default(baseUrl)::execute)
            object : RequestExecutor, com.basecamp.sdk.PageWalkStaging by store {
                override suspend fun execute(request: ExecutorRequest): ExecutorResponse =
                    store.execute(request).let { ExecutorResponse(it.status, it.headers, it.body, it.url, it.notModified) }
            }
        }
        assertTrue(passed(report, "page-walk-tag"), report.toString())
        assertTrue(passed(report, "page-walk-staging"), report.toString())
    }

    @Test
    fun anExecutorThatKeepsTheOldTagThroughA304IsCaught() {
        val report = run { baseUrl -> com.basecamp.sdk.TaggingStore(retags = false, send = default(baseUrl)::execute) }
        assertFalse(passed(report, "page-walk-tag"), report.toString())
        assertTrue(detail(report, "page-walk-tag").startsWith("a 304 under walk B: the cache-only read returned walk tag conformance-a-"), report.toString())
    }

    @Test
    fun anExecutorThatKeepsAWalksTagThroughAnUnwalked200IsCaught() {
        val report = run { baseUrl ->
            val store = com.basecamp.sdk.TaggingStore(send = default(baseUrl)::execute)
            var lastTag: String? = null
            RequestExecutor { request ->
                store.execute(request).let { response ->
                    if (response.walkTag != null) lastTag = response.walkTag
                    if (response.walkTag == null && cacheOnly(request) && response.status == 200) {
                        ExecutorResponse(response.status, response.headers, response.body, walkTag = lastTag)
                    } else {
                        response
                    }
                }
            }
        }
        assertFalse(passed(report, "page-walk-tag"), report.toString())
        assertTrue(detail(report, "page-walk-tag").startsWith("a 200 under no walk:"), report.toString())
    }

    @Test
    fun aStagingExecutorThatCommitsInFinishOrderIsCaught() {
        val report = run { baseUrl ->
            com.basecamp.sdk.StagingStore(com.basecamp.sdk.StagingStore.Mode.CommitsInFinishOrder, send = default(baseUrl)::execute)
        }
        assertEquals(setOf("page-walk-staging"), failed(report) intersect setOf("page-walk-tag", "page-walk-staging"), report.toString())
        assertTrue(detail(report, "page-walk-staging").startsWith("two overlapping walks committed later-begun first:"), report.toString())
    }

    @Test
    fun aStagingExecutorThatBringsBackA404dEntryIsCaught() {
        val report = run { baseUrl ->
            com.basecamp.sdk.StagingStore(com.basecamp.sdk.StagingStore.Mode.Resurrects, send = default(baseUrl)::execute)
        }
        assertEquals(
            "a walk that stored the entry before its 404 brought it back when it committed",
            detail(report, "page-walk-staging"),
            report.toString(),
        )
    }

    @Test
    fun aStagingExecutorThatShowsABegunWalksWritesIsCaught() {
        val report = run { baseUrl ->
            com.basecamp.sdk.StagingStore(com.basecamp.sdk.StagingStore.Mode.WritesThrough, send = default(baseUrl)::execute)
        }
        assertTrue(detail(report, "page-walk-staging").startsWith("a begun walk's 200 before it finishes:"), report.toString())
        assertFalse(passed(report, "page-walk-staging"))
    }

    // -- late-304 (SPEC §13 "Page walks", §17 step 2) --

    private val lateKept = "kept version 2 through a late 304 for version 1"

    // Each late-304 test keeps the first store it is handed: the suite calls
    // the factory again for the cancellation case's stall origin.

    @Test
    fun aStagingStoreThatRefreshesOnlyTheEntryIts304ValidatedPassesLate304() {
        var store: com.basecamp.sdk.StagingStore? = null
        val report = run { baseUrl -> com.basecamp.sdk.StagingStore(send = default(baseUrl)::execute).also { if (store == null) store = it } }
        assertTrue(passed(report, "late-304"), report.toString())
        assertEquals(
            "outside a walk, $lateKept; a begun walk's page, $lateKept, and through the walk's commit",
            detail(report, "late-304"),
        )
        // Both halves reached the late 304: the plain read's and the walk's page.
        assertEquals(
            listOf("/late-304/plain.json", "/late-304/walk.json"),
            store!!.revalidated.filter { "/late-304/" in it }.map { java.net.URI(it).path },
        )
        val walk = store.calls.filter { "late-304" in it }
        assertEquals(2, walk.size, walk.toString())
        assertTrue(walk[0].startsWith("begin ") && walk[1].startsWith("commit "), walk.toString())
    }

    @Test
    fun aStoreThatDoesNotStagePassesLate304OutsideAWalk() {
        var store: com.basecamp.sdk.TaggingStore? = null
        val report = run { baseUrl -> com.basecamp.sdk.TaggingStore(send = default(baseUrl)::execute).also { if (store == null) store = it } }
        assertTrue(passed(report, "late-304"), report.toString())
        assertEquals("outside a walk, $lateKept; does not stage (not PageWalkStaging)", detail(report, "late-304"))
        assertEquals(1, store!!.revalidated.count { "/late-304/" in it })
    }

    @Test
    fun aStoreThatWritesALate304BackOverTheNewerEntryIsCaught() {
        val report = run { baseUrl ->
            com.basecamp.sdk.StagingStore(late304Unconditional = true, send = default(baseUrl)::execute)
        }
        assertFalse(passed(report, "late-304"), report.toString())
        assertEquals(
            "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2; " +
                "a begun walk's page: after the walk committed, the cache-only read answered version 1, not version 2",
            detail(report, "late-304"),
        )
    }

    @Test
    fun aStoreThatDoesNotStageAndWritesALate304BackIsCaughtOutsideAWalk() {
        val report = run { baseUrl ->
            com.basecamp.sdk.TaggingStore(late304Unconditional = true, send = default(baseUrl)::execute)
        }
        assertFalse(passed(report, "late-304"), report.toString())
        assertEquals(
            "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2",
            detail(report, "late-304"),
        )
    }

    @Test
    fun aStoreThatSendsNoValidatorsPassesLate304() {
        // The broken knob is on, and still nothing comes back late: no 304 at all.
        var store: com.basecamp.sdk.StagingStore? = null
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            com.basecamp.sdk.StagingStore(late304Unconditional = true, send = { request ->
                val stripped = Headers.build {
                    request.headers.forEach { name, values -> if (!name.equals("If-None-Match", true)) appendAll(name, values) }
                }
                inner.execute(
                    ExecutorRequest(
                        request.operation, request.method, request.url, stripped,
                        request.body, request.idempotent, request.requestOptions, request.retryPolicy,
                    ),
                )
            }).also { if (store == null) store = it }
        }
        assertTrue(passed(report, "late-304"), report.toString())
        val unheld = "read A came back without the server holding it (no validator for version 1 sent)"
        assertEquals("outside a walk, $unheld; a begun walk's page, $unheld", detail(report, "late-304"))
        assertEquals(0, store!!.revalidated.count { "/late-304/" in it })
    }

    @Test
    fun anExecutorWhoseHeldReadTimesOutBeforeTheReleasePasses() {
        // One request at a time, each bounded at 1 s: A gives up while B waits
        // behind it; B then stores version 2 within the case's bound. A ended
        // before any 304 could reach it, so the case does not judge it.
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            val connection = kotlinx.coroutines.sync.Mutex()
            com.basecamp.sdk.TaggingStore(send = { request ->
                connection.withLock {
                    withTimeoutOrNull(1.seconds) { inner.execute(request) }
                        ?: throw java.io.IOException("read timed out")
                }
            })
        }
        assertTrue(passed(report, "late-304"), report.toString())
        assertEquals(
            "outside a walk, read A ended before its held reply was released; not checked; does not stage (not PageWalkStaging)",
            detail(report, "late-304"),
        )
    }

    @Test
    fun anExecutorThatRefusesARequestWhileAnotherIsInFlightPassesLate304() {
        // One connection that will not queue: B is refused while A is held, as a
        // connection pool's acquisition timeout would, and stores no version 2.
        val refused = java.util.concurrent.atomic.AtomicInteger()
        val report = run { baseUrl ->
            val inner = default(baseUrl)
            val busy = java.util.concurrent.atomic.AtomicBoolean()
            com.basecamp.sdk.TaggingStore(send = { request ->
                if (!busy.compareAndSet(false, true)) {
                    refused.incrementAndGet()
                    throw java.io.IOException("no connection available")
                }
                try { inner.execute(request) } finally { busy.set(false) }
            })
        }
        assertTrue(passed(report, "late-304"), report.toString())
        assertTrue(refused.get() > 0, "B was never refused")
        assertEquals(
            "outside a walk, read B's version 2 was not stored; not checked; does not stage (not PageWalkStaging)",
            detail(report, "late-304"),
        )
    }

    @Test
    fun theDefaultExecutorPassesLate304ByStoringNothing() {
        val report = run { baseUrl -> default(baseUrl) }
        assertTrue(passed(report, "late-304"), report.toString())
        assertEquals(
            "stores nothing: the cache-only read after a plain read missed, so no entry for a late 304 to overwrite",
            detail(report, "late-304"),
        )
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
