package com.basecamp.sdk

import com.sun.net.httpserver.HttpServer
import kotlinx.coroutines.test.runTest
import java.net.InetSocketAddress
import java.util.Collections
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Duration

/**
 * SPEC §14: a download's hop 1 never follows a redirect, whichever executor
 * sends it. A wrapper over [DefaultExecutor] hands the default stack the
 * hop-1 request; the stack knows it by its operation, `DownloadURL`, and
 * returns the 302, and the SDK fetches hop 2 itself, unauthenticated.
 */
class WrappedDefaultExecutorDownloadTest {

    private class Server(handler: (path: String) -> Pair<Int, Map<String, String>>) {
        val seen: MutableList<Pair<String, Map<String, List<String>>>> = Collections.synchronizedList(mutableListOf())
        private val server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0).apply {
            createContext("/") { exchange ->
                exchange.use {
                    seen += exchange.requestURI.path to exchange.requestHeaders.mapKeys { it.key.lowercase() }
                    val (status, headers) = handler(exchange.requestURI.path)
                    headers.forEach { (k, v) -> exchange.responseHeaders.add(k, v) }
                    val body = if (status == 200) "file-content".encodeToByteArray() else ByteArray(0)
                    exchange.sendResponseHeaders(status, if (body.isEmpty()) -1 else body.size.toLong())
                    if (body.isNotEmpty()) exchange.responseBody.write(body)
                }
            }
            start()
        }
        val origin = "http://127.0.0.1:${server.address.port}"
        fun stop() = server.stop(0)
    }

    private val servers = mutableListOf<Server>()
    private val closers = mutableListOf<() -> Unit>()

    @AfterTest
    fun tearDown() {
        closers.forEach { it() }
        servers.forEach { it.stop() }
    }

    @Test
    fun aWrappedDefaultExecutorReturnsHopOnesRedirectAndTheSdkFetchesHopTwo() = runTest {
        val files = Server { _ -> 200 to mapOf("Content-Type" to "application/pdf") }.also { servers.add(it) }
        val api = Server { _ -> 302 to mapOf("Location" to "${files.origin}/blob/42?signature=S1GNED") }.also { servers.add(it) }
        val stack = DefaultExecutor {
            accessToken("secret-token")
            baseUrl = api.origin
            timeout = Duration.INFINITE
        }.also { closers.add(it::close) }
        val statuses = Collections.synchronizedList(mutableListOf<Int>())
        val client = BasecampClient {
            baseUrl = api.origin
            timeout = Duration.INFINITE
            executor = RequestExecutor { request -> stack.execute(request).also { statuses += it.status } }
        }.also { closers.add(it::close) }

        val result = client.forAccount("12345").downloadURL("${api.origin}/12345/attachments/abc/download/report.pdf")

        assertEquals(listOf(302), statuses.toList(), "hop 1 hands the redirect back to the SDK")
        assertEquals(1, api.seen.size)
        assertEquals(listOf("Bearer secret-token"), api.seen.single().second["authorization"], "hop 1 is authenticated")
        assertEquals(listOf("/blob/42"), files.seen.map { it.first })
        assertNull(files.seen.single().second["authorization"], "hop 2 carries no credential")
        val hop2Agent = files.seen.single().second["user-agent"].orEmpty()
        assertTrue(hop2Agent.none { "basecamp" in it.lowercase() }, "hop 2 is the SDK's bare request, not the stack's: $hop2Agent")
        assertTrue(client.downloadClientBuilt, "hop 2 ran on the SDK's own bare client")
        assertEquals("report.pdf", result.filename)
    }
}
