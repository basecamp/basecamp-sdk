package com.basecamp.sdk

import com.sun.net.httpserver.HttpServer
import io.ktor.client.HttpClient
import io.ktor.client.plugins.HttpSend
import io.ktor.client.plugins.HttpTimeoutCapability
import io.ktor.client.plugins.HttpTimeoutConfig
import io.ktor.client.plugins.plugin
import io.ktor.client.request.get
import io.ktor.client.statement.readRawBytes
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import java.io.IOException
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.Collections
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TimeSource

/**
 * SPEC §14 "Hop Transports": hop 2 (the signed storage URL) is bounded by the
 * configured timeout wherever no bytes move — connect, the wait for the
 * answer, a stalled body — and never as a whole, so a large download on a slow
 * but progressing link completes. Real loopback sockets on the transport the
 * SDK builds by default (CIO), and real clocks: `runBlocking`, never
 * `runTest`, whose virtual clock would fire any timer at once.
 */
class StorageHopTimeoutJvmTest {

    private enum class Mode { NeverAnswer, Dribble, StallBody }

    /**
     * A storage host on a raw socket, so the test decides when each byte
     * leaves: it reads the request, then answers per [mode]. A held
     * connection is released by [stop], so no thread outlives the test.
     */
    private class Storage(private val mode: Mode, val chunks: Int = 12, val chunkBytes: Int = 1024, val gapMs: Long = 100) {
        val body: ByteArray = ByteArray(chunks * chunkBytes) { (it % 251).toByte() }
        val requests: MutableList<String> = Collections.synchronizedList(mutableListOf())
        private val sockets: MutableList<Socket> = Collections.synchronizedList(mutableListOf())
        private val server = ServerSocket(0, 50, InetAddress.getLoopbackAddress())
        @Volatile private var stopped = false

        init {
            Thread {
                while (!stopped) {
                    val socket = try { server.accept() } catch (_: Exception) { break }
                    sockets += socket
                    Thread { serve(socket) }.apply { isDaemon = true }.start()
                }
            }.apply { isDaemon = true }.start()
        }

        private fun serve(socket: Socket) {
            try {
                val input = socket.getInputStream()
                val head = StringBuilder()
                while (!head.endsWith("\r\n\r\n")) {
                    val b = input.read()
                    if (b < 0) return
                    head.append(b.toChar())
                }
                requests += head.lineSequence().first()
                val out = socket.getOutputStream()
                when (mode) {
                    Mode.NeverAnswer -> holdUntilStopped()
                    Mode.Dribble, Mode.StallBody -> {
                        out.write(
                            ("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n" +
                                "Content-Length: ${body.size}\r\nConnection: close\r\n\r\n").encodeToByteArray()
                        )
                        out.flush()
                        val sent = if (mode == Mode.StallBody) 1 else chunks
                        for (i in 0 until sent) {
                            Thread.sleep(gapMs)
                            out.write(body, i * chunkBytes, chunkBytes)
                            out.flush()
                        }
                        if (mode == Mode.StallBody) holdUntilStopped()
                    }
                }
            } catch (_: Exception) {
            } finally {
                runCatching { socket.close() }
            }
        }

        private fun holdUntilStopped() {
            while (!stopped) Thread.sleep(20)
        }

        val origin = "http://127.0.0.1:${server.localPort}"

        fun stop() {
            stopped = true
            runCatching { server.close() }
            sockets.forEach { runCatching { it.close() } }
        }
    }

    /** The API host: hop 1 answers 302 to [location]. */
    private class Api(location: String) {
        private val server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0).apply {
            createContext("/") { exchange ->
                exchange.use {
                    exchange.responseHeaders.add("Location", location)
                    exchange.sendResponseHeaders(302, -1)
                }
            }
            start()
        }
        val origin = "http://127.0.0.1:${server.address.port}"
        fun stop() = server.stop(0)
    }

    private val closers = mutableListOf<() -> Unit>()

    @AfterTest
    fun tearDown() = closers.reversed().forEach { runCatching { it() } }

    private fun storage(mode: Mode, gapMs: Long = 100) = Storage(mode, gapMs = gapMs).also { closers += it::stop }

    private fun api(storage: Storage) =
        Api("${storage.origin}/blob/42?X-Amz-Signature=SECRET").also { closers += it::stop }

    /** The SDK on its default stack: no engine given, so hop 2 runs on the default (CIO) engine. */
    private fun defaultStack(api: Api, budget: Duration) = BasecampClient {
        accessToken("secret-token")
        baseUrl = api.origin
        timeout = budget
        enableRetry = false
    }.also { closers += it::close }

    /** The SDK under an app executor: hop 2 runs on its own [BasecampClient.downloadClient]. */
    private fun executorStack(api: Api, budget: Duration): BasecampClient {
        val stack = DefaultExecutor {
            accessToken("secret-token")
            baseUrl = api.origin
            timeout = Duration.INFINITE
            enableRetry = false
        }.also { closers += it::close }
        return BasecampClient {
            baseUrl = api.origin
            timeout = budget
            enableRetry = false
            executor = RequestExecutor { request -> stack.execute(request) }
        }.also { closers += it::close }
    }

    private fun downloadFrom(client: BasecampClient, api: Api) = runBlocking {
        client.forAccount("12345").downloadURL("${api.origin}/12345/attachments/abc/download/report.bin")
    }

    private fun assertProgressingDownloadCompletes(stackOf: (Api, Duration) -> BasecampClient) {
        val bound = 400.milliseconds
        val files = storage(Mode.Dribble, gapMs = 100)
        val api = api(files)
        val started = TimeSource.Monotonic.markNow()
        val result = downloadFrom(stackOf(api, bound), api)
        val took = started.elapsedNow()
        assertContentEquals(files.body, result.body, "the whole file arrives")
        assertTrue(took > bound * 2, "the transfer outlasted the bound ($took), so the bound is not a whole-request cap")
        assertEquals(1, files.requests.size, "hop 2 is sent once")
    }

    private fun assertStallFailsWithinTheBound(stackOf: (Api, Duration) -> BasecampClient, mode: Mode, phase: String) {
        val bound = 300.milliseconds
        val files = storage(mode)
        val api = api(files)
        val started = TimeSource.Monotonic.markNow()
        val e = assertFailsWith<BasecampException.Network> { downloadFrom(stackOf(api, bound), api) }
        val took = started.elapsedNow()
        assertTrue(took < bound * 10, "the stall surfaced within the bound, not later ($took)")
        assertTrue(phase in e.message.orEmpty(), "the message names the phase: ${e.message}")
        assertNull(e.cause, "no transport exception, which renders the signed URL, is chained")
        assertFalse("SECRET" in e.toString(), "the signed query is never rendered: $e")
        assertFalse("SECRET" in e.stackTraceToString(), "the signed query is never rendered")
        assertEquals(1, files.requests.size, "hop 2 is never retried")
    }

    @Test
    fun aProgressingDownloadOutlastsTheBoundOnTheDefaultStack() =
        assertProgressingDownloadCompletes(::defaultStack)

    @Test
    fun aProgressingDownloadOutlastsTheBoundUnderAnAppExecutor() =
        assertProgressingDownloadCompletes(::executorStack)

    @Test
    fun aStorageHostThatNeverAnswersFailsWithinTheBoundOnTheDefaultStack() =
        assertStallFailsWithinTheBound(::defaultStack, Mode.NeverAnswer, "waiting for the storage service to answer")

    @Test
    fun aStorageHostThatNeverAnswersFailsWithinTheBoundUnderAnAppExecutor() =
        assertStallFailsWithinTheBound(::executorStack, Mode.NeverAnswer, "waiting for the storage service to answer")

    @Test
    fun aStalledBodyFailsWithinTheBoundOnTheDefaultStack() =
        assertStallFailsWithinTheBound(::defaultStack, Mode.StallBody, "stalled reading the file")

    @Test
    fun aStalledBodyFailsWithinTheBoundUnderAnAppExecutor() =
        assertStallFailsWithinTheBound(::executorStack, Mode.StallBody, "stalled reading the file")


    /**
     * The caller's cancellation of hop 2 is terminal and surfaces as itself,
     * even when the CancellationException carries a non-cancellation cause:
     * Ktor's JVM HttpStatement unwraps such a cancellation to its cause, so an
     * IOException can reach the SDK in place of the cancellation, and must not
     * be mapped to a (retryable) BasecampException.Network.
     */
    private fun assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(
        stackOf: (Api, Duration) -> BasecampClient,
        mode: Mode,
        cause: Throwable = IOException("socket closed under the caller"),
    ) {
        val files = storage(mode)
        val api = api(files)
        val client = stackOf(api, 10.seconds)
        val outcome = CompletableDeferred<Throwable?>()
        runBlocking {
            val job = launch(Dispatchers.IO) {
                try {
                    client.forAccount("12345").downloadURL("${api.origin}/12345/attachments/abc/download/report.bin")
                    outcome.complete(null)
                } catch (t: Throwable) {
                    outcome.complete(t)
                    throw t
                }
            }
            val deadline = TimeSource.Monotonic.markNow() + 5.seconds
            while (files.requests.isEmpty() && deadline.hasNotPassedNow()) delay(10)
            assertEquals(1, files.requests.size, "hop 2 reached the storage host")
            // Before headers: the host holds the request. Mid-body: one chunk
            // leaves after 100 ms, then the host holds the rest.
            delay(if (mode == Mode.StallBody) 400 else 100)
            job.cancel(CancellationException("caller cancelled", cause))
            job.join()
        }
        val thrown = runBlocking { withTimeout(5_000) { outcome.await() } }
        assertNotNull(thrown, "the download did not complete")
        assertFalse(thrown is BasecampException, "caller cancellation is not mapped to an SDK error: $thrown")
        assertTrue(thrown is CancellationException, "the caller sees its cancellation: $thrown")
    }

    @Test
    fun callerCancellationWithAnIoCauseBeforeHeadersStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::defaultStack, Mode.NeverAnswer)

    @Test
    fun callerCancellationWithAnIoCauseMidBodyStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::defaultStack, Mode.StallBody)

    @Test
    fun callerCancellationWithAnIoCauseBeforeHeadersStaysCancellationUnderAnAppExecutor() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::executorStack, Mode.NeverAnswer)

    @Test
    fun callerCancellationWithAnIoCauseMidBodyStaysCancellationUnderAnAppExecutor() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::executorStack, Mode.StallBody)

    /** The caller's cancellation with an IOException cause during hop 1 (an API host that holds the request) is terminal too. */
    @Test
    fun callerCancellationWithAnIoCauseDuringHopOneStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationDuringHopOneSurfacesAsCancellation(IOException("socket closed under the caller"))

    /**
     * A sibling's SDK failure carried as the caller's cancellation cause (Ktor
     * unwraps it to that cause) is the caller's cancellation here too, never
     * this download's Network error.
     */
    @Test
    fun callerCancellationWithAnSdkCauseDuringHopOneStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationDuringHopOneSurfacesAsCancellation(BasecampException.Network("a sibling failed"))

    @Test
    fun callerCancellationWithAnSdkCauseBeforeHeadersStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::defaultStack, Mode.NeverAnswer, BasecampException.Network("a sibling failed"))

    @Test
    fun callerCancellationWithAnSdkCauseMidBodyStaysCancellationOnTheDefaultStack() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::defaultStack, Mode.StallBody, BasecampException.Network("a sibling failed"))

    @Test
    fun callerCancellationWithAnSdkCauseBeforeHeadersStaysCancellationUnderAnAppExecutor() =
        assertCallerCancellationWithAnIoCauseSurfacesAsCancellation(::executorStack, Mode.NeverAnswer, BasecampException.Network("a sibling failed"))

    private fun assertCallerCancellationDuringHopOneSurfacesAsCancellation(cause: Throwable) {
        val held = java.util.concurrent.CountDownLatch(1)
        val release = java.util.concurrent.CountDownLatch(1)
        val apiServer = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0).apply {
            executor = java.util.concurrent.Executors.newCachedThreadPool { r -> Thread(r).apply { isDaemon = true } }
            createContext("/") { exchange ->
                exchange.use {
                    held.countDown()
                    release.await(10, java.util.concurrent.TimeUnit.SECONDS)
                }
            }
            start()
        }
        closers += { release.countDown(); apiServer.stop(0) }
        val client = BasecampClient {
            accessToken("secret-token")
            baseUrl = "http://127.0.0.1:${apiServer.address.port}"
            timeout = 10.seconds
            maxRetries = 3
        }.also { closers += it::close }
        val outcome = CompletableDeferred<Throwable?>()
        runBlocking {
            val job = launch(Dispatchers.IO) {
                try {
                    client.forAccount("12345").downloadURL("http://example.invalid/12345/attachments/abc/download/report.bin")
                    outcome.complete(null)
                } catch (t: Throwable) {
                    outcome.complete(t)
                    throw t
                }
            }
            assertTrue(held.await(5, java.util.concurrent.TimeUnit.SECONDS), "hop 1 reached the API host")
            delay(100)
            job.cancel(CancellationException("caller cancelled", cause))
            job.join()
        }
        val thrown = runBlocking { withTimeout(5_000) { outcome.await() } }
        assertNotNull(thrown, "the download did not complete")
        assertFalse(thrown is BasecampException, "caller cancellation is not mapped to an SDK error: $thrown")
        assertTrue(thrown is CancellationException, "the caller sees its cancellation: $thrown")
    }

    /**
     * An infinite timeout must not leave hop 2 to CIO's own 15 s request
     * timeout, which CIO applies only to a request carrying no HttpTimeout
     * capability (Ktor 3.6.1 CIO Endpoint.kt getRequestTimeout), nor install a
     * whole-request cap of the SDK's own. Asserted on the timeout capability
     * each hop-2 request actually carries when it is sent, rather than by a
     * 15 s wait: present, so CIO arms no timer of its own, and with no finite
     * request timeout, so a slow but progressing transfer is never cut off.
     */
    @Test
    fun anInfiniteTimeoutLeavesHopTwoUnboundedRatherThanOnCiosDefault() {
        val files = storage(Mode.Dribble, gapMs = 0)
        val api = api(files)

        fun HttpClient.recordTimeouts(into: MutableList<HttpTimeoutConfig?>) =
            plugin(HttpSend).intercept { request ->
                into += request.getCapabilityOrNull(HttpTimeoutCapability)
                execute(request)
            }

        fun assertUnbounded(seen: List<HttpTimeoutConfig?>, path: String) {
            assertEquals(1, seen.size, "$path: one hop-2 request was sent")
            val timeouts = assertNotNull(seen.single(), "$path: the hop-2 request carries the HttpTimeout capability")
            val request = timeouts.requestTimeoutMillis
            assertTrue(
                request == null || request == HttpTimeoutConfig.INFINITE_TIMEOUT_MS,
                "$path: no whole-request cap on hop 2 (requestTimeoutMillis = $request)",
            )
            // No bound configured: the engine's own connect and socket
            // settings (an OkHttp client's read timeout) are left to stand.
            assertNull(timeouts.connectTimeoutMillis, "$path: connect budget left to the engine")
            assertNull(timeouts.socketTimeoutMillis, "$path: socket budget left to the engine")
        }

        // The default stack builds its hop-2 client per download; this is that
        // factory's client, sending the signed request as hop 2 does.
        val default = defaultStack(api, Duration.INFINITE)
        val defaultSeen = Collections.synchronizedList(mutableListOf<HttpTimeoutConfig?>())
        default.httpClient.downloadHop2Client().use { hop2 ->
            hop2.recordTimeouts(defaultSeen)
            val body = runBlocking { hop2.get("${files.origin}/blob/42").readRawBytes() }
            assertContentEquals(files.body, body)
        }
        assertUnbounded(defaultSeen, "default stack")

        // Under an app executor the hop-2 client lives on the BasecampClient,
        // so the download itself sends the observed request.
        val underExecutor = executorStack(api, Duration.INFINITE)
        val executorSeen = Collections.synchronizedList(mutableListOf<HttpTimeoutConfig?>())
        underExecutor.downloadClient.recordTimeouts(executorSeen)
        assertContentEquals(files.body, downloadFrom(underExecutor, api).body)
        assertUnbounded(executorSeen, "app executor")

        assertContentEquals(files.body, downloadFrom(default, api).body)
    }
}
