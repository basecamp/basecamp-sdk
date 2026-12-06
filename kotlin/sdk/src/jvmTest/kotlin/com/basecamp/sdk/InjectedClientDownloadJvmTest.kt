package com.basecamp.sdk

import com.sun.net.httpserver.HttpServer
import io.ktor.client.HttpClient
import io.ktor.client.engine.cio.CIO
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import java.net.InetSocketAddress
import java.util.Collections
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/**
 * SPEC §14 "Hop Transports" on real clocks and sockets: which budget bounds
 * each hop under a caller's [HttpClient], and hop 1 on a caller's client behind
 * a wrapped [DefaultExecutor].
 */
class InjectedClientDownloadJvmTest {

    private val signed = "http://storage.example/blob/42"
    private val url = "http://localhost:3000/12345/attachments/abc/download/report.pdf"

    /** A caller's client whose engine answers hop 1 after [hop1Ms] and hop 2 after [hop2Ms]. */
    private fun slowHops(hop1Ms: Long, hop2Ms: Long, configure: io.ktor.client.HttpClientConfig<*>.() -> Unit = {}) =
        HttpClient(MockEngine { request ->
            if (request.url.host == "storage.example") {
                delay(hop2Ms)
                respond(ByteReadChannel("file-content"), HttpStatusCode.OK)
            } else {
                delay(hop1Ms)
                respond(ByteReadChannel(""), HttpStatusCode.Found, headersOf(HttpHeaders.Location, signed))
            }
        }, configure)

    private fun client(http: HttpClient, budget: Duration) = BasecampClient {
        accessToken("secret-token")
        baseUrl = "http://localhost:3000"
        timeout = budget
        enableRetry = false
        httpClient = http
    }

    @Test
    fun theSdkTimeoutDoesNotBoundHopOneOnACallerClient() = runBlocking {
        val http = slowHops(hop1Ms = 400, hop2Ms = 0)
        val client = client(http, 100.milliseconds)
        // As on every other API request on a caller's client, its budgets
        // decide; it set none here.
        assertEquals("file-content", client.forAccount("12345").downloadURL(url).body.decodeToString())
        client.close()
        http.close()
    }

    @Test
    fun theCallerClientsOwnTimeoutBoundsHopOne() = runBlocking {
        val http = slowHops(hop1Ms = 2_000, hop2Ms = 0) {
            install(HttpTimeout) { requestTimeoutMillis = 100 }
        }
        val client = client(http, Duration.INFINITE)
        assertFailsWith<BasecampException.Network> { client.forAccount("12345").downloadURL(url) }
        client.close()
        http.close()
    }

    @Test
    fun theSdkTimeoutBoundsHopTwoOnACallerClientsEngine() = runBlocking {
        val http = slowHops(hop1Ms = 0, hop2Ms = 2_000)
        val client = client(http, 100.milliseconds)
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("12345").downloadURL(url) }
        assertEquals("Download failed", e.message, "the hop-2 transport failure, signed URL unrendered")
        client.close()
        http.close()
    }

    private class Server(private val status: Int, private val headers: Map<String, String>) {
        val seen: MutableList<Map<String, List<String>>> = Collections.synchronizedList(mutableListOf())
        private val server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0).apply {
            createContext("/") { exchange ->
                exchange.use {
                    seen += exchange.requestHeaders.mapKeys { it.key.lowercase() }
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

    private val closers = mutableListOf<() -> Unit>()

    @AfterTest
    fun tearDown() = closers.forEach { it() }

    @Test
    fun aWrappedDefaultExecutorSendsHopOneOnItsCallerClientWithItsPlugins() = runBlocking {
        val files = Server(200, mapOf("Content-Type" to "application/pdf")).also { closers.add(it::stop) }
        val api = Server(302, mapOf("Location" to "${files.origin}/blob/42?signature=S1GNED")).also { closers.add(it::stop) }
        val http = HttpClient(CIO) {
            install(createClientPlugin("AppPlugin") {
                onRequest { request, _ -> request.headers.append("X-App-Plugin", "on") }
            })
        }.also { closers.add(it::close) }
        val stack = DefaultExecutor {
            accessToken("secret-token")
            baseUrl = api.origin
            httpClient = http
        }.also { closers.add(it::close) }
        val client = BasecampClient {
            baseUrl = api.origin
            timeout = Duration.INFINITE
            executor = RequestExecutor { request -> stack.execute(request) }
        }.also { closers.add(it::close) }

        val result = client.forAccount("12345").downloadURL("${api.origin}/12345/attachments/abc/download/report.pdf")

        assertEquals("file-content", result.body.decodeToString())
        assertEquals(1, api.seen.size, "hop 1 hands the redirect back, unfollowed")
        assertEquals(listOf("on"), api.seen.single()["x-app-plugin"], "the caller's plugin runs on hop 1")
        assertEquals(listOf("Bearer secret-token"), api.seen.single()["authorization"])
        assertEquals(1, files.seen.size)
        assertNull(files.seen.single()["x-app-plugin"], "hop 2 is the SDK's bare request")
        assertNull(files.seen.single()["authorization"])
    }
}
