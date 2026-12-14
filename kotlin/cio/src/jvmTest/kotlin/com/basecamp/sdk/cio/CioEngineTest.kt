package com.basecamp.sdk.cio

import com.basecamp.sdk.BasecampClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.downloadURL
import com.basecamp.sdk.generated.projects
import com.sun.net.httpserver.HttpServer
import kotlinx.coroutines.runBlocking
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/**
 * basecamp-sdk-cio's whole job: a client built with no engine and no HttpClient
 * finds CIO and reaches the network, as it did when basecamp-sdk bundled CIO.
 */
class CioEngineTest {
    @Test
    fun aClientWithNoEngineGivenReachesTheNetworkThroughCio() = runBlocking {
        val server = HttpServer.create(InetSocketAddress(InetAddress.getByName("127.0.0.1"), 0), 0)
        server.createContext("/12345/projects.json") { exchange ->
            val body = "[]".toByteArray()
            exchange.responseHeaders.add("Content-Type", "application/json")
            exchange.sendResponseHeaders(200, body.size.toLong())
            exchange.responseBody.use { it.write(body) }
        }
        server.start()
        try {
            val client = BasecampClient {
                accessToken("token")
                baseUrl = "http://127.0.0.1:${server.address.port}"
            }
            try {
                assertEquals(0, client.forAccount("12345").projects.list().size)
            } finally {
                client.close()
            }
        } finally {
            server.stop(0)
        }
    }

    /**
     * Why this artifact's Ktor floor is above basecamp-sdk's: before 3.6.2 CIO
     * read a chunked body whose connection closed between chunks as complete
     * (KTOR-6905), so a file cut off in transit downloaded without an error.
     */
    @Test
    fun aDownloadCutOffBetweenChunksFails() = runBlocking {
        val listener = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
        thread(isDaemon = true) {
            while (!listener.isClosed) {
                runCatching {
                    listener.accept().use { socket ->
                        socket.getOutputStream().write(
                            (
                                "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n" +
                                    "Transfer-Encoding: chunked\r\n\r\n4\r\nhalf\r\n"
                                ).toByteArray(),
                        )
                        // Half-close, then drain: closing with the request
                        // unread would send a reset, which fails on any version.
                        socket.shutdownOutput()
                        socket.getInputStream().readBytes()
                    }
                }
            }
        }
        try {
            val client = BasecampClient {
                accessToken("token")
                baseUrl = "http://127.0.0.1:${listener.localPort}"
            }
            try {
                assertFailsWith<BasecampException.Network> {
                    client.forAccount("12345").downloadURL("http://127.0.0.1:${listener.localPort}/12345/files/1/download/a.txt")
                }
                Unit
            } finally {
                client.close()
            }
        } finally {
            listener.close()
        }
    }
}
