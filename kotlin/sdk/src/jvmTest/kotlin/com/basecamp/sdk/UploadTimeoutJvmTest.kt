package com.basecamp.sdk

import com.basecamp.sdk.generated.attachments
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.network.sockets.SocketTimeoutException
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.plugins.timeout
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.writeByteArray
import io.ktor.utils.io.writer
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/**
 * On the client the SDK builds, a file or stream upload is bounded by the
 * configured timeout wherever no bytes move, and never as a whole. Real
 * loopback sockets and real clocks, on CIO here and on OkHttp in
 * [UploadTimeoutOkHttpTest].
 */
open class UploadTimeoutJvmTest {
    /** Null for the classpath's default, CIO. */
    internal open fun engine(): HttpClientEngine? = null

    private enum class Server { Answers, DrainsSlowly, NeverReads, NeverAnswers }

    /** An API host on a raw socket that reads one request's body, or refuses to. */
    private class Api(private val mode: Server) {
        private val sockets = CopyOnWriteArrayList<Socket>()
        private val listener = ServerSocket().apply {
            receiveBufferSize = 16 * 1024
            bind(InetSocketAddress(InetAddress.getLoopbackAddress(), 0))
        }
        val received = CopyOnWriteArrayList<Int>()
        val origin = "http://127.0.0.1:${listener.localPort}"

        init {
            Thread {
                while (true) {
                    val socket = runCatching { listener.accept() }.getOrNull() ?: break
                    sockets += socket
                    Thread { runCatching { serve(socket) } }.apply { isDaemon = true }.start()
                }
            }.apply { isDaemon = true }.start()
        }

        private fun serve(socket: Socket) {
            val input = socket.getInputStream()
            val head = StringBuilder()
            while (!head.endsWith("\r\n\r\n")) head.append(input.read().also { check(it >= 0) }.toChar())
            if (mode == Server.NeverReads) return
            val length = Regex("(?i)content-length: (\\d+)").find(head)!!.groupValues[1].toInt()
            if (mode == Server.DrainsSlowly) {
                var left = length
                while (left > 0) {
                    left -= input.readNBytes(minOf(left, 80 * 1024)).size
                    Thread.sleep(100)
                }
                received += length
            } else {
                received += input.readNBytes(length).size
            }
            if (mode == Server.NeverAnswers) return
            socket.getOutputStream().apply {
                write("HTTP/1.1 204 No Content\r\nConnection: close\r\n\r\n".encodeToByteArray())
                flush()
            }
        }

        fun stop() {
            listener.close()
            sockets.forEach { it.close() }
        }
    }

    private val servers = mutableListOf<Api>()

    @AfterTest
    fun stop() = servers.forEach { it.stop() }

    private fun api(mode: Server) = Api(mode).also { servers += it }

    private fun client(api: Api) = BasecampClient {
        accessToken("t")
        baseUrl = api.origin
        timeout = TIMEOUT_MS.milliseconds
        enableRetry = false
        this@UploadTimeoutJvmTest.engine()?.let { engine = it }
    }

    /** [chunks] of 1 KB, one every [gapMs]. */
    private fun slowBody(chunks: Int, gapMs: Long) = RequestBody.stream("image/png", length = chunks * 1024L) {
        CoroutineScope(Dispatchers.IO).writer {
            repeat(chunks) {
                delay(gapMs)
                channel.writeByteArray(ByteArray(1024))
                channel.flush()
            }
        }.channel
    }

    private suspend fun BasecampClient.upload(body: RequestBody, options: RequestOptions = RequestOptions.Default) =
        withTimeout(20.seconds) { forAccount("999").attachments.uploadDirectUpload("sgid", body, options) }

    private suspend fun assertTimesOut(client: BasecampClient, body: RequestBody) {
        val e = assertFailsWith<BasecampException.Network> { client.upload(body) }
        assertIs<SocketTimeoutException>(e.cause)
    }

    @Test
    fun aSlowUploadThatKeepsMovingOutlivesTheTimeout() = runBlocking {
        val api = api(Server.Answers)
        client(api).use { it.upload(slowBody(chunks = 20, gapMs = 150)) }
        assertEquals(listOf(20 * 1024), api.received.toList())
    }

    /** Ktor buffers 1 MB at a time, which this link takes longer than the timeout to drain. */
    @Test
    fun anUploadDrainingSlowlyOutOfTheBuffersOutlivesTheTimeout() = runBlocking {
        val api = api(Server.DrainsSlowly)
        val size = 2_500 * 1024
        client(api).use { it.upload(RequestBody.stream("image/png", size.toLong()) { ByteReadChannel(ByteArray(size)) }) }
        assertEquals(listOf(size), api.received.toList())
    }

    @Test
    fun aDefaultExecutorsSlowUploadOutlivesTheTimeoutToo() = runBlocking {
        val api = api(Server.Answers)
        val stack = DefaultExecutor {
            accessToken("t")
            userAgent = "test"
            baseUrl = api.origin
            timeout = TIMEOUT_MS.milliseconds
            this@UploadTimeoutJvmTest.engine()?.let { engine = it }
        }
        val client = BasecampClient {
            baseUrl = api.origin
            executor = RequestExecutor { stack.execute(it) }
        }
        client.use { it.upload(slowBody(chunks = 20, gapMs = 150)) }
        stack.close()
        assertEquals(listOf(20 * 1024), api.received.toList())
    }

    @Test
    fun anUploadTheServerStopsReadingFails() = runBlocking {
        val body = RequestBody.stream("image/png", length = 64L shl 20) { ByteReadChannel(ByteArray(64 shl 20)) }
        client(api(Server.NeverReads)).use { assertTimesOut(it, body) }
    }

    /** What produces the bytes (an open file, a camera) is let go, not left waiting to be read. */
    @Test
    fun anUploadThatFailsReleasesItsSource() = runBlocking {
        val producer = CompletableDeferred<Job>()
        val body = RequestBody.stream("image/png", length = 64L shl 20) {
            CoroutineScope(Dispatchers.IO).writer {
                repeat(64 * 1024) { channel.writeByteArray(ByteArray(1024)) }
            }.also { producer.complete(it.job) }.channel
        }
        client(api(Server.NeverReads)).use { assertTimesOut(it, body) }
        withTimeout(5.seconds) { producer.await().join() }
    }

    @Test
    fun anUploadNeverAnsweredFails() = runBlocking {
        val api = api(Server.NeverAnswers)
        client(api).use { assertTimesOut(it, slowBody(chunks = 1, gapMs = 0)) }
        assertEquals(listOf(1024), api.received.toList())
    }

    @Test
    fun anUploadWhoseSourceGoesSilentFails() = runBlocking {
        client(api(Server.Answers)).use { assertTimesOut(it, slowBody(chunks = 2, gapMs = 10_000)) }
    }

    /** A timeout the caller sets on the call is theirs alone: neither lifted nor tightened. */
    @Test
    fun aCallsOwnTimeoutStands() = runBlocking {
        val capped = RequestOptions(configure = { timeout { requestTimeoutMillis = 500 } })
        client(api(Server.Answers)).use {
            val e = assertFailsWith<BasecampException.Network> { it.upload(slowBody(chunks = 20, gapMs = 150), capped) }
            assertIs<HttpRequestTimeoutException>(e.cause)
        }
        val patient = RequestOptions(configure = { timeout { requestTimeoutMillis = 15_000; socketTimeoutMillis = 15_000 } })
        val api = api(Server.Answers)
        client(api).use { it.upload(slowBody(chunks = 2, gapMs = 1_500), patient) }
        assertTrue(api.received.isNotEmpty())
    }

    private companion object {
        const val TIMEOUT_MS = 1_000L
    }
}

private suspend fun BasecampClient.use(block: suspend (BasecampClient) -> Unit) =
    try { block(this) } finally { close() }
