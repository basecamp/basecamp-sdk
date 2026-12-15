package com.basecamp.sdk

import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.HttpClientEngineConfig
import io.ktor.client.engine.HttpClientEngineFactory
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.MockRequestHandler
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.HttpRedirect
import io.ktor.client.plugins.cookies.AcceptAllCookiesStorage
import io.ktor.client.plugins.cookies.CookiesStorage
import io.ktor.client.plugins.cookies.HttpCookies
import io.ktor.http.Cookie
import io.ktor.http.Url
import io.ktor.client.plugins.HttpResponseValidator
import io.ktor.client.plugins.RedirectResponseException
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.client.plugins.defaultRequest
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * SPEC §14 "Hop Transports": with a caller's [HttpClient], a download's hop 1
 * is an API request like any other, sent on that client with its plugins; hop 2
 * goes to the signed storage URL on its engine alone, so none of those plugins
 * (default headers, auth, cookies) reach the storage host.
 */
class InjectedClientDownloadTest {

    private val signed = "https://storage.example/blob/42?signature=S1GNED"

    /** API hop 1 answers 302 to [signed]; the storage host answers the file. */
    private fun twoHops(seen: MutableList<HttpRequestData>): MockRequestHandler = { request ->
        seen += request
        if (request.url.host == "storage.example") {
            respond(ByteReadChannel("file-content"), HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/pdf"))
        } else {
            respond(ByteReadChannel(""), HttpStatusCode.Found, headersOf(HttpHeaders.Location, signed))
        }
    }

    private val appPlugin = createClientPlugin("AppPlugin") {
        onRequest { request, _ -> request.headers.append("X-App-Plugin", "on") }
    }

    private fun client(http: HttpClient) = testBasecampClient {
        accessToken("secret-token")
        baseUrl = "http://localhost:3000"
        httpClient = http
    }

    private val url = "http://localhost:3000/12345/attachments/abc/download/report.pdf"

    @Test
    fun aCallerClientsPluginsReachHopOneAndNoneReachHopTwo() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        val http = HttpClient(MockEngine(twoHops(seen))) {
            install(appPlugin)
            defaultRequest { header("X-App-Session", "s1") }
            // The caller's own setting; the SDK reads the 3xx itself regardless.
            expectSuccess = true
        }
        val client = client(http)

        val result = client.forAccount("12345").downloadURL(url)

        assertEquals("file-content", result.body.decodeToString())
        assertEquals(listOf("localhost", "storage.example"), seen.map { it.url.host }, "hop 1, then hop 2, each once")
        val (hop1, hop2) = seen
        assertEquals("on", hop1.headers["X-App-Plugin"], "the caller's plugin runs on hop 1")
        assertEquals("s1", hop1.headers["X-App-Session"], "the caller's DefaultRequest runs on hop 1")
        assertEquals("Bearer secret-token", hop1.headers[HttpHeaders.Authorization])
        assertNull(hop2.headers["X-App-Plugin"], "no plugin of the caller's reaches the storage host")
        assertNull(hop2.headers["X-App-Session"], "no default header of the caller's reaches the storage host")
        assertNull(hop2.headers[HttpHeaders.Authorization])
        assertNull(hop2.headers[HttpHeaders.Cookie])
        client.close()
        http.close()
    }

    @Test
    fun aCallerClientsValidatorThrowingOnTheRedirectStillDispatchesHopTwo() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        val http = HttpClient(MockEngine(twoHops(seen))) {
            HttpResponseValidator {
                validateResponse { response ->
                    if (response.status.value in 300..399) throw RedirectResponseException(response, "app validator")
                }
            }
        }
        val client = client(http)

        val result = client.forAccount("12345").downloadURL(url)

        assertEquals("file-content", result.body.decodeToString())
        assertEquals(listOf("localhost", "storage.example"), seen.map { it.url.host })
        client.close()
        http.close()
    }

    @Test
    fun aCallerClientThatInstallsHttpRedirectItselfSendsHopOneOnItsEngineAlone() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        val http = HttpClient(MockEngine(twoHops(seen))) {
            install(appPlugin)
            // Installed explicitly, it follows whatever followRedirects says:
            // replayed for hop 1 it would carry the plugin to the storage host.
            install(HttpRedirect)
        }
        val client = client(http)

        val result = client.forAccount("12345").downloadURL(url)

        assertEquals("file-content", result.body.decodeToString())
        assertEquals(listOf("localhost", "storage.example"), seen.map { it.url.host })
        val (hop1, hop2) = seen
        assertEquals("Bearer secret-token", hop1.headers[HttpHeaders.Authorization])
        assertNull(hop1.headers["X-App-Plugin"], "hop 1 ran on the engine alone")
        assertNull(hop2.headers["X-App-Plugin"])
        assertNull(hop2.headers[HttpHeaders.Authorization])
        client.close()
        http.close()
    }

    /** An engine that is not an HttpClientEngineBase: Ktor does no reference counting for it. */
    private class PlainEngine(private val delegate: HttpClientEngine) : HttpClientEngine by delegate {
        var closed = false
        override fun close() {
            closed = true
            delegate.close()
        }
    }

    private class PlainEngineConfig : HttpClientEngineConfig()

    @Test
    fun aCallerClientOnAnEngineWithoutReferenceCountingSurvivesDownloads() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        val engine = PlainEngine(MockEngine(MockEngineConfig().apply {
            addHandler(twoHops(seen))
            reuseHandlers = true
        }))
        // From a factory, so the caller's client manages the engine, and a
        // client that also managed it would close it when its job ended.
        val factory = object : HttpClientEngineFactory<PlainEngineConfig> {
            override fun create(block: PlainEngineConfig.() -> Unit): HttpClientEngine = engine
        }
        val http = HttpClient(factory) { install(appPlugin) }
        val client = client(http)

        client.forAccount("12345").downloadURL(url)
        client.forAccount("12345").downloadURL(url)

        assertEquals(false, engine.closed, "a download leaves the caller's engine open")
        assertEquals("file-content", http.get(signed).bodyAsText())
        assertEquals("on", seen.first().headers["X-App-Plugin"])
        client.close()
        http.close()
        assertEquals(true, engine.closed, "the caller's client still closes its engine")
    }

    /** The caller's own cookie storage, shared with their client; records whether anything closed it. */
    private class SharedStorage : CookiesStorage {
        private val inner = AcceptAllCookiesStorage()
        var closed = false
        override suspend fun get(requestUrl: Url): List<Cookie> = inner.get(requestUrl)
        override suspend fun addCookie(requestUrl: Url, cookie: Cookie) = inner.addCookie(requestUrl, cookie)
        override fun close() {
            closed = true
            inner.close()
        }
    }

    @Test
    fun aCallerCookieReachesHopOneOnlyAndTheCallersStorageStaysOpen() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        val storage = SharedStorage()
        storage.addCookie(Url("http://localhost:3000/"), Cookie("app_session", "s1", domain = "localhost", path = "/"))
        storage.addCookie(Url("https://storage.example/"), Cookie("storage_only", "x", domain = "storage.example", path = "/"))
        val http = HttpClient(MockEngine(MockEngineConfig().apply {
            addHandler(twoHops(seen))
            reuseHandlers = true
        })) {
            install(HttpCookies) { this.storage = storage }
        }
        val client = client(http)

        client.forAccount("12345").downloadURL(url)
        client.forAccount("12345").downloadURL(url)
        client.close()

        val hop1 = seen[0]
        val hop2 = seen[1]
        assertTrue(hop1.headers[HttpHeaders.Cookie].orEmpty().contains("app_session=s1"), "the caller's cookie rides hop 1")
        assertNull(hop2.headers[HttpHeaders.Cookie], "no cookie of the caller's reaches the storage host, its own domain's included")
        assertEquals(false, storage.closed, "downloads and BasecampClient.close() leave the caller's storage open")
        val before = seen.size
        http.get("http://localhost:3000/ping")
        assertTrue(seen[before].headers[HttpHeaders.Cookie].orEmpty().contains("app_session=s1"), "the caller's client still uses it")
        http.close()
        assertEquals(true, storage.closed, "the caller's client closes its own storage")
    }

    @Test
    fun aCallerClientOutlivesTheDownloadAndTheSdkClient() = runTest {
        val seen = mutableListOf<HttpRequestData>()
        // Built from the engine factory, so the caller's client manages (and
        // would close with itself) the engine every download hop shares.
        val http = HttpClient(MockEngine) {
            engine { addHandler(twoHops(seen)) ; reuseHandlers = true }
        }
        val client = client(http)

        client.forAccount("12345").downloadURL(url)
        client.forAccount("12345").downloadURL(url)
        client.close()

        assertEquals("file-content", http.get(signed).bodyAsText(), "the caller's client and engine still serve")
        assertEquals(5, seen.size, "two downloads of two hops, then the caller's own request")
        http.close()
    }
}
