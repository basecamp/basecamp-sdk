package com.basecamp.sdk

import com.sun.net.httpserver.HttpServer
import io.ktor.client.HttpClient
import io.ktor.client.engine.cio.CIO
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.client.plugins.pluginOrNull
import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.writeFully
import kotlinx.coroutines.launch
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import java.net.InetSocketAddress
import java.util.Collections
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/**
 * SPEC §14 "Hop Transports" on real clocks and sockets: which budget bounds
 * each hop under a caller's [HttpClient], and hop 1 on a caller's client behind
 * a wrapped [DefaultExecutor].
 */
class InjectedClientDownloadJvmTest {

    private val signed = "https://storage.example/blob/42"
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

    /**
     * An engine (or a plugin) that fails hop 2 with a BasecampException of its
     * own, rendering the signed URL, is a transport failure like any other:
     * the fixed message, no cause, nothing of the URL.
     */
    @Test
    fun anSdkErrorRaisedByTheEngineOnHopTwoRendersNothingOfTheSignedUrl() = runBlocking {
        val http = HttpClient(MockEngine { request ->
            if (request.url.host == "storage.example") {
                throw BasecampException.Network("failed GET ${request.url}", cause = java.io.IOException(request.url.toString()))
            }
            respond(ByteReadChannel(""), HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$signed?X-Amz-Signature=SECRET"))
        })
        val client = client(http, 2_000.milliseconds)
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("12345").downloadURL(url) }
        assertEquals("Download failed", e.message)
        assertNull(e.cause)
        kotlin.test.assertFalse("SECRET" in e.stackTraceToString())
        client.close()
        http.close()
    }

    /**
     * An engine that advertises no timeout capability would refuse a request
     * carrying one: hop 2 installs none on it, whatever the timeout, and the
     * SDK's own bounds hold alone.
     */
    @Test
    fun hopTwoRunsOnAnEngineWithoutTheTimeoutCapability() = runBlocking {
        for (budget in listOf(2_000.milliseconds, Duration.INFINITE)) {
            val mock: suspend (io.ktor.client.request.HttpRequestData) -> Pair<HttpStatusCode, io.ktor.http.Headers> = { request ->
                if (request.url.host == "storage.example") {
                    HttpStatusCode.OK to io.ktor.http.Headers.Empty
                } else {
                    HttpStatusCode.Found to headersOf(HttpHeaders.Location, signed)
                }
            }
            val http = HttpClient(NoCapabilityEngine(mock))
            val client = client(http, budget)
            assertEquals("file-content", client.forAccount("12345").downloadURL(url).body.decodeToString(), "timeout $budget")
            client.close()
            http.close()
        }
    }

    /**
     * Hop 2's client under an app executor is built by the same
     * [storageHopClient] as on a caller's engine: on an engine without the
     * timeout capability it installs no HttpTimeout, which Ktor would refuse
     * the request for, whatever the timeout.
     */
    @Test
    fun theStorageHopClientRunsOnAnEngineWithoutTheTimeoutCapability(): Unit = runBlocking {
        for (budget in listOf(2_000L, null)) {
            val engine = NoCapabilityEngine { HttpStatusCode.OK to io.ktor.http.Headers.Empty }
            storageHopClient(engine, budget).use { hop2 ->
                assertNull(hop2.pluginOrNull(HttpTimeout), "timeout $budget")
                assertEquals("file-content", hop2.get(signed).bodyAsText(), "timeout $budget")
            }
            engine.close()
        }
        // The capable engine the SDK finds by default still gets the bound.
        CIO.create().use { engine ->
            storageHopClient(engine, 2_000L).use { assertNotNull(it.pluginOrNull(HttpTimeout)) }
        }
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
        // MockEngine honors no HttpTimeout budget, so this is the SDK's own
        // idle bound holding on an engine that enforces none.
        assertEquals(
            "Download timed out waiting for the storage service to answer", e.message,
            "the hop-2 stall, its phase named, signed URL unrendered",
        )
        client.close()
        http.close()
    }

    /**
     * A caller's client whose engine (MockEngine, which honors no HttpTimeout
     * budget) answers hop 2's headers at once and then writes the body through
     * [feed]: what bounds the body here is the SDK's own per-read bound.
     */
    private fun bodyFedBy(feed: suspend (io.ktor.utils.io.ByteWriteChannel) -> Unit) =
        HttpClient(MockEngine { request ->
            if (request.url.host == "storage.example") {
                val channel = io.ktor.utils.io.ByteChannel(autoFlush = true)
                kotlinx.coroutines.GlobalScope.launch { feed(channel) }
                respond(channel, HttpStatusCode.OK)
            } else {
                respond(ByteReadChannel(""), HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$signed?X-Amz-Signature=SECRET"))
            }
        })

    @Test
    fun theSdkBoundsAStalledHopTwoBodyOnAnEngineThatEnforcesNone() = runBlocking {
        val gate = kotlinx.coroutines.CompletableDeferred<Unit>()
        val http = bodyFedBy { channel ->
            channel.writeFully("first-chunk".encodeToByteArray())
            gate.await() // never closed while the download waits
            channel.flushAndClose()
        }
        val client = client(http, 200.milliseconds)
        val started = kotlin.time.TimeSource.Monotonic.markNow()
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("12345").downloadURL(url) }
        gate.complete(Unit)
        kotlin.test.assertTrue(started.elapsedNow() < 2_000.milliseconds, "within the bound: ${started.elapsedNow()}")
        assertEquals("Download stalled reading the file from the storage service", e.message)
        assertNull(e.cause)
        kotlin.test.assertFalse("SECRET" in e.stackTraceToString())
        client.close()
        http.close()
    }

    @Test
    fun aHopTwoBodyClosedByAFailureIsNotTheWholeFile() = runBlocking {
        val http = bodyFedBy { channel ->
            channel.writeFully("first-chunk".encodeToByteArray())
            delay(50)
            channel.cancel(java.io.IOException("connection reset, reading https://storage.example/x?X-Amz-Signature=SECRET"))
        }
        val client = client(http, 2_000.milliseconds)
        val e = assertFailsWith<BasecampException.Network> { client.forAccount("12345").downloadURL(url) }
        assertEquals("Download failed", e.message, "the truncated body is a failure, its cause unrendered")
        assertNull(e.cause)
        kotlin.test.assertFalse("SECRET" in e.stackTraceToString())
        client.close()
        http.close()
    }

    @Test
    fun aProgressingHopTwoBodyOutlastsTheBoundOnAnEngineThatEnforcesNone() = runBlocking {
        val chunk = ByteArray(512) { 7 }
        val http = bodyFedBy { channel ->
            repeat(12) {
                delay(50)
                channel.writeFully(chunk)
            }
            channel.flushAndClose()
        }
        val client = client(http, 200.milliseconds)
        val started = kotlin.time.TimeSource.Monotonic.markNow()
        val result = client.forAccount("12345").downloadURL(url)
        kotlin.test.assertTrue(started.elapsedNow() > 400.milliseconds, "the body outlasted the bound: ${started.elapsedNow()}")
        assertEquals(12 * 512, result.body.size)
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

/**
 * An engine that advertises no capability at all, as a minimal third-party
 * engine may: Ktor refuses any request carrying a capability it lacks. It
 * answers [answer]'s status and headers, with "file-content" as a 200's body.
 */
@OptIn(io.ktor.utils.io.InternalAPI::class)
private class NoCapabilityEngine(
    private val answer: suspend (io.ktor.client.request.HttpRequestData) -> Pair<HttpStatusCode, io.ktor.http.Headers>,
) : io.ktor.client.engine.HttpClientEngineBase("no-capability") {
    override val config = io.ktor.client.engine.HttpClientEngineConfig()

    override suspend fun execute(data: io.ktor.client.request.HttpRequestData): io.ktor.client.request.HttpResponseData {
        val (status, headers) = answer(data)
        val body = if (status == HttpStatusCode.OK) "file-content" else ""
        return io.ktor.client.request.HttpResponseData(
            status, io.ktor.util.date.GMTDate(), headers, io.ktor.http.HttpProtocolVersion.HTTP_1_1,
            ByteReadChannel(body), io.ktor.client.engine.callContext(),
        )
    }
}
