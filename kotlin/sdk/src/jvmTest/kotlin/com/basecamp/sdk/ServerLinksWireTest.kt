package com.basecamp.sdk

import com.basecamp.sdk.generated.models.UnreadLink
import com.basecamp.sdk.generated.myNotifications
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import java.net.InetAddress
import java.net.ServerSocket
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * SPEC.md §24 step 4 on the wire: a Base64 sgid's `/`, written `%2F` inside one
 * segment, leaves the default JVM engine (CIO) byte for byte — not decoded to
 * `/`, not re-encoded to `%252F`. Read off a raw socket's request line, so no
 * mock engine or Ktor model sits between the client and the assertion. Once
 * through the client's own stack, once through an app executor (SPEC.md §13)
 * that hands the request to [DefaultExecutor].
 */
class ServerLinksWireTest {
    private val sgidPath = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"

    private fun requestLineOf(send: suspend (origin: String) -> Unit): String = runBlocking {
        ServerSocket(0, 1, InetAddress.getLoopbackAddress()).use { server ->
            val requestLine = async(Dispatchers.IO) {
                server.accept().use { socket ->
                    val reader = socket.getInputStream().bufferedReader(Charsets.ISO_8859_1)
                    val line = reader.readLine()
                    while (!reader.readLine().isNullOrEmpty()) { /* headers */ }
                    socket.getOutputStream().apply {
                        write("HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".toByteArray())
                        flush()
                    }
                    line
                }
            }
            send("http://localhost:${server.localPort}")
            requestLine.await()
        }
    }

    @Test
    fun anEncodedSlashIsSentAsWritten() {
        val line = requestLineOf { origin ->
            val client = BasecampClient {
                accessToken("t")
                baseUrl = origin
            }
            try {
                client.forAccount("999").myNotifications.markReadableReadByLink(UnreadLink(origin + sgidPath))
            } finally {
                client.close()
            }
        }
        assertEquals("DELETE $sgidPath HTTP/1.1", line)
    }

    @Test
    fun anEncodedSlashIsSentAsWrittenThroughTheDefaultExecutor() {
        val line = requestLineOf { origin ->
            val stack = DefaultExecutor {
                accessToken("t")
                baseUrl = origin
            }
            val client = BasecampClient {
                baseUrl = origin
                executor = RequestExecutor { stack.execute(it) }
            }
            try {
                client.forAccount("999").myNotifications.markReadableReadByLink(UnreadLink(origin + sgidPath))
            } finally {
                client.close()
                stack.close()
            }
        }
        assertEquals("DELETE $sgidPath HTTP/1.1", line)
    }
}
