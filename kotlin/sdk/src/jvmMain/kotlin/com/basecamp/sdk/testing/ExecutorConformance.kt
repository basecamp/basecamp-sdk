package com.basecamp.sdk.testing

import com.basecamp.sdk.BasecampClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.CachePolicy
import com.basecamp.sdk.ExecutorException
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.OperationInfo
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestExecutor
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.RetryPolicy
import com.basecamp.sdk.generated.projects
import com.sun.net.httpserver.HttpExchange
import com.sun.net.httpserver.HttpServer
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.runBlocking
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
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference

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
 * - **cache-miss**: an `only-if-cached` read with nothing cached either throws
 *   [ExecutorException.CacheMiss] or returns the 504, and is not retried; an
 *   executor may answer it from its own store without sending, but whatever
 *   it does send carries `only-if-cached`, so the origin can say "nothing
 *   stored" instead of serving (and the executor discarding) a full read.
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
 * - **errors-pass-through**: a client on an executor the suite supplies, which
 *   throws an exception of a suite-private type, surfaces that same instance,
 *   unwrapped (SPEC §13 "The executor's own errors are the app's"). It checks
 *   the SDK side of the seam, the version the app links: [executorFor]'s
 *   executor is not called.
 * - **revalidation**: a resource answered 200 with an ETag and 304 to that
 *   validator reads twice through a client on the executor, both with the
 *   body: an executor that sends validators resolves the 304 itself. Then a
 *   second such resource is executed twice directly: a response carrying
 *   [ExecutorResponse.notModified] fails unless the server saw a request
 *   during that execute, the last one carried the ETag as If-None-Match, and
 *   the response is the 200 with the stored body. The flag is never required.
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
        "cache-miss",
        "streaming-body",
        "cancellation",
        "errors-pass-through",
        "revalidation",
    )

    private const val CASE_TIMEOUT_MILLIS = 15_000L
    private const val STREAM_BYTES = 1024 * 1024
    private const val ANSWER_HEADER = "X-Conformance-Answer"
    private const val SENDS_REPLY = """{"received":"as-given"}"""
    private val REVALIDATED_PATH = Regex("/1/projects/7(\\.json)?")
    private const val PROBED_PATH = "/1/projects/8.json"
    private const val PROBED_ETAG = "\"v8\""
    private const val PROBED_PROJECT = """{"id":8,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"Probed","url":"https://x/8.json","app_url":"https://x/8"}"""
    private const val REVALIDATED_ETAG = "\"v1\""
    private const val REVALIDATED_PROJECT = """{"id":7,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"Revalidated","url":"https://x/7.json","app_url":"https://x/7"}"""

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

    /** Runs every case, blocking the calling thread; see [run]. */
    @JvmStatic
    fun check(executorFor: (baseUrl: String) -> RequestExecutor): Report = runBlocking { run(executorFor) }

    /**
     * Runs every case. [executorFor] is called twice: once for the suite's
     * server, and once for the cancellation case's stall listener, an origin
     * of its own (127.0.0.1 on another port).
     */
    suspend fun run(executorFor: (baseUrl: String) -> RequestExecutor): Report {
        val server = Loopback()
        try {
            val executor = executorFor(server.baseUrl)
            val steps = listOf<Pair<String, suspend () -> String>>(
                "sends-as-given" to { sendsAsGiven(executor, server) },
                "statuses-pass-through" to { statusesPassThrough(executor, server) },
                "non-idempotent-once" to { nonIdempotentOnce(executor, server) },
                "cache-miss" to { cacheMiss(executor, server) },
                "streaming-body" to { streamingBody(executor, server) },
                // Its stall is served on an origin of its own (see Loopback),
                // so it gets an executor built for that origin.
                "cancellation" to { cancellation(executorFor(server.stallUrl), server) },
                "errors-pass-through" to { errorsPassThrough(server) },
                "revalidation" to { revalidation(executor, server) },
            )
            return Report(steps.map { (name, case) -> runCase(name, case) })
        } finally {
            server.stop()
        }
    }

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

    private suspend fun runCase(name: String, case: suspend () -> String): CaseResult =
        try {
            CaseResult(name, true, withTimeout(CASE_TIMEOUT_MILLIS) { case() })
        } catch (e: Failure) {
            CaseResult(name, false, e.message ?: "failed")
        } catch (e: TimeoutCancellationException) {
            CaseResult(name, false, "did not finish within ${CASE_TIMEOUT_MILLIS / 1000}s")
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            CaseResult(name, false, "threw ${e::class.simpleName}: ${e.message}")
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
            try {
                withTimeout(5_000) { server.stalls.first { it.arrived > 0 } }
            } catch (e: TimeoutCancellationException) {
                call.cancel()
                throw Failure("the stalled request never reached the server")
            }
            call.cancel()
            try {
                withTimeout(5_000) { call.join() }
            } catch (e: TimeoutCancellationException) {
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

        fun stop() {
            release.countDown()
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
                        if (answer == 429) exchange.responseHeaders.add("Retry-After", "1")
                        reply(exchange, answer, if (answer == 304) "" else """{"error":"status $answer"}""")
                    }
                    path.startsWith("/status/") -> {
                        val code = path.removePrefix("/status/").toInt()
                        exchange.responseHeaders.add("X-Conformance-Status", "$code")
                        if (code == 429) exchange.responseHeaders.add("Retry-After", "1")
                        reply(exchange, code, if (code == 304) "" else "status $code")
                    }
                    REVALIDATED_PATH.matches(path) -> revalidate(exchange, REVALIDATED_ETAG, REVALIDATED_PROJECT)
                    path == PROBED_PATH -> revalidate(exchange, PROBED_ETAG, PROBED_PROJECT)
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
         */
        private fun stall(socket: Socket) {
            val input = socket.getInputStream()
            // Every read is bounded, the head's too, so an idle or half-sent
            // connection ends with the release (stop releases) or the deadline.
            socket.soTimeout = 50
            val deadline = System.nanoTime() + TimeUnit.MILLISECONDS.toNanos(CASE_TIMEOUT_MILLIS)
            var tail = 0
            while (tail != 0x0D0A0D0A) {
                if (System.nanoTime() >= deadline || release.count == 0L) return
                val byte = try {
                    input.read()
                } catch (e: SocketTimeoutException) {
                    continue
                }
                if (byte < 0) return
                tail = (tail shl 8) or byte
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
