package com.basecamp.sdk.testing

import com.basecamp.sdk.BasecampClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.CachePolicy
import com.basecamp.sdk.ExecutorException
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.OperationInfo
import com.basecamp.sdk.PageWalk
import com.basecamp.sdk.PageWalkStaging
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestExecutor
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.RetryPolicy
import com.basecamp.sdk.downloadRetryPolicy
import com.basecamp.sdk.generated.services.ProjectsApi
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.UpdateProjectBody
import com.basecamp.sdk.http.BasecampHttpClient
import com.sun.net.httpserver.HttpExchange
import com.sun.net.httpserver.HttpServer
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.selects.select
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.withTimeoutOrNull
import java.io.IOException
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketTimeoutException
import java.util.Collections
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TimeSource
import kotlin.time.toKotlinDuration

/**
 * A conformance suite for a [RequestExecutor] (SPEC.md §13 "Request
 * Executor"), run against a loopback server the suite starts and stops.
 *
 * An app that brings its own executor runs it from its own tests:
 *
 * ```kotlin
 * val report = ExecutorConformance.check { baseUrl -> MyExecutor(okHttp) }
 * assertTrue(report.passed, report.toString())
 * ```
 *
 * The status, once-only and cache-miss cases also build a [BasecampClient] on
 * the executor and check the client's mapping of what it returns (SPEC §6).
 *
 * The factory is handed the loopback server's base URL, for an executor that
 * needs one (the SDK's own [com.basecamp.sdk.DefaultExecutor] refuses a URL
 * outside its configured origin); an executor that sends wherever it is told
 * can ignore it. No test framework is needed: the result is a [Report].
 *
 * Each case has a time budget, [DEFAULT_CASE_TIMEOUT] (60 s) unless [check]
 * or [run] is given another; a case not done within it fails "did not finish
 * within". An executor may resend an idempotent read under its own retry
 * policy (SPEC §13 rule 2), and its backoff runs inside the budget: a policy
 * like Ktor's `HttpRequestRetry` defaults (three retries at 1, 2 and 4 s plus
 * up to 1 s of jitter each, about 10 s for a read that keeps failing) spends
 * about 20 s in error-keeps-stored, which reads a 503 and a 500, and about
 * as much in statuses-pass-through and non-idempotent-once, whose client reads
 * are answered 500 and 503. An executor whose policy waits longer passes a
 * larger budget, or, better, keeps its retry rule and shortens the wait for
 * the conformance run.
 *
 * The cases:
 * - **sends-as-given**: the method, URL (query included), headers and body
 *   reach the server as the request names them, User-Agent, Accept and
 *   Content-Type each exactly once; Accept and Content-Type unchanged, while
 *   User-Agent may be the executor's own (append the SDK's token to it);
 *   the response's status, headers and body come back as the server sent them.
 * - **statuses-pass-through**: 304, 401, 403, 404, 422, 429 (with
 *   Retry-After), 500 and 503 come back as responses, with their status,
 *   headers and body, never as thrown errors; a client on the executor maps
 *   each (a 304 to api_error, a 429 with its Retry-After of 1).
 * - **non-idempotent-once**: a non-idempotent POST answered 503 is sent once.
 * - **write-redirect-not-followed**: a PUT answered by a same-origin 302 and a
 *   POST answered by a same-origin 307 each reach the server once and come
 *   back as that 3xx (or as the SDK's own api_error [BasecampException]
 *   carrying it, as a wrapped default executor throws), with nothing sent to
 *   the Location; a client's project update answered 302 surfaces api_error with
 *   status 302 after one execute and one request (SPEC §13 "Request
 *   Executor" rule 4: a write's redirect comes back).
 * - **cache-miss**: an `only-if-cached` read with nothing cached either throws
 *   [ExecutorException.CacheMiss] or returns the 504, and is not retried; an
 *   executor may answer it from its own store without sending, but whatever
 *   it does send carries `only-if-cached`, so the origin can say "nothing
 *   stored" instead of serving (and the executor discarding) a full read.
 * - **revalidation**: a resource answered 200 with an ETag and 304 to that
 *   validator reads twice through a client on the executor, both with the
 *   body: an executor that sends validators resolves the 304 itself. Then a
 *   second such resource is executed twice directly: a response carrying
 *   [ExecutorResponse.notModified] fails unless the server saw a request
 *   during that execute, the last one carried the ETag as If-None-Match, and
 *   the response is the 200 with the stored body. The flag is never required.
 * - **error-keeps-stored**: through a client, as `observe` reads: a
 *   networkOnly read stores (or not), a cacheOnly read hits or misses; then,
 *   for a 503 and a 500 answering a networkOnly read (api_error with that
 *   status), the next cacheOnly read must hit with the same body if the first
 *   one hit, and miss if it missed: a 5xx leaves a stored copy alone (rule 3).
 * - **redirected-read-whole**: a download's hop 1 as the SDK sends it,
 *   answered by a long-lived same-origin 302 with no body, executed three
 *   times: each answer is the 302 with its Location or the file it leads to,
 *   never the 302's empty body kept as a 2xx (rule 3).
 * - **streaming-body**: a 1 MiB streamed body arrives whole and in order, and
 *   reaches the server exactly once (a POST sent twice is two uploads); when
 *   the executor declares [RequestExecutor.supportsUploadProgress], the last
 *   progress report's sent count equals its length.
 * - **cancellation**: cancelling the caller while the server stalls ends
 *   [RequestExecutor.execute] with cancellation, promptly: execute itself
 *   ends by throwing it, never by returning or swallowing it, and the request
 *   it abandoned ends at the server too: every connection it opened for the
 *   held request closes while the server still holds the reply, none left
 *   running detached from the caller.
 * - **page-walk-tag** (SPEC §13 "Page walks"): GETs carrying a [PageWalk]
 *   the executor was never told to begin, each followed by a cache-only read
 *   of the same URL. An executor that answers with no
 *   [ExecutorResponse.walkTag] (or misses) passes: it keeps no tags. One that
 *   returns a tag must return the tag of the request that last stored or
 *   refreshed the entry: walk A's after a 200 under A, walk B's after a bare
 *   304 under B (retagged though nothing else changed), and none after a 200
 *   from a request carrying no walk.
 * - **page-walk-staging**: for an executor that implements
 *   [PageWalkStaging] (one that doesn't passes), through `beginWalk`,
 *   `finishWalk` and cache-only reads of one URL the server changes on every
 *   fetch: a begun walk's 200 is not seen until it commits; an abandoned walk
 *   leaves the entry stored before it; a committed one is answered with its
 *   body and tag; of two overlapping walks committed in the opposite order to
 *   their begins, the later-begun one's entry stands. An executor that
 *   removes an entry on a 404 must not bring it back when a walk that stored
 *   it before the 404 commits.
 * - **read-your-writes**: through a client, an update the server answers with
 *   `Fresh-After`, then a read that must reach the server carrying that token
 *   exactly once, answered 200 with an ETag, `Freshness: stale` and
 *   `Cache-Control: private, no-store`; then a cache-only read of it must miss,
 *   since a store never keeps a stale answer (SPEC §13 "Read-Your-Writes Tokens").
 * - **fresh-after-store** (SPEC §13 "Cache Policy and Reactive Reads",
 *   "Reads that carry `Fresh-After`"): six direct executes of one URL. A
 *   plain GET stores version 1 (fresh for an hour); a networkOnly GET shows
 *   whether the executor sends validators; a cacheOnly GET whether it has a
 *   store. Then a default-policy GET carrying `Fresh-After` and
 *   `Cache-Control: no-cache`, as the SDK sends it, must reach the server
 *   whatever the policy in its options says (with version 1's ETag when it sends validators) and come back as
 *   its 200 with version 2, `Freshness: fresh` and its token both included; a cacheOnly GET
 *   must answer version 2 carrying neither `Freshness` nor `Fresh-After`;
 *   and a GET carrying `Fresh-After` and `Cache-Control: no-cache` must reach
 *   the server (with version 2's ETag when it sends validators), its bare
 *   304's answer carrying neither. An executor with no store passes by
 *   missing both cache-only reads.
 * - **late-304** (SPEC §13 "Page walks", §17 step 2): a 304 refreshes only
 *   the entry its own request validated. A plain GET stores version 1; a
 *   network-only GET (A) goes out carrying its ETag as If-None-Match, and the
 *   server holds the reply; meanwhile a network-only GET (B) is answered 200
 *   with version 2 under another ETag; then A is answered with a bare 304. A
 *   must come back 2xx, and a cache-only read must answer version 2. For an
 *   executor that implements [PageWalkStaging] it runs again with A as a
 *   begun walk's page, and reads version 2 again after that walk commits. An
 *   executor that stores nothing, sends no validator, or doesn't let B reach
 *   the server while A is held passes; the detail says which.
 * - **errors-pass-through**: a client on an executor the suite supplies, which
 *   throws an exception of a suite-private type, surfaces that same instance,
 *   unwrapped (SPEC §13 "The executor's own errors are the app's"). It checks
 *   the SDK side of the seam, the version the app links: [executorFor]'s
 *   executor is not called.
 */
object ExecutorConformance {

    /** One case's outcome. [detail] says what was wrong, or what was seen. */
    class CaseResult(val name: String, val passed: Boolean, val detail: String) {
        override fun toString(): String = (if (passed) "PASS " else "FAIL ") + "$name: $detail"
    }

    /** Every case's outcome; [passed] when all of them passed. */
    class Report(val results: List<CaseResult>) {
        val passed: Boolean get() = results.all { it.passed }
        val failures: List<CaseResult> get() = results.filterNot { it.passed }
        override fun toString(): String = results.joinToString("\n")
    }

    /** The names of the cases, in the order they run. */
    val cases: List<String> = listOf(
        "sends-as-given",
        "statuses-pass-through",
        "non-idempotent-once",
        "write-redirect-not-followed",
        "cache-miss",
        "revalidation",
        "error-keeps-stored",
        "redirected-read-whole",
        "streaming-body",
        "cancellation",
        "page-walk-tag",
        "page-walk-staging",
        "read-your-writes",
        "fresh-after-store",
        "late-304",
        "errors-pass-through",
    )

    /** The time each case has unless [check] or [run] is given another: 60 s. */
    val DEFAULT_CASE_TIMEOUT: Duration = 60.seconds

    /** How long the cancellation case's stall listener holds a reply that is never released. */
    private const val STALL_HOLD_MILLIS = 15_000L
    private const val STREAM_BYTES = 1024 * 1024
    private const val ANSWER_HEADER = "X-Conformance-Answer"
    private const val SENDS_REPLY = """{"received":"as-given"}"""
    private val REVALIDATED_PATH = Regex("/1/projects/7(\\.json)?")
    private const val PROBED_PATH = "/1/projects/8.json"
    private const val PROBED_ETAG = "\"v8\""
    private const val PROBED_PROJECT = """{"id":8,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"Probed","url":"https://x/8.json","app_url":"https://x/8","people":{"team":{"count":0,"sample":[]}}}"""
    private const val REVALIDATED_ETAG = "\"v1\""
    private const val REVALIDATED_PROJECT = """{"id":7,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"Revalidated","url":"https://x/7.json","app_url":"https://x/7","people":{"team":{"count":0,"sample":[]}}}"""


    /** Where every write-redirect-not-followed redirect points; it answers anything 200. */
    private const val LANDED_PATH = "/write-redirect/landed"
    private const val REDIRECTED_PUT_PATH = "/write-redirect/put"
    private const val REDIRECTED_POST_PATH = "/write-redirect/post"

    /** The account (and project id) of write-redirect-not-followed's client call, a project update answered 302. */
    private const val WRITE_REDIRECT_ACCOUNT = 302L
    private val REDIRECTED_UPDATE_PATH = Regex("/302/projects/302(\\.json)?")

    /**
     * read-your-writes' project, read by no other case: a PUT answered 200
     * with [RYW_TOKEN] as Fresh-After, a GET answered 200 stale and no-store.
     */
    private const val RYW_PROJECT_ID = 11L
    private val RYW_PATH = Regex("/1/projects/11(\\.json)?")
    private const val RYW_TOKEN = "v1.conformance-ryw"
    private const val RYW_NAME = "Read your writes"
    private const val RYW_PROJECT = """{"id": 11, "status": "active", "created_at": "2025-01-01T00:00:00Z", """ +
        """"updated_at": "2025-01-01T00:00:00Z", "name": "Read your writes", """ +
        """"url": "https://3.basecampapi.com/1/projects/11.json", """ +
        """"app_url": "https://3.basecamp.com/1/projects/11", "people": {"team": {"count": 0, "sample": []}}}"""

    /** The resource error-keeps-stored reads: 200 with an ETag until the suite turns its failure on. */
    private const val STORED_PROJECT_ID = 9L
    private val STORED_PATH = Regex("/1/projects/9(\\.json)?")
    private const val STORED_ETAG = "\"v9\""
    private const val STORED_NAME = "Stored"
    private const val STORED_PROJECT = """{"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", """ +
        """"updated_at": "2025-01-01T00:00:00Z", "name": "Stored", """ +
        """"url": "https://3.basecampapi.com/1/projects/9.json", """ +
        """"app_url": "https://3.basecamp.com/1/projects/9", "people": {"team": {"count": 0, "sample": []}}}"""

    /** The 5xx statuses error-keeps-stored answers its reads with, in turn. */
    private val FAILING_STATUSES = listOf(503, 500)

    /** A download's hop 1, answered by a long-lived 302 with no body, and the file it leads to. */
    private const val DOWNLOAD_PATH = "/download/hop1"
    private const val DOWNLOAD_FILE_PATH = "/download/file"

    /** The signed-style query the hop-1 redirect carries; the file is answered only with it. */
    private const val DOWNLOAD_FILE_QUERY = "sig=conformance"

    /** The file the download's redirect leads to: never empty, so an empty body is never the file. */
    private val DOWNLOAD_FILE = "conformance download file".encodeToByteArray()

    /** How long the case waits, once cancelled, for the server to see the held connection close. */
    private const val PROBE_MILLIS = 3_000L

    /**
     * A client built on [executor], for the cases that prove the mapping a
     * client makes of what the executor returns. Its executes are counted.
     */
    private class Counted(val executor: RequestExecutor) : RequestExecutor {
        val executes = AtomicInteger()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            executes.incrementAndGet()
            return executor.execute(request)
        }
    }

    private fun clientOn(executor: RequestExecutor, server: Loopback): BasecampClient = BasecampClient {
        baseUrl = server.baseUrl
        this.executor = executor
    }

    /** One generated read through a client on the executor, answered with [status]; what it threw. */
    private suspend fun readThroughClient(
        executor: RequestExecutor,
        server: Loopback,
        options: RequestOptions,
    ): Pair<Throwable?, Int> {
        val counted = Counted(executor)
        val client = clientOn(counted, server)
        try {
            val thrown = try {
                client.forAccount("1").projects.list(requestOptions = options)
                null
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                e
            }
            return thrown to counted.executes.get()
        } finally {
            client.close()
        }
    }

    /** Runs every case, blocking the calling thread, each within [DEFAULT_CASE_TIMEOUT]; see [run]. */
    @JvmStatic
    fun check(executorFor: (baseUrl: String) -> RequestExecutor): Report = runBlocking { run(executorFor) }

    /** Runs every case, blocking the calling thread, each within [caseTimeout]; see [run]. */
    fun check(caseTimeout: Duration, executorFor: (baseUrl: String) -> RequestExecutor): Report =
        runBlocking { run(caseTimeout, executorFor) }

    /**
     * Runs every case, blocking the calling thread, each within [caseTimeout];
     * the overload Java calls, which cannot name Kotlin's [Duration].
     */
    @JvmStatic
    fun check(caseTimeout: java.time.Duration, executorFor: (baseUrl: String) -> RequestExecutor): Report =
        check(caseTimeout.toKotlinDuration(), executorFor)

    /** Runs every case, each within [DEFAULT_CASE_TIMEOUT]; see the overload taking a budget. */
    suspend fun run(executorFor: (baseUrl: String) -> RequestExecutor): Report = run(DEFAULT_CASE_TIMEOUT, executorFor)

    /**
     * Runs every case, each within [caseTimeout] (positive), whose backoff
     * any retries of the executor's own spend. [executorFor] is called twice:
     * once for the suite's server, and once for the cancellation case's stall
     * listener, an origin of its own (127.0.0.1 on another port).
     */
    suspend fun run(caseTimeout: Duration, executorFor: (baseUrl: String) -> RequestExecutor): Report {
        require(caseTimeout.isPositive()) { "caseTimeout must be positive, not $caseTimeout" }
        val server = Loopback()
        try {
            val executor = executorFor(server.baseUrl)
            val steps = listOf<Pair<String, suspend () -> String>>(
                "sends-as-given" to { sendsAsGiven(executor, server) },
                "statuses-pass-through" to { statusesPassThrough(executor, server) },
                "non-idempotent-once" to { nonIdempotentOnce(executor, server) },
                "write-redirect-not-followed" to { writeRedirectNotFollowed(executor, server) },
                "cache-miss" to { cacheMiss(executor, server) },
                "revalidation" to { revalidation(executor, server) },
                "error-keeps-stored" to { errorKeepsStored(executor, server) },
                "redirected-read-whole" to { redirectedReadWhole(executor, server) },
                "streaming-body" to { streamingBody(executor, server) },
                // Its stall is served on an origin of its own (see Loopback),
                // so it gets an executor built for that origin.
                "cancellation" to { cancellation(executorFor(server.stallUrl), server) },
                "page-walk-tag" to { pageWalkTag(executor, server) },
                "page-walk-staging" to { pageWalkStaging(executor, server) },
                "read-your-writes" to { readYourWrites(executor, server) },
                "fresh-after-store" to { freshAfterStore(executor, server) },
                "late-304" to { late304(executor, server) },
                "errors-pass-through" to { errorsPassThrough(server) },
            )
            return Report(steps.map { (name, case) -> runCase(name, caseTimeout, case) })
        } finally {
            server.stop()
        }
    }

    /** page-walk-tag's resource: 200 with an ETag of its version, 304 to that ETag. */
    private const val WALK_TAG_PATH = "/walk/tag"

    /** page-walk-staging's resource: a new body and ETag on every fetch that reaches the server. */
    private const val WALK_STAGED_PATH = "/walk/staged"

    /** fresh-after-store's resource, read by no other case. */
    private const val FA_PATH = "/fresh-after-store/resource.json"

    /** The token fresh-after-store's reads carry, and the one its step-4 200 answers with. */
    private const val FA_SENT_TOKEN = "v1.conformance-fresh-after-store-read"
    private const val FA_TOKEN = "v1.conformance-fresh-after-store"

    /** fresh-after-store's ETag for [version]. */
    private fun faEtag(version: Int): String = "\"fresh-after-store-$version\""

    private val FA_VERSION = Regex(""""version"\s*:\s*(\d+)""")

    /** late-304's resources: one read outside any walk, one as a begun walk's page. */
    private const val LATE_PLAIN_PATH = "/late-304/plain.json"
    private const val LATE_WALK_PATH = "/late-304/walk.json"

    /** How long late-304 waits for a read to reach the server or come back before it stops waiting. */
    private const val LATE_WAIT_MILLIS = 5_000L

    /** late-304's ETag for [version]. */
    private fun lateEtag(version: Int): String = "\"late-304-$version\""

    private val LATE_FETCHED = Regex(""""fetched"\s*:\s*(\d+)""")

    /** The path a client's projects.list reads (with or without the .json suffix). */
    private fun isProjectsList(path: String): Boolean = path.removeSuffix(".json") == "/1/projects"

    private class Failure(message: String) : Exception(message)

    private fun describe(thrown: Throwable?): String = when (thrown) {
        null -> "success"
        is BasecampException -> thrown.code
        else -> thrown::class.simpleName ?: "an exception"
    }

    private fun expect(condition: Boolean, message: () -> String) {
        if (!condition) throw Failure(message())
    }

    private suspend fun runCase(name: String, caseTimeout: Duration, case: suspend () -> String): CaseResult {
        // withTimeout cancels a case that suspends; one held up in a blocking
        // call returns or throws late instead, and fails by the clock too.
        val started = TimeSource.Monotonic.markNow()
        val result =
            try {
                CaseResult(name, true, withTimeout(caseTimeout) { case() })
            } catch (e: Failure) {
                CaseResult(name, false, e.message ?: "failed")
            } catch (e: TimeoutCancellationException) {
                return CaseResult(name, false, "did not finish within $caseTimeout")
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                CaseResult(name, false, "threw ${e::class.simpleName}: ${e.message}")
            }
        return when {
            started.elapsedNow() <= caseTimeout -> result
            result.passed -> CaseResult(name, false, "did not finish within $caseTimeout")
            else -> CaseResult(name, false, "did not finish within $caseTimeout; then ${result.detail}")
        }
    }

    private fun request(
        server: Loopback,
        method: HttpMethod,
        path: String,
        headers: Headers = Headers.Empty,
        body: RequestBody? = null,
        idempotent: Boolean = method == HttpMethod.Get,
        options: RequestOptions = RequestOptions.Default,
    ) = ExecutorRequest(
        operation = OperationInfo("Conformance", "Conformance", "conformance", !idempotent),
        method = method,
        url = (if (path == "/stall") server.stallUrl else server.baseUrl) + path,
        headers = headers,
        body = body,
        idempotent = idempotent,
        requestOptions = options,
        // As the SDK builds one: a request that is not idempotent is sent
        // once, so an executor honouring the policy as given sends it once.
        retryPolicy = if (idempotent) RetryPolicy.OPERATION_DEFAULT else RetryPolicy.NONE,
    )

    private suspend fun sendsAsGiven(executor: RequestExecutor, server: Loopback): String {
        val payload = """{"name":"conformance"}""".encodeToByteArray()
        val response = executor.execute(
            request(
                server,
                HttpMethod.Post,
                "/sends?a=1&b=two%20words",
                Headers.build {
                    append("User-Agent", "basecamp-sdk-executor-conformance")
                    append("Accept", "application/json")
                    append("Content-Type", "application/json")
                    append("X-Conformance", "as-given")
                },
                RequestBody.bytes(payload, "application/json"),
            ),
        )
        val seen = server.last("/sends") ?: throw Failure("the server saw no request")
        expect(response.status == 200) { "expected 200, got ${response.status}" }
        expect(seen.method == "POST") { "method: expected POST, got ${seen.method}" }
        expect(seen.query == "a=1&b=two%20words") { "query: expected a=1&b=two%20words, got ${seen.query}" }
        expect(seen.header("X-Conformance") == "as-given") { "X-Conformance: got ${seen.header("X-Conformance")}" }
        expect(seen.header("Accept") == "application/json") { "Accept: got ${seen.header("Accept")}" }
        expect(seen.header("Content-Type") == "application/json") {
            "Content-Type: got ${seen.header("Content-Type")}"
        }
        // The executor may replace User-Agent with the app's own (ideally with
        // the SDK's token appended), but never add a second: a product list
        // carries no comma outside a comment, so one is a joined second value.
        val ua = seen.header("User-Agent")
        expect(ua != null && ',' !in ua.replace(Regex("\\([^)]*\\)"), "")) {
            "User-Agent: got $ua; set it (the SDK's or your own), never append a second"
        }
        // Once each: a second value fails whether it arrives on its own line
        // or joined onto the first (most client stacks join repeated values
        // with a comma, which the value checks above catch).
        for (name in listOf("User-Agent", "Accept", "Content-Type")) {
            val count = seen.count(name)
            expect(count == 1) { "$name arrived $count times; the request's headers are the complete set, set not appended" }
        }
        expect(response.body.decodeToString() == SENDS_REPLY) {
            "the response body did not come back as the server sent it: got ${response.body.size} bytes"
        }
        expect(response.headers["X-Conformance-Reply"] == "as-given") {
            "the response headers did not come back as the server sent them"
        }
        expect(seen.body.contentEquals(payload)) { "body: expected ${payload.size} bytes as given, got ${seen.body.size}" }
        expect(server.count("/sends") == 1) { "sent ${server.count("/sends")} times" }
        return "POST with query, headers and body arrived as given"
    }

    private suspend fun statusesPassThrough(executor: RequestExecutor, server: Loopback): String {
        // Sent as not idempotent, so a retrying stack hands back the first answer.
        for (code in listOf(304, 401, 403, 404, 422, 429, 500, 503)) {
            val response = try {
                executor.execute(request(server, HttpMethod.Get, "/status/$code", idempotent = false))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                throw Failure("a $code was thrown as ${e::class.simpleName} instead of returned")
            }
            expect(response.status == code) { "expected $code, got ${response.status}" }
            if (code != 304) {
                expect(response.body.decodeToString() == "status $code") { "the $code's body did not pass through" }
            }
            expect(response.headers["X-Conformance-Status"] == "$code") { "the $code's headers did not pass through" }
            if (code == 429) {
                expect(response.headers["Retry-After"] == "1") { "the 429's Retry-After did not pass through" }
            }
        }
        val mapped = listOf(
            304 to BasecampException.CODE_API,
            401 to BasecampException.CODE_AUTH,
            403 to BasecampException.CODE_FORBIDDEN,
            404 to BasecampException.CODE_NOT_FOUND,
            422 to BasecampException.CODE_VALIDATION,
            429 to BasecampException.CODE_RATE_LIMIT,
            500 to BasecampException.CODE_API,
        )
        for ((code, expected) in mapped) {
            val (thrown, _) = readThroughClient(executor, server, RequestOptions.Default.withHeader(ANSWER_HEADER, "$code"))
            expect(thrown is BasecampException && thrown.code == expected) {
                "a client on the executor mapped a $code to ${describe(thrown)}, not $expected"
            }
            if (code == 429) {
                val after = (thrown as? BasecampException.RateLimit)?.retryAfterSeconds
                expect(after == 1) { "a client on the executor read the 429's Retry-After as $after, not 1" }
            }
        }
        return "304, 401, 403, 404, 422, 429, 500 and 503 returned with status, headers and body, and mapped by a client"
    }

    private suspend fun nonIdempotentOnce(executor: RequestExecutor, server: Loopback): String {
        val response = try {
            executor.execute(
                request(
                    server,
                    HttpMethod.Post,
                    "/unavailable",
                    Headers.build { append("Content-Type", "application/json") },
                    RequestBody.bytes("{}".encodeToByteArray(), "application/json"),
                ),
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            null
        }
        val sent = server.count("/unavailable")
        expect(sent == 1) { "a non-idempotent POST answered 503 was sent $sent times" }
        // The server answered, so the executor returns the answer: a 503 is a
        // response, never a thrown failure (SPEC §13 outcomes).
        expect(response != null && response.status == 503) {
            if (response == null) "a POST answered 503 threw instead of returning the 503" else "expected the 503, got ${response.status}"
        }
        val (thrown, executes) = readThroughClient(executor, server, RequestOptions.Default.withHeader(ANSWER_HEADER, "503"))
        expect(executes == 1) { "a client on the executor executed an idempotent 503 read $executes times" }
        expect(thrown is BasecampException && thrown.code == BasecampException.CODE_API) {
            "a client on the executor mapped a 503 to ${describe(thrown)}"
        }
        return "sent once; a client on the executor executes once"
    }

    /**
     * A write answered by a same-origin redirect, direct (a PUT answered 302,
     * a POST answered 307) and through a client (a project update answered
     * 302). The executor returns the 3xx (or throws the SDK's own api_error
     * carrying it, a wrapped [com.basecamp.sdk.DefaultExecutor]'s verdict) and
     * sends nothing to its Location (SPEC §13 "Request Executor" rule 4,
     * "Redirect Handling"): a followed
     * write is a different write (bc3 302s a recurring entry's PUT to its
     * occurrence) or a bodiless GET whose 200 reads as the write's success.
     * Any request at the Location counts, whatever its method.
     */
    private suspend fun writeRedirectNotFollowed(executor: RequestExecutor, server: Loopback): String {
        val failures = mutableListOf<String>()
        for ((method, path, status) in listOf(
            Triple(HttpMethod.Put, REDIRECTED_PUT_PATH, 302),
            Triple(HttpMethod.Post, REDIRECTED_POST_PATH, 307),
        )) {
            val name = method.value
            val idempotent = method == HttpMethod.Put
            val before = server.count(LANDED_PATH)
            val request = ExecutorRequest(
                operation = OperationInfo("Conformance", "Redirected$name", "conformance", isMutation = true),
                method = method,
                url = server.baseUrl + path,
                headers = Headers.build {
                    append("User-Agent", "basecamp-sdk-executor-conformance")
                    append("Accept", "application/json")
                    append("Content-Type", "application/json")
                },
                body = RequestBody.bytes("""{"name":"redirected"}""".encodeToByteArray(), "application/json"),
                idempotent = idempotent,
                requestOptions = RequestOptions.Default,
                retryPolicy = if (idempotent) RetryPolicy.OPERATION_DEFAULT else RetryPolicy.NONE,
            )
            try {
                val response = executor.execute(request)
                if (response.status != status) {
                    failures += "$name answered $status: executor returned ${response.status}, not the $status"
                }
            } catch (e: CancellationException) {
                throw e
            } catch (e: BasecampException) {
                // The SDK's own verdict on the 3xx (a wrapped default stack
                // refuses a write's redirect this way): as good as returning it.
                if (e.code != BasecampException.CODE_API || e.httpStatus != status) {
                    failures += "$name answered $status: executor threw ${e.code} (HTTP ${e.httpStatus ?: "none"}) " +
                        "instead of returning the $status"
                }
            } catch (e: Exception) {
                failures += "$name answered $status: executor threw ${e::class.simpleName} (${e.message}) instead of returning the $status"
            }
            val sent = server.count(path)
            if (sent != 1) failures += "$name answered $status reached the server $sent times, not once"
            val followed = server.count(LANDED_PATH) - before
            if (followed != 0) {
                failures += "$name answered $status was followed: $followed request(s) reached its Location; " +
                    "a write's redirect is returned, never followed"
            }
        }

        val counted = Counted(executor)
        val client = clientOn(counted, server)
        try {
            val before = server.count(LANDED_PATH)
            val sentBefore = server.countWhere { REDIRECTED_UPDATE_PATH.matches(it) }
            try {
                client.forAccount("$WRITE_REDIRECT_ACCOUNT").projects
                    .update(WRITE_REDIRECT_ACCOUNT, UpdateProjectBody(name = "redirected"))
                failures += "client: a project update answered 302 succeeded"
            } catch (e: CancellationException) {
                throw e
            } catch (e: BasecampException) {
                if (e.code != BasecampException.CODE_API || e.httpStatus != 302) {
                    failures += "client: a project update answered 302 surfaced as ${e.code} (HTTP ${e.httpStatus}), not api_error 302"
                }
            } catch (e: Exception) {
                failures += "client: a project update answered 302 threw ${e::class.simpleName} (${e.message}), not api_error 302"
            }
            val executes = counted.executes.get()
            if (executes != 1) failures += "client: $executes executes for one update, not 1"
            val sent = server.countWhere { REDIRECTED_UPDATE_PATH.matches(it) } - sentBefore
            if (sent != 1) failures += "client: the update reached the server $sent times, not once"
            val followed = server.count(LANDED_PATH) - before
            if (followed != 0) {
                failures += "client: the update's 302 was followed: $followed request(s) reached its Location"
            }
        } finally {
            client.close()
        }
        expect(failures.isEmpty()) { failures.joinToString("; ") }
        return "a PUT's 302 and a POST's 307 came back unfollowed; a client's update answered 302 surfaced api_error 302"
    }

    private suspend fun cacheMiss(executor: RequestExecutor, server: Loopback): String {
        val cachedBefore = server.arrivals()
        val outcome = try {
            val response = executor.execute(
                request(
                    server,
                    HttpMethod.Get,
                    "/cached",
                    Headers.build {
                        append("Accept", "application/json")
                        append("Cache-Control", "only-if-cached")
                    },
                    options = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly),
                ),
            )
            expect(response.status == 504) { "an only-if-cached miss returned ${response.status}, not 504" }
            "returned the 504"
        } catch (e: ExecutorException.CacheMiss) {
            "threw ExecutorException.CacheMiss"
        } catch (e: Failure) {
            throw e
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            throw Failure("an only-if-cached miss threw ${e::class.simpleName}, not ExecutorException.CacheMiss")
        }
        val sent = server.count("/cached")
        expect(sent <= 1) { "an only-if-cached miss was sent $sent times" }
        // Sending is allowed, sending it as a plain read is not: the origin
        // would serve the whole resource for the executor to throw away.
        expect(server.arrivalsSince(cachedBefore).filter { it.first == "/cached" }.all { it.second.cacheOnly() }) {
            "/cached reached the server without only-if-cached"
        }
        val readsBefore = server.countWhere(::isProjectsList)
        val arrivedBefore = server.arrivals()
        val (thrown, executes) = readThroughClient(
            executor,
            server,
            RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly),
        )
        expect(thrown is BasecampException && thrown.code == BasecampException.CODE_CACHE_MISS) {
            "a client on the executor surfaced a cache-only miss as ${describe(thrown)}, not cache_miss"
        }
        expect(executes == 1) { "a client on the executor executed a cache-only miss $executes times" }
        val reads = server.countWhere(::isProjectsList) - readsBefore
        expect(reads <= 1) { "a client on the executor's cache-only miss reached the server $reads times" }
        val plain = server.arrivalsSince(arrivedBefore).firstOrNull { isProjectsList(it.first) && !it.second.cacheOnly() }
        expect(plain == null) { "${plain?.first} reached the server without only-if-cached" }
        return "$outcome; a client on the executor surfaces cache_miss"
    }

    /**
     * A resource answered 200 with an ETag, and 304 to a GET carrying that
     * validator, read twice through a client on the executor: both reads
     * succeed with the body. An executor that sends validators resolves the
     * 304 from its own store; one that hands back the raw 304 fails, since the
     * client maps it to api_error (SPEC §13).
     *
     * Then a second resource, executed twice directly (SPEC §13 "Revalidated
     * responses"): a response carrying [ExecutorResponse.notModified] must be
     * the stored 200 the origin confirmed with a 304 during that very execute.
     * The flag is never required; set on a fresh or cache-only answer, it would
     * hide a change from [BasecampClient.observe].
     */
    private suspend fun revalidation(executor: RequestExecutor, server: Loopback): String {
        val client = clientOn(Counted(executor), server)
        try {
            for (read in 1..2) {
                val project = try {
                    client.forAccount("1").projects.get(7)
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    throw Failure("read $read failed: ${e::class.simpleName}: ${e.message}")
                }
                expect(project.name == "Revalidated") { "read $read: got ${project.name}" }
            }
        } finally {
            client.close()
        }
        val validated = server.lastWhere { REVALIDATED_PATH.matches(it) }?.header("If-None-Match") != null
        var flagged = 0
        for (execute in 1..2) {
            val before = server.count(PROBED_PATH)
            val response = executor.execute(
                request(server, HttpMethod.Get, PROBED_PATH, Headers.build { append("Accept", "application/json") }),
            )
            if (!response.notModified) continue
            val sent = server.count(PROBED_PATH) - before
            expect(sent >= 1) {
                "probe $execute: notModified was set, but the server saw no request during that execute"
            }
            val validator = server.last(PROBED_PATH)?.header("If-None-Match")
            expect(validator != null && PROBED_ETAG in validator) {
                "probe $execute: notModified was set, but the last request carried If-None-Match $validator, " +
                    "not the resource's ETag $PROBED_ETAG"
            }
            expect(response.status == 200 && response.body.decodeToString() == PROBED_PROJECT) {
                "probe $execute: notModified was set on a ${response.status} that is not the stored 200 with its body"
            }
            flagged++
        }
        return "both reads returned the body" + (if (validated) " (the executor revalidated)" else "") +
            if (flagged > 0) "; $flagged direct probe(s) flagged notModified, each a 304-confirmed 200" else ""
    }

    /** What a cache-only read through a client came back with. */
    private sealed class CachedRead {
        /** [exact]: the body the executor returned is, byte for byte, the one the server sent. */
        class Hit(val name: String, val exact: Boolean) : CachedRead()
        object Miss : CachedRead()
        class Other(val what: String) : CachedRead()
    }

    private suspend fun cachedRead(projects: ProjectsApi, returned: AtomicReference<ByteArray?>): CachedRead = try {
        returned.set(null)
        val project = projects.get(STORED_PROJECT_ID, RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly))
        CachedRead.Hit(project.name, returned.get()?.contentEquals(STORED_PROJECT.encodeToByteArray()) == true)
    } catch (e: CancellationException) {
        throw e
    } catch (e: BasecampException) {
        if (e.code == BasecampException.CODE_CACHE_MISS) {
            CachedRead.Miss
        } else {
            CachedRead.Other("surfaced ${e.code} (HTTP ${e.httpStatus ?: "none"})")
        }
    } catch (e: Exception) {
        CachedRead.Other("threw ${e::class.simpleName} (${e.message})")
    }

    /**
     * A read stored, then the same read answered 503 (then 500), through a
     * client, as `observe` reads: networkOnly to fetch, cacheOnly to read
     * what is stored. The 5xx surfaces as api_error and leaves the stored copy
     * alone (SPEC §13 "Request Executor" rule 3): an executor that answered
     * the cache-only read before the 5xx answers it the same after, not with
     * the error and not with a miss. One that stores nothing (a cache-only
     * miss after the first read) must still miss after the 5xx, not serve the
     * error it stored.
     */
    private suspend fun errorKeepsStored(executor: RequestExecutor, server: Loopback): String {
        val failures = mutableListOf<String>()
        // The body the executor returned for the stored resource, last: a hit
        // must be the stored copy whole, not only a project of the same name.
        val returned = AtomicReference<ByteArray?>(null)
        val recording = RequestExecutor { request ->
            executor.execute(request).also {
                if (STORED_PATH.matches(java.net.URI(request.url).path)) returned.set(it.body)
            }
        }
        val client = clientOn(recording, server)
        val networkOnly = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.NetworkOnly)
        var stores = false
        try {
            val projects = client.forAccount("1").projects
            try {
                val project = projects.get(STORED_PROJECT_ID, networkOnly)
                if (project.name != STORED_NAME) failures += "the first read came back as ${project.name}"
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                throw Failure("the first read failed: ${e::class.simpleName}: ${e.message}")
            }
            stores = when (val read = cachedRead(projects, returned)) {
                is CachedRead.Hit -> {
                    if (read.name != STORED_NAME) {
                        failures += "the cache-only read after the first read came back as ${read.name}"
                    } else if (!read.exact) {
                        failures += "the cache-only read after the first read came back with a body other than the one the server sent"
                    }
                    true
                }
                CachedRead.Miss -> false
                is CachedRead.Other -> throw Failure(
                    (failures + "the cache-only read after the first read ${read.what}, not the stored copy or cache_miss")
                        .joinToString("; "),
                )
            }
            for (status in FAILING_STATUSES) {
                server.failingStatus = status
                try {
                    projects.get(STORED_PROJECT_ID, networkOnly)
                    failures += "$status: the read answered $status succeeded"
                } catch (e: CancellationException) {
                    throw e
                } catch (e: BasecampException) {
                    if (e.code != BasecampException.CODE_API || e.httpStatus != status) {
                        failures += "$status: the read surfaced ${e.code} (HTTP ${e.httpStatus ?: "none"}), not api_error $status"
                    }
                } catch (e: Exception) {
                    failures += "$status: the read threw ${e::class.simpleName} (${e.message}), not api_error $status"
                }
                when (val read = cachedRead(projects, returned)) {
                    is CachedRead.Hit -> if (!stores || read.name != STORED_NAME) {
                        failures += "$status: the cache-only read after it came back as ${read.name}, not the stored copy"
                    } else if (!read.exact) {
                        failures += "$status: the cache-only read after it came back with a body other than the stored one"
                    }
                    CachedRead.Miss -> if (stores) {
                        failures += "$status: the cache-only read after it missed: the $status removed the stored copy, " +
                            "which a 5xx leaves alone"
                    }
                    is CachedRead.Other ->
                        failures += "$status: the cache-only read after it ${read.what}: the $status replaced the stored copy"
                }
            }
        } finally {
            server.failingStatus = null
            client.close()
        }
        expect(failures.isEmpty()) { failures.joinToString("; ") }
        return if (stores) {
            "the stored copy answered every cache-only read, before and after the 503 and the 500"
        } else {
            "nothing stored: every cache-only read missed, before and after the 503 and the 500"
        }
    }

    /**
     * A download's hop 1 (SPEC §14) as the SDK sends it (a GET carrying only
     * User-Agent, default policy, the download's operation and retry policy),
     * answered with a long-lived 302 and no body to a file on the same origin,
     * executed three times, so an executor that stores the first answer
     * serves the later ones from its store. Each answer is the redirect itself
     * (the SDK reads its Location and fetches the file) or the file (the
     * executor followed it). A 2xx with any other body is what the SDK hands
     * the caller as the file: an executor that keeps the redirect's empty
     * body under the download's URL as a 2xx serves an empty file.
     */
    private suspend fun redirectedReadWhole(executor: RequestExecutor, server: Loopback): String {
        val failures = mutableListOf<String>()
        // Built exactly as AccountClient.downloadURL hands hop 1 to an app
        // executor: the same operation, the same builder (User-Agent alone,
        // default options), and the download's own retry policy.
        val operation = OperationInfo("Account", BasecampHttpClient.DOWNLOAD_OPERATION, "download", isMutation = false)
        val client = clientOn(executor, server)
        val request = try {
            client.httpClient.buildExecutorRequest(
                operation, operation.operation, HttpMethod.Get, server.baseUrl + DOWNLOAD_PATH, null, RequestOptions.Default,
                descriptiveHeaders = false,
                retryPolicy = downloadRetryPolicy(client.config),
            )
        } finally {
            client.close()
        }
        val answers = mutableListOf<Int>()
        for (read in 1..3) {
            val label = "read $read"
            val response = try {
                executor.execute(request)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                failures += "$label: execute threw ${e::class.simpleName} (${e.message})"
                continue
            }
            answers += response.status
            when (response.status) {
                in 300..399 -> {
                    // The redirect as the server sent it: a 302 whose Location,
                    // resolved against hop 1's URL, is the file on this origin,
                    // its signed query included.
                    val location = response.headers["Location"].orEmpty()
                    val resolved = runCatching { java.net.URI(request.url).resolve(location) }.getOrNull()
                    // The whole URL as a string: scheme, userinfo, host, port,
                    // escaped path and query (an added userinfo fails too).
                    val file = "${server.baseUrl}$DOWNLOAD_FILE_PATH?$DOWNLOAD_FILE_QUERY"
                    val sameFile = location.isNotEmpty() && resolved?.toString() == file
                    if (response.status != 302 || !sameFile) {
                        failures += "$label: returned ${response.status} with Location ${location.ifEmpty { "missing" }}, " +
                            "not the redirect the server sent"
                    }
                }
                in 200..299 -> if (!response.body.contentEquals(DOWNLOAD_FILE)) {
                    failures += "$label: returned ${response.status} with ${response.body.size} bytes that are not the file; " +
                        "a redirect's empty body kept as a ${response.status} is handed to the caller as the file"
                }
                else -> failures += "$label: returned ${response.status}, not the redirect or the file"
            }
        }
        expect(failures.isEmpty()) { failures.joinToString("; ") }
        return "three reads came back as the redirect or the file (${answers.joinToString(", ")})"
    }

    private suspend fun streamingBody(executor: RequestExecutor, server: Loopback): String {
        val bytes = ByteArray(STREAM_BYTES) { (it % 251).toByte() }
        val opens = AtomicInteger()
        val lastSent = AtomicLong(-1)
        val body = RequestBody.stream(
            "application/octet-stream",
            length = bytes.size.toLong(),
            onProgress = { sent, _ -> lastSent.set(sent) },
        ) {
            opens.incrementAndGet()
            ByteReadChannel(bytes)
        }
        val response = executor.execute(
            request(
                server,
                HttpMethod.Post,
                "/upload",
                Headers.build { append("Content-Type", "application/octet-stream") },
                body,
            ),
        )
        val seen = server.last("/upload") ?: throw Failure("the server saw no request")
        expect(response.status == 200) { "expected 200, got ${response.status}" }
        expect(opens.get() >= 1) { "the stream was never opened" }
        expect(seen.body.contentEquals(bytes)) { "expected ${bytes.size} bytes as streamed, got ${seen.body.size}" }
        val uploads = server.count("/upload")
        expect(uploads == 1) { "the upload reached the server $uploads times, not once" }
        if (executor.supportsUploadProgress) {
            expect(lastSent.get() == bytes.size.toLong()) { "the last progress report said ${lastSent.get()} bytes sent, not ${bytes.size}" }
            return "${bytes.size} bytes arrived whole, progress reported to the end"
        }
        return "${bytes.size} bytes arrived whole (progress not declared, not checked)"
    }

    private suspend fun cancellation(executor: RequestExecutor, server: Loopback): String = coroutineScope {
        // How execute itself ended: a Deferred cancelled before it started its
        // body reads as cancelled whatever the executor does, so the outcome
        // is recorded inside the call.
        val outcome = AtomicReference<String>("still running")
        val call = async {
            try {
                executor.execute(request(server, HttpMethod.Get, "/stall"))
                outcome.set("returned a response")
            } catch (e: CancellationException) {
                outcome.set("cancelled")
                throw e
            } catch (e: Throwable) {
                outcome.set("threw ${e::class.simpleName}")
            }
        }
        // The stall is released only after the verdict, pass or fail, so an
        // executor whose send outlives the caller can finish and nothing leaks:
        // a send that arrives only after the arrival wait gave up included.
        try {
            // OrNull: the probe's own waits end in its verdict, while the
            // case's budget, should it run out first, reaches runCase as such.
            if (withTimeoutOrNull(5_000) { server.stalls.first { it.arrived > 0 } } == null) {
                call.cancel()
                throw Failure("the stalled request never reached the server")
            }
            call.cancel()
            if (withTimeoutOrNull(5_000) { call.join() } == null) {
                throw Failure("execute did not end within 5s of cancellation")
            }
            expect(outcome.get() == "cancelled") {
                "execute ${outcome.get()} instead of ending with the cancellation"
            }
            // Ending the caller is not enough: a send left running detached
            // still holds a connection and still reaches the app's handlers.
            // The stall server watches each held connection by reading it, and
            // has written nothing, so only the client can have closed it. Every
            // one that arrived must close: an executor that sent the request
            // twice and cancelled one send leaves the other running.
            val closed = withTimeoutOrNull(PROBE_MILLIS) { server.stalls.first { it.closed == it.arrived } } != null
            expect(closed) {
                val stalls = server.stalls.value
                "cancelling the call left the request open at the server (${stalls.closed} of ${stalls.arrived} held exchanges closed)"
            }
        } finally {
            server.releaseStall()
        }
        "ended with cancellation; the server saw the request closed"
    }

    /** A cache-only read of a page-walk case's resource: a hit, with its body and tag, or a miss. */
    private sealed class WalkRead {
        class Hit(val body: String, val tag: String?, val headers: Headers = Headers.Empty) : WalkRead()
        object Miss : WalkRead()
    }

    private suspend fun walkRead(executor: RequestExecutor, server: Loopback, path: String, label: String): WalkRead {
        val response = try {
            executor.execute(
                request(
                    server, HttpMethod.Get, path,
                    Headers.build {
                        append("Accept", "application/json")
                        append("Cache-Control", "only-if-cached")
                    },
                    options = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly),
                ),
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: ExecutorException.CacheMiss) {
            return WalkRead.Miss
        } catch (e: BasecampException) {
            if (e.code == BasecampException.CODE_CACHE_MISS) return WalkRead.Miss
            throw Failure("$label: the cache-only read threw ${e.code}")
        }
        return when (response.status) {
            504 -> WalkRead.Miss
            in 200..299 -> WalkRead.Hit(response.body.decodeToString(), response.walkTag?.takeIf { it.isNotEmpty() }, response.headers)
            else -> throw Failure("$label: the cache-only read returned ${response.status}, not a stored answer or a miss")
        }
    }

    /** A networked GET of [path], as a page walk's page when [walk] is given; its status. */
    private suspend fun walkFetch(executor: RequestExecutor, server: Loopback, path: String, walk: PageWalk?, label: String): Int {
        var options = RequestOptions.with(CachePolicy.Key, CachePolicy.NetworkOnly)
        if (walk != null) options = options.with(PageWalk.Key, walk)
        val response = try {
            executor.execute(
                request(
                    server, HttpMethod.Get, path,
                    Headers.build {
                        append("Accept", "application/json")
                        append("Cache-Control", "no-cache")
                    },
                    options = options,
                ),
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            throw Failure("$label: the read threw ${e::class.simpleName} (${e.message})")
        }
        return response.status
    }

    private fun walkId(name: String): String = "conformance-$name-${java.util.UUID.randomUUID()}"

    /**
     * SPEC §13 "Page walks", tags: a store keeps the tag of the request that
     * last stored or refreshed an entry. A 200 under walk A, a bare 304 under
     * walk B, then a 200 from a request carrying no walk, each followed by a
     * cache-only read: no tag passes at every step (a store that keeps none is
     * correct); a tag must be A's, then B's, then absent.
     */
    private suspend fun pageWalkTag(executor: RequestExecutor, server: Loopback): String {
        val a = PageWalk(walkId("a"), 1)
        val b = PageWalk(walkId("b"), 1)
        val failures = mutableListOf<String>()
        val answers = mutableListOf<String?>()
        suspend fun step(label: String, walk: PageWalk?, expected: PageWalk?) {
            val status = walkFetch(executor, server, WALK_TAG_PATH, walk, label)
            if (status !in 200..299 && status != 304) throw Failure("$label: the read returned $status")
            when (val read = walkRead(executor, server, WALK_TAG_PATH, label)) {
                WalkRead.Miss -> {}
                is WalkRead.Hit -> {
                    answers += read.tag
                    if (read.tag != null && read.tag != expected?.tag) {
                        failures += "$label: the cache-only read returned walk tag ${read.tag}, not " +
                            (expected?.tag ?: "none")
                    }
                }
            }
        }
        server.walkTagVersion.set(1)
        step("a 200 under walk A", a, a)
        // Same ETag: an executor that sends it gets a bare 304, which retags.
        step("a 304 under walk B", b, b)
        server.walkTagVersion.set(2)
        step("a 200 under no walk", null, null)
        expect(failures.isEmpty()) { failures.joinToString("; ") }
        val tagged = answers.count { it != null }
        return when {
            tagged > 0 -> "every walk tag returned was the last storing request's ($tagged of ${answers.size} stored answers tagged)"
            answers.isNotEmpty() -> "the stored answers carried no walk tag (keeps no tags)"
            else -> "every cache-only read missed (keeps no tags)"
        }
    }

    /**
     * SPEC §13 "Page walks", staging, for an executor that implements
     * [PageWalkStaging]; one that doesn't passes. The resource changes on
     * every fetch, so each read shows which fetch it was stored by.
     */
    private suspend fun pageWalkStaging(executor: RequestExecutor, server: Loopback): String {
        val staging = executor as? PageWalkStaging ?: return "does not stage (not PageWalkStaging)"
        val path = WALK_STAGED_PATH
        suspend fun fetch(label: String, walk: PageWalk?) {
            val status = walkFetch(executor, server, path, walk, label)
            if (status !in 200..299) throw Failure("$label: the read returned $status, not the 200 the server sent")
        }
        suspend fun read(label: String) = walkRead(executor, server, path, label)
        suspend fun expectHit(label: String, n: Int, tag: String?) {
            val body = """{"n":$n}"""
            when (val r = read(label)) {
                WalkRead.Miss -> throw Failure("$label: the cache-only read missed, not the body of fetch $n")
                is WalkRead.Hit -> {
                    expect(r.body == body) { "$label: the cache-only read returned ${r.body}, not $body" }
                    if (tag != null && r.tag != null) expect(r.tag == tag) { "$label: the cache-only read returned walk tag ${r.tag}, not $tag" }
                }
            }
        }
        val start = server.walkStagedFetches.get()
        fun n(k: Int) = start + k

        fetch("the first, unwalked read", null)
        if (read("the first, unwalked read") == WalkRead.Miss) {
            return "stages, but stored nothing for an unwalked read; not checked"
        }
        expectHit("the first, unwalked read", n(1), null)

        val w1 = walkId("held")
        staging.beginWalk(w1)
        fetch("a begun walk", PageWalk(w1, 1))
        expectHit("a begun walk's 200 before it finishes", n(1), null)
        staging.finishWalk(w1, commit = false)
        expectHit("an abandoned walk", n(1), null)

        val w2 = walkId("committed")
        staging.beginWalk(w2)
        fetch("a committed walk", PageWalk(w2, 1))
        staging.finishWalk(w2, commit = true)
        expectHit("a committed walk", n(3), PageWalk(w2, 1).tag)

        val earlier = walkId("earlier")
        val later = walkId("later")
        staging.beginWalk(earlier)
        staging.beginWalk(later)
        fetch("the earlier-begun of two walks", PageWalk(earlier, 1))
        fetch("the later-begun of two walks", PageWalk(later, 1))
        staging.finishWalk(later, commit = true)
        staging.finishWalk(earlier, commit = true)
        expectHit("two overlapping walks committed later-begun first", n(5), PageWalk(later, 1).tag)

        val removed = walkId("removed")
        staging.beginWalk(removed)
        var removes = false
        try {
            fetch("a walk before a 404", PageWalk(removed, 1))
            server.walkStagedGone = true
            val status = walkFetch(executor, server, path, null, "a 404")
            if (status != 404) throw Failure("a 404: the read returned $status, not the 404 the server sent")
            server.walkStagedGone = false
            removes = read("after a 404") == WalkRead.Miss
        } finally {
            server.walkStagedGone = false
            staging.finishWalk(removed, commit = true)
        }
        if (removes) {
            expect(read("a walk that stored the entry before its 404, committed") == WalkRead.Miss) {
                "a walk that stored the entry before its 404 brought it back when it committed"
            }
        }
        return "held a begun walk unseen, dropped an abandoned one, kept the later-begun of two" +
            if (removes) ", and kept a 404's removal through a commit" else " (the 404 removed nothing; not checked)"
    }

    /**
     * A GET carrying `Fresh-After` goes to the origin, revalidates and is
     * stored, and no freshness claim is stored (SPEC §13 "Cache Policy and
     * Reactive Reads", "Reads that carry `Fresh-After`"). Six direct executes
     * of [FA_PATH]; see the case list for each one's rule. An executor with no
     * store passes by missing in (3) and (5).
     */
    private suspend fun freshAfterStore(executor: RequestExecutor, server: Loopback): String {
        server.faVersion.set(1)
        server.faClaims = false
        val label3 = "(3) a cache-only read"
        val label5 = "(5) a cache-only read after (4)"
        fun claims(headers: Headers): List<String> = listOf("Freshness", "Fresh-After").filter { headers[it] != null }
        fun versionOf(body: String): Int? = FA_VERSION.find(body)?.groupValues?.get(1)?.toIntOrNull()
        fun describe(read: WalkRead): String = when (read) {
            WalkRead.Miss -> "missed"
            is WalkRead.Hit -> "answered " + (versionOf(read.body)?.let { "version $it" } ?: read.body)
        }
        suspend fun get(label: String, options: RequestOptions, vararg headers: Pair<String, String>): ExecutorResponse {
            val sent = Headers.build {
                append("Accept", "application/json")
                headers.forEach { (name, value) -> append(name, value) }
            }
            return try {
                executor.execute(request(server, HttpMethod.Get, FA_PATH, sent, options = options))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                throw Failure("$label: the read threw ${e::class.simpleName} (${e.message})")
            }
        }
        /** The requests for [FA_PATH] that reached the server since [mark]. */
        fun reached(mark: Int): List<Seen> = server.arrivalsSince(mark).filter { it.first == FA_PATH }.map { it.second }
        fun validated(seen: List<Seen>, version: Int): Boolean = seen.any { faEtag(version) in (it.header("If-None-Match") ?: "") }

        // (1) Version 1, fresh for an hour.
        val first = get("(1) a plain read", RequestOptions.Default)
        if (first.status != 200 || versionOf(first.body.decodeToString()) != 1) {
            throw Failure("(1) a plain read: returned ${first.status}, not the server's 200 with version 1")
        }
        // (2) Whether it sends validators: a store revalidates a networkOnly read.
        val mark2 = server.arrivals()
        get("(2) a networkOnly read", RequestOptions.with(CachePolicy.Key, CachePolicy.NetworkOnly), "Cache-Control" to "no-cache")
        val validates = reached(mark2).any { it.header("If-None-Match") != null }
        // (3) Whether it has a store.
        val stored = walkRead(executor, server, FA_PATH, label3)
        if (stored is WalkRead.Hit && versionOf(stored.body) != 1) {
            throw Failure("$label3 ${describe(stored)}, not version 1")
        }
        val hasStore = stored is WalkRead.Hit

        val failures = mutableListOf<String>()
        // (4) A read carrying Fresh-After and no-cache, as the SDK sends it,
        // under the default policy: a store's copy is fresh, and whatever the
        // policy in its options says, it must not answer this read.
        server.faVersion.set(2)
        server.faClaims = true
        val mark4 = server.arrivals()
        val fourth = try {
            get(
                "(4) a read carrying Fresh-After", RequestOptions.Default,
                "Fresh-After" to FA_SENT_TOKEN, "Cache-Control" to "no-cache",
            )
        } finally {
            server.faClaims = false
        }
        val reached4 = reached(mark4)
        when {
            reached4.isEmpty() -> failures += "(4) a read carrying Fresh-After never reached the server: it was answered from storage"
            validates && hasStore && !validated(reached4, 1) ->
                failures += "(4) a read carrying Fresh-After reached the server without version 1's ETag as If-None-Match: the store stepped aside for it"
        }
        // Both headers come back: capture and require read this answer.
        val missing = listOfNotNull(
            "Freshness: fresh".takeUnless { fourth.headers["Freshness"].equals("fresh", ignoreCase = true) },
            "the server's Fresh-After".takeUnless { fourth.headers.getAll("Fresh-After").orEmpty().any { FA_TOKEN in it } },
        )
        if (fourth.status == 200 && missing.isNotEmpty()) {
            failures += "(4) a read carrying Fresh-After came back without ${missing.joinToString(" or ")}: " +
                "the answer must carry both, though the store keeps neither"
        }
        if (fourth.status != 200 || versionOf(fourth.body.decodeToString()) != 2) {
            failures += "(4) a read carrying Fresh-After came back ${fourth.status} " +
                (versionOf(fourth.body.decodeToString())?.let { "with version $it" } ?: "without a version") +
                ", not as the server's 200 with version 2"
        }

        // (5) The store kept version 2, without its freshness claims.
        val fifth = walkRead(executor, server, FA_PATH, label5)
        when (fifth) {
            WalkRead.Miss -> if (hasStore) {
                failures += "$label5 missed, not version 2: a GET carrying Fresh-After was not stored"
            }
            is WalkRead.Hit -> {
                if (versionOf(fifth.body) != 2) {
                    failures += "$label5 ${describe(fifth)}, not version 2: a GET carrying Fresh-After was not stored"
                }
                val kept = claims(fifth.headers)
                if (kept.isNotEmpty()) failures += "$label5 carried ${kept.joinToString(" and ")}: the store kept a freshness claim"
            }
        }

        // (6) Fresh-After and no-cache, as the SDK sends them: revalidated, and
        // the stored 200 that answers the 304 carries no claim.
        val mark6 = server.arrivals()
        val sixth = get(
            "(6) a read carrying Fresh-After and no-cache", RequestOptions.Default,
            "Fresh-After" to FA_SENT_TOKEN, "Cache-Control" to "no-cache",
        )
        val reached6 = reached(mark6)
        when {
            reached6.isEmpty() -> failures += "(6) a read carrying Fresh-After and no-cache never reached the server: it was answered from storage"
            validates && fifth is WalkRead.Hit && !validated(reached6, 2) ->
                failures += "(6) a read carrying Fresh-After and no-cache reached the server without version 2's ETag as If-None-Match"
        }
        val sixthVersion = versionOf(sixth.body.decodeToString())
        if (sixth.status !in 200..299 || sixthVersion != 2) {
            failures += "(6) a read carrying Fresh-After and no-cache came back ${sixth.status} " +
                (sixthVersion?.let { "with version $it" } ?: "without a version") + ", not version 2"
        }
        val answered = claims(sixth.headers)
        if (answered.isNotEmpty()) {
            failures += "(6) a read carrying Fresh-After and no-cache came back carrying ${answered.joinToString(" and ")}, " +
                "which the server's answer did not: a stored freshness claim"
        }

        expect(failures.isEmpty()) { failures.joinToString("; ") }
        return when {
            fifth is WalkRead.Hit && validates ->
                "stored a read carrying Fresh-After without its freshness claims, and revalidated it"
            fifth is WalkRead.Hit -> "stored a read carrying Fresh-After without its freshness claims (sends no validators)"
            else -> "stores nothing: both cache-only reads missed, and both reads carrying Fresh-After reached the server"
        }
    }

    /** How late-304's read A came back: its status, or what it threw. */
    private class LateAnswer(val status: Int?, val thrown: String?)

    /**
     * A 304 that arrives after a newer response was stored refreshes only the
     * entry its own request validated (SPEC §13 "Page walks", §17 step 2): it
     * never writes the older entry back over the newer one. Read A, sent
     * network-only (a store answers a plain read of a fresh entry itself),
     * goes out carrying If-None-Match for version 1, and the server holds it;
     * meanwhile read B stores version 2 under another ETag; then A is answered
     * with a bare 304. A cache-only read must still answer version 2. Run
     * outside any walk, and, for an executor that stages walks, with A as a
     * begun walk's page, checked again after that walk commits. An executor
     * that stores nothing, sends no validator, or never lets B past the held A
     * passes.
     */
    private suspend fun late304(executor: RequestExecutor, server: Loopback): String {
        val staging = executor as? PageWalkStaging
        val failures = mutableListOf<String>()
        val plain = late304Half(executor, server, null, "outside a walk", LATE_PLAIN_PATH, failures)
            ?: return "stores nothing: the cache-only read after a plain read missed, so no entry for a late 304 to overwrite"
        val walked = staging?.let { late304Half(executor, server, it, "a begun walk's page", LATE_WALK_PATH, failures) }
        expect(failures.isEmpty()) { failures.joinToString("; ") }
        return "outside a walk, $plain; " +
            if (staging == null) "does not stage (not PageWalkStaging)" else "a begun walk's page, ${walked ?: "stored nothing"}"
    }

    /**
     * One half of late-304, on [path]: as a begun walk's page when [staging]
     * is given. Null when the first read stored nothing; else what it saw.
     */
    private suspend fun late304Half(
        executor: RequestExecutor,
        server: Loopback,
        staging: PageWalkStaging?,
        label: String,
        path: String,
        failures: MutableList<String>,
    ): String? = coroutineScope {
        server.lateVersion.set(1)
        server.lateHoldNext.set(false)
        val accept = Headers.build { append("Accept", "application/json") }
        suspend fun read() = walkRead(executor, server, path, label)
        fun versionOf(read: WalkRead): Int? =
            (read as? WalkRead.Hit)?.let { LATE_FETCHED.find(it.body)?.groupValues?.get(1)?.toIntOrNull() }
        fun describe(read: WalkRead): String = when (read) {
            WalkRead.Miss -> "missed"
            is WalkRead.Hit -> "answered " + (versionOf(read)?.let { "version $it" } ?: read.body)
        }

        // Version 1, stored by a plain read.
        val first = try {
            executor.execute(request(server, HttpMethod.Get, path, accept))
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            throw Failure("$label: the first read threw ${e::class.simpleName} (${e.message})")
        }
        if (first.status !in 200..299) throw Failure("$label: the first read returned ${first.status}, not the 200 the server sent")
        // It stores nothing: no entry for a late 304 to overwrite.
        if (read() == WalkRead.Miss) return@coroutineScope null

        val walk = staging?.let { PageWalk(walkId("late-304"), 1) }
        var finished = false
        if (walk != null) staging.beginWalk(walk.id)
        try {
            // A: the read whose 304 arrives late. Its outcome is recorded
            // inside the call, as the cancellation case's is.
            val holds = server.lateHolds.value
            server.lateHoldNext.set(true)
            val a = async {
                try {
                    // Network-only, as B is: a store answers a plain read of a
                    // fresh entry itself, but still sends its validator here.
                    var options = RequestOptions.with(CachePolicy.Key, CachePolicy.NetworkOnly)
                    if (walk != null) options = options.with(PageWalk.Key, walk)
                    val response = executor.execute(
                        request(
                            server, HttpMethod.Get, path,
                            Headers.build {
                                append("Accept", "application/json")
                                append("Cache-Control", "no-cache")
                            },
                            options = options,
                        ),
                    )
                    LateAnswer(response.status, null)
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    LateAnswer(null, "${e::class.simpleName} (${e.message})")
                }
            }
            val held = async { server.lateHolds.first { it > holds } }
            val outcome = withTimeoutOrNull(LATE_WAIT_MILLIS) {
                select<String> {
                    held.onAwait { "held" }
                    a.onAwait { "done" }
                }
            }
            held.cancel()
            server.lateHoldNext.set(false)
            if (outcome == null) throw Failure("$label: read A neither reached the server nor came back within ${LATE_WAIT_MILLIS}ms")
            // It sent no If-None-Match for version 1 (or answered a
            // network-only read from its store): nothing comes back late.
            if (outcome == "done") return@coroutineScope "read A came back without the server holding it (no validator for version 1 sent)"

            // B: version 2, under another ETag, stored while A's 304 is held.
            server.lateVersion.set(2)
            val b = async {
                try {
                    walkFetch(executor, server, path, null, "$label: read B")
                    null
                } catch (e: Failure) {
                    e.message
                }
            }
            val bDone = withTimeoutOrNull(LATE_WAIT_MILLIS) { b.await() ?: "" }
            if (bDone == null) {
                // B waits on A (one connection, or coalesced reads): no newer entry can land first.
                server.releaseLate()
                a.await()
                b.await()
                return@coroutineScope "read B did not finish while read A was held; not checked"
            }
            // B failing (a pool that would not give it a connection, say) stores
            // nothing newer, which the cache-only read below sees: not a failure here.
            if (versionOf(read()) != 2) {
                // B's 200 was not stored: nothing newer for A's 304 to overwrite.
                server.releaseLate()
                a.await()
                return@coroutineScope "read B's version 2 was not stored; not checked"
            }
            if (a.isCompleted) {
                // A ended before its reply (its own timeout, say): no 304 comes back late to it.
                server.releaseLate()
                return@coroutineScope "read A ended before its held reply was released; not checked"
            }

            server.releaseLate()
            val answered = a.await()
            if (answered.status == null || answered.status !in 200..299) {
                failures += "$label: read A, answered 304 after a newer 200 was stored, came back " +
                    (answered.status?.let { "with $it" } ?: "as ${answered.thrown}")
            }
            val after = read()
            if (versionOf(after) != 2) {
                failures += "$label: after a 304 for version 1 arrived late, the cache-only read ${describe(after)}, not version 2"
            }
            if (walk != null) {
                finished = true
                staging.finishWalk(walk.id, commit = true)
                val committed = read()
                if (versionOf(committed) != 2) {
                    failures += "$label: after the walk committed, the cache-only read ${describe(committed)}, not version 2"
                }
            }
            "kept version 2 through a late 304 for version 1" + if (walk != null) ", and through the walk's commit" else ""
        } finally {
            server.lateHoldNext.set(false)
            server.releaseLate()
            if (walk != null && !finished) withContext(NonCancellable) { staging.finishWalk(walk.id, commit = false) }
        }
    }

    /**
     * The suite's own failure type, which no SDK code knows. Copyable on
     * purpose (a message constructor), so coroutine stack-trace recovery could
     * copy it: a copy is not the instance, and fails the case.
     */
    private class SuiteExecutorError(message: String) : Exception(message)

    /**
     * A client on a suite-owned executor that throws a [SuiteExecutorError]
     * surfaces that same instance from a service call: not a network error
     * wrapping it, not a copy (SPEC §13). The app's executor is not called.
     */
    private suspend fun errorsPassThrough(server: Loopback): String {
        val thrown = SuiteExecutorError("the app's own failure")
        val client = clientOn(RequestExecutor { throw thrown }, server)
        val caught = try {
            client.forAccount("1").projects.list()
            null
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            e
        } finally {
            client.close()
        }
        expect(caught !== null) { "the call succeeded though the executor threw" }
        expect(caught === thrown) {
            when {
                caught is BasecampException && caught.cause === thrown ->
                    "the executor's error surfaced wrapped, as ${caught.code}, not as itself"
                caught is SuiteExecutorError ->
                    "the executor's error surfaced as a copy, not the instance it threw"
                else -> "the executor's error surfaced as ${describe(caught)}, not as itself"
            }
        }
        return "the executor's own error surfaced as the instance it threw"
    }

    /**
     * SPEC §13 "Read-Your-Writes Tokens", through a client: an update the
     * server answers with `Fresh-After`, then a read, which must reach the
     * server carrying that token exactly once (the executor returned the
     * update's header and sent the read's as given), answered 200 with an
     * ETag, `Freshness: stale` and `Cache-Control: private, no-store`; the
     * read returns that body. Then a cache-only read of the same project must
     * miss: an executor that stored the stale answer fails. One with no store,
     * or one that honours no-store, passes.
     */
    private suspend fun readYourWrites(executor: RequestExecutor, server: Loopback): String {
        val client = clientOn(executor, server)
        try {
            val projects = client.forAccount("1").projects
            try {
                projects.update(RYW_PROJECT_ID, UpdateProjectBody(name = RYW_NAME))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                throw Failure("the update failed: ${e::class.simpleName}: ${e.message}")
            }
            val mark = server.arrivals()
            val project = try {
                projects.get(RYW_PROJECT_ID)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                throw Failure("the read after the update failed: ${e::class.simpleName}: ${e.message}")
            }
            expect(project.name == RYW_NAME) { "the read after the update came back as ${project.name}" }
            val reads = server.arrivalsSince(mark).filter { (path, seen) -> RYW_PATH.matches(path) && seen.method == "GET" }
            expect(reads.size == 1) { "the read after the update reached the server ${reads.size} times, not once" }
            val sent = reads.single().second
            expect(sent.count("Fresh-After") == 1 && sent.header("Fresh-After") == RYW_TOKEN) {
                val values = sent.headers.entries.filter { it.key.equals("Fresh-After", ignoreCase = true) }.flatMap { it.value }
                "the read after the update carried Fresh-After $values, not $RYW_TOKEN once: " +
                    "the executor must return the update's Fresh-After and send the read's as given"
            }
            val read = try {
                projects.get(RYW_PROJECT_ID, RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly))
                "came back with the project"
            } catch (e: CancellationException) {
                throw e
            } catch (e: BasecampException) {
                if (e.code == BasecampException.CODE_CACHE_MISS) null else "surfaced ${e.code} (HTTP ${e.httpStatus ?: "none"})"
            } catch (e: Exception) {
                "threw ${e::class.simpleName} (${e.message})"
            }
            expect(read == null) {
                "the cache-only read after a read answered Freshness: stale $read, not cache_miss: " +
                    "an executor's store must never keep a 2xx carrying Freshness: stale"
            }
        } finally {
            client.close()
        }
        return "the read carried the update's token and returned the stale answer, which nothing stored"
    }

    /** What the server saw of one request. */
    private class Seen(
        val method: String,
        val query: String?,
        val headers: Map<String, List<String>>,
        val body: ByteArray,
    ) {
        fun count(name: String): Int =
            headers.entries.filter { it.key.equals(name, ignoreCase = true) }.sumOf { it.value.size }

        fun header(name: String): String? =
            headers.entries.firstOrNull { it.key.equals(name, ignoreCase = true) }?.value?.firstOrNull()

        /** Whether any Cache-Control value carries the only-if-cached directive. */
        fun cacheOnly(): Boolean = headers.entries.filter { it.key.equals("Cache-Control", ignoreCase = true) }
            .flatMap { it.value }
            .flatMap { it.split(',') }
            .any { it.trim().equals("only-if-cached", ignoreCase = true) }
    }

    private data class Stalls(val arrived: Int, val closed: Int)

    /** The loopback server: 127.0.0.1 on an ephemeral port. */
    private class Loopback {
        private val server: HttpServer = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0)
        private val pool = Executors.newCachedThreadPool { r ->
            Thread(r, "executor-conformance").apply { isDaemon = true }
        }
        private val seen = ConcurrentHashMap<String, MutableList<Seen>>()
        // Every request in arrival order, for checks that span paths.
        private val arrived = Collections.synchronizedList(mutableListOf<Pair<String, Seen>>())
        private val release = CountDownLatch(1)

        // The cancellation case's /stall is served over a raw socket of its
        // own: com.sun.net.httpserver gives no disconnect signal, and a
        // connection the server only reads (having written nothing) can be
        // closed by nobody but the client.
        private val stallListener = ServerSocket(0, 8, InetAddress.getByName("127.0.0.1"))
        // Held exchanges that arrived (a whole request head read) and, of
        // those, the ones the client closed.
        val stalls = MutableStateFlow(Stalls(0, 0))

        /**
         * The status every read of error-keeps-stored's resource that reaches
         * the server is answered with, conditional or not, or null while it
         * answers 200.
         */
        @Volatile
        var failingStatus: Int? = null

        /** page-walk-tag's resource version: its body and ETag. */
        val walkTagVersion = AtomicInteger(1)

        /** How many fetches of page-walk-staging's resource reached the server; each is a new body. */
        val walkStagedFetches = AtomicInteger(0)

        /** Whether page-walk-staging's resource answers 404. */
        @Volatile
        var walkStagedGone = false

        /** fresh-after-store's resource version: its body and ETag. */
        val faVersion = AtomicInteger(1)

        /** Whether fresh-after-store's 200s carry `Freshness: fresh` and a `Fresh-After` token: step 4's only. */
        @Volatile
        var faClaims = false

        /** late-304's resource version: its body and ETag. */
        val lateVersion = AtomicInteger(1)

        /** Whether late-304's next read carrying version 1's ETag is held. */
        val lateHoldNext = AtomicBoolean(false)

        /** How many late-304 reads the server has held. */
        val lateHolds = MutableStateFlow(0)

        // The held late-304 read waits on this, on its handler's own pool
        // thread: the pool grows, so another read is served meanwhile.
        private val lateGate = AtomicReference<CountDownLatch?>(null)

        @Volatile
        private var stopped = false
        val baseUrl: String
        val stallUrl: String

        init {
            server.createContext("/") { exchange -> handle(exchange) }
            server.executor = pool
            server.start()
            baseUrl = "http://127.0.0.1:${server.address.port}"
            stallUrl = "http://127.0.0.1:${stallListener.localPort}"
            pool.execute { acceptStalls() }
        }

        fun last(path: String): Seen? = seen[path]?.lastOrNull()

        fun count(path: String): Int = seen[path]?.size ?: 0

        fun countWhere(path: (String) -> Boolean): Int = seen.entries.filter { path(it.key) }.sumOf { it.value.size }

        fun lastWhere(path: (String) -> Boolean): Seen? = seen.entries.firstOrNull { path(it.key) }?.value?.lastOrNull()

        /** A mark for [arrivalsSince]. */
        fun arrivals(): Int = arrived.size

        fun arrivalsSince(mark: Int): List<Pair<String, Seen>> = synchronized(arrived) { arrived.drop(mark) }

        fun releaseStall() = release.countDown()

        /** Answers the held late-304 read, if one is held, with a bare 304 for version 1. */
        fun releaseLate() {
            lateGate.getAndSet(null)?.countDown()
        }

        fun stop() {
            stopped = true
            release.countDown()
            releaseLate()
            runCatching { stallListener.close() }
            server.stop(0)
            pool.shutdownNow()
        }

        private fun handle(exchange: HttpExchange) {
            exchange.use {
                val path = exchange.requestURI.path
                val body = exchange.requestBody.readBytes()
                val headers = exchange.requestHeaders.mapValues { it.value.toList() }
                val request = Seen(exchange.requestMethod, exchange.requestURI.rawQuery, headers, body)
                seen.computeIfAbsent(path) { Collections.synchronizedList(mutableListOf()) }.add(request)
                arrived.add(path to request)
                val onlyIfCached = request.cacheOnly()
                val answer = exchange.requestHeaders.getFirst(ANSWER_HEADER)?.toIntOrNull()
                when {
                    onlyIfCached -> reply(exchange, 504, "nothing cached")
                    answer != null -> {
                        // Not to be stored: a cache may keep a 404, and cache-miss reads this URL with nothing cached.
                        exchange.responseHeaders.add("Cache-Control", "no-store")
                        if (answer == 429) exchange.responseHeaders.add("Retry-After", "1")
                        reply(exchange, answer, if (answer == 304) "" else """{"error":"status $answer"}""")
                    }
                    path.startsWith("/status/") -> statusReply(exchange, path.removePrefix("/status/").toInt())
                    // write-redirect-not-followed: every write here is answered
                    // with a same-origin redirect to LANDED_PATH, which answers
                    // anything (so a followed hop succeeds, and is counted there).
                    path == REDIRECTED_PUT_PATH || REDIRECTED_UPDATE_PATH.matches(path) ->
                        redirect(exchange, 302, LANDED_PATH, "X-Request-Id" to "req-302")
                    path == REDIRECTED_POST_PATH -> redirect(exchange, 307, LANDED_PATH, "X-Request-Id" to "req-307")
                    path == LANDED_PATH -> reply(exchange, 200, STORED_PROJECT)
                    // redirected-read-whole: a download's hop 1, answered with a
                    // long-lived 302 and no body, to the file on the same origin.
                    path == DOWNLOAD_PATH ->
                        redirect(exchange, 302, "$DOWNLOAD_FILE_PATH?$DOWNLOAD_FILE_QUERY", "Cache-Control" to "max-age=31536000")
                    // The file only to its signed URL, as a storage host answers.
                    path == DOWNLOAD_FILE_PATH && exchange.requestURI.rawQuery != DOWNLOAD_FILE_QUERY -> reply(exchange, 404, "")
                    path == DOWNLOAD_FILE_PATH -> {
                        exchange.responseHeaders.add("Content-Type", "application/octet-stream")
                        exchange.responseHeaders.add("Cache-Control", "max-age=31536000")
                        exchange.responseHeaders.add("ETag", "\"vfile\"")
                        exchange.sendResponseHeaders(200, DOWNLOAD_FILE.size.toLong())
                        exchange.responseBody.write(DOWNLOAD_FILE)
                    }
                    // error-keeps-stored: once the suite says so, every read of
                    // the stored resource that reaches the server is a 5xx.
                    STORED_PATH.matches(path) -> when (val status = failingStatus) {
                        // Fresh for an hour, so an HTTP-cache-style executor
                        // answers only-if-cached from what it stored.
                        null -> {
                            exchange.responseHeaders.add("Cache-Control", "max-age=3600")
                            revalidate(exchange, STORED_ETAG, STORED_PROJECT)
                        }
                        else -> statusReply(exchange, status)
                    }
                    // read-your-writes: the update earns a token; the read is stale and no-store.
                    RYW_PATH.matches(path) && request.method != "GET" -> {
                        exchange.responseHeaders.add("Fresh-After", RYW_TOKEN)
                        reply(exchange, 200, RYW_PROJECT)
                    }
                    RYW_PATH.matches(path) -> {
                        exchange.responseHeaders.add("ETag", "\"v11\"")
                        exchange.responseHeaders.add("Freshness", "stale")
                        exchange.responseHeaders.add("Cache-Control", "private, no-store")
                        reply(exchange, 200, RYW_PROJECT)
                    }
                    REVALIDATED_PATH.matches(path) -> revalidate(exchange, REVALIDATED_ETAG, REVALIDATED_PROJECT)
                    path == PROBED_PATH -> revalidate(exchange, PROBED_ETAG, PROBED_PROJECT)
                    path == WALK_TAG_PATH -> {
                        val version = walkTagVersion.get()
                        exchange.responseHeaders.add("Cache-Control", "max-age=3600")
                        revalidate(exchange, "\"t$version\"", """{"v":$version}""")
                    }
                    path == FA_PATH -> freshAfterStoreReply(exchange)
                    path == LATE_PLAIN_PATH || path == LATE_WALK_PATH -> lateReply(exchange)
                    path == WALK_STAGED_PATH && walkStagedGone -> reply(exchange, 404, "")
                    path == WALK_STAGED_PATH -> {
                        val n = walkStagedFetches.incrementAndGet()
                        exchange.responseHeaders.add("Cache-Control", "max-age=3600")
                        exchange.responseHeaders.add("ETag", "\"s$n\"")
                        reply(exchange, 200, """{"n":$n}""")
                    }
                    path == "/sends" -> {
                        exchange.responseHeaders.add("X-Conformance-Reply", "as-given")
                        reply(exchange, 200, SENDS_REPLY)
                    }
                    path == "/unavailable" -> reply(exchange, 503, "unavailable")
                    else -> reply(exchange, 200, "{}")
                }
            }
        }

        private fun acceptStalls() {
            while (!stallListener.isClosed) {
                val socket = try {
                    stallListener.accept()
                } catch (e: IOException) {
                    return
                }
                pool.execute { socket.use { stall(it) } }
            }
        }

        /**
         * Reads a request head, then holds the reply until released, reading
         * the connection meanwhile: end of stream or a reset is the client
         * closing it, counted in [stalls]. Released, it answers 200.
         *
         * Only a request for `/stall` counts. The listener is an ordinary
         * loopback port, and anything on the host that probes local ports
         * reaches it too: a stray `GET /` counted as an arrival once let the
         * cancellation case cancel before the executor had sent anything.
         */
        private fun stall(socket: Socket) {
            val input = socket.getInputStream()
            // Every read is bounded, the head's too, so an idle or half-sent
            // connection ends with the release (stop releases) or the deadline.
            socket.soTimeout = 50
            val deadline = System.nanoTime() + TimeUnit.MILLISECONDS.toNanos(STALL_HOLD_MILLIS)
            var tail = 0
            val requestLine = StringBuilder()
            var lineDone = false
            while (tail != 0x0D0A0D0A) {
                if (System.nanoTime() >= deadline || release.count == 0L) return
                val byte = try {
                    input.read()
                } catch (e: SocketTimeoutException) {
                    continue
                }
                if (byte < 0) return
                tail = (tail shl 8) or byte
                if (!lineDone) {
                    if (byte == '\r'.code || byte == '\n'.code || requestLine.length >= 2048) lineDone = true
                    else requestLine.append(byte.toChar())
                }
            }
            // Origin form, or the absolute form a proxying stack may send.
            val target = requestLine.split(' ').getOrNull(1).orEmpty()
            val path = if (target.startsWith("/")) target.substringBefore('?') else runCatching { java.net.URI(target).rawPath }.getOrNull()
            if (path != "/stall") {
                runCatching {
                    socket.getOutputStream().apply {
                        write("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".encodeToByteArray())
                        flush()
                    }
                }
                return
            }
            stalls.update { it.copy(arrived = it.arrived + 1) }
            while (System.nanoTime() < deadline && release.count > 0) {
                try {
                    // A GET carries no body, so nothing more is due: end of
                    // stream is the close, and stray bytes are only skipped.
                    if (input.read() < 0) {
                        stalls.update { it.copy(closed = it.closed + 1) }
                        return
                    }
                } catch (e: SocketTimeoutException) {
                    continue
                } catch (e: IOException) {
                    stalls.update { it.copy(closed = it.closed + 1) }
                    return
                }
            }
            runCatching {
                socket.getOutputStream().apply {
                    write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 4\r\nConnection: close\r\n\r\nlate".encodeToByteArray())
                    flush()
                }
            }
        }

        /**
         * late-304's resource: 200 with the current version and its ETag, 304
         * to that ETag; the one read carrying version 1's ETag while
         * [lateHoldNext] is set is held until [releaseLate] (or the stall
         * bound), then answered with a bare 304 for version 1, whatever the
         * version is by then.
         */
        private fun lateReply(exchange: HttpExchange) {
            val validators = exchange.requestHeaders["If-None-Match"].orEmpty()
            if (validators.any { lateEtag(1) in it } && lateHoldNext.compareAndSet(true, false)) {
                val gate = CountDownLatch(1)
                lateGate.set(gate)
                lateHolds.update { it + 1 }
                if (!stopped) gate.await(STALL_HOLD_MILLIS, TimeUnit.MILLISECONDS)
                exchange.responseHeaders.add("ETag", lateEtag(1))
                exchange.sendResponseHeaders(304, -1)
                return
            }
            val version = lateVersion.get()
            // Fresh for an hour, so an HTTP-cache-style executor answers
            // only-if-cached from what it stored.
            exchange.responseHeaders.add("Cache-Control", "max-age=3600")
            revalidate(exchange, lateEtag(version), """{"fetched":$version}""")
        }

        /**
         * fresh-after-store's resource: a bare 304 to a GET whose If-None-Match
         * is the current version's ETag; otherwise 200 with that version, fresh
         * for an hour, carrying `Freshness: fresh` and a `Fresh-After` token
         * only while [faClaims] is set. A cache-only request never gets here.
         */
        private fun freshAfterStoreReply(exchange: HttpExchange) {
            val version = faVersion.get()
            val etag = faEtag(version)
            exchange.responseHeaders.add("ETag", etag)
            if (exchange.requestHeaders["If-None-Match"].orEmpty().any { etag in it }) {
                exchange.sendResponseHeaders(304, -1)
                return
            }
            exchange.responseHeaders.add("Cache-Control", "private, max-age=3600")
            if (faClaims) {
                exchange.responseHeaders.add("Freshness", "fresh")
                exchange.responseHeaders.add("Fresh-After", FA_TOKEN)
            }
            reply(exchange, 200, """{"version":$version}""")
        }

        /** [code] with its status as body (none for a 304), the status header, and Retry-After on a 429. */
        private fun statusReply(exchange: HttpExchange, code: Int) {
            exchange.responseHeaders.add("X-Conformance-Status", "$code")
            if (code == 429) exchange.responseHeaders.add("Retry-After", "1")
            reply(exchange, code, if (code == 304) "" else "status $code")
        }

        /** A redirect [status] to [location], with no body. */
        private fun redirect(exchange: HttpExchange, status: Int, location: String, vararg headers: Pair<String, String>) {
            exchange.responseHeaders.add("Location", location)
            headers.forEach { (name, value) -> exchange.responseHeaders.add(name, value) }
            exchange.sendResponseHeaders(status, -1)
        }

        /** 200 with [etag] and [body], or 304 to a GET carrying [etag] as If-None-Match. */
        private fun revalidate(exchange: HttpExchange, etag: String, body: String) {
            exchange.responseHeaders.add("ETag", etag)
            if (exchange.requestHeaders["If-None-Match"].orEmpty().any { etag in it }) {
                reply(exchange, 304, "")
            } else {
                reply(exchange, 200, body)
            }
        }

        private fun reply(exchange: HttpExchange, status: Int, body: String) {
            val bytes = body.encodeToByteArray()
            exchange.responseHeaders.add("Content-Type", "application/json")
            // -1: no body, as a 304 must have.
            exchange.sendResponseHeaders(status, if (bytes.isEmpty()) -1 else bytes.size.toLong())
            if (bytes.isNotEmpty()) exchange.responseBody.write(bytes)
        }
    }
}
