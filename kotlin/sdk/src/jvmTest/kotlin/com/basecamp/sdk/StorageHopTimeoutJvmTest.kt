package com.basecamp.sdk

import com.sun.net.httpserver.HttpServer
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.pluginOrNull
import kotlinx.coroutines.runBlocking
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
     * An infinite timeout must not leave hop 2 to CIO's own 15 s request
     * timeout, which CIO applies only to a request carrying no HttpTimeout
     * capability (Ktor 3.6.1 CIO Endpoint.kt getRequestTimeout). Asserted on
     * the clients' configuration rather than by a 15 s wait: both hop-2
     * clients carry HttpTimeout, so every request on them carries the
     * capability and CIO arms no timer of its own.
     */
    @Test
    fun anInfiniteTimeoutLeavesHopTwoUnboundedRatherThanOnCiosDefault() {
        val files = storage(Mode.Dribble, gapMs = 0)
        val api = api(files)
        val default = defaultStack(api, Duration.INFINITE)
        default.httpClient.downloadHop2Client().use { hop2 ->
            assertNotNull(hop2.pluginOrNull(HttpTimeout), "the default stack's hop-2 client carries HttpTimeout")
        }
        val underExecutor = executorStack(api, Duration.INFINITE)
        assertContentEquals(files.body, downloadFrom(underExecutor, api).body)
        assertNotNull(underExecutor.downloadClient.pluginOrNull(HttpTimeout), "the executor path's hop-2 client carries HttpTimeout")
        assertContentEquals(files.body, downloadFrom(default, api).body)
    }
}
