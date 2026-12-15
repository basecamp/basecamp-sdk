package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.*
import io.ktor.client.plugins.HttpRedirect
import io.ktor.client.request.HttpResponseData
import io.ktor.client.request.get
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/**
 * SPEC §13 "Redirect Handling" on a caller's [HttpClient]: its plugins run on
 * every hop, after anything the SDK could strip, and Ktor's HttpRedirect drops
 * only Authorization, so a Cookie or a header the auth strategy set would
 * follow a redirect off the API origin. The SDK's requests on it are refused
 * off the origin instead, as Go refuses a cross-origin hop under a caller's
 * transport: the 3xx surfaces as an Api error and the other origin sees
 * nothing. The caller's own requests on the same client are left alone.
 */
class CallerHttpClientRedirectTest {
    private val strategy = AuthStrategy { request ->
        request.headers[HttpHeaders.Authorization] = "Bearer secret-token"
        request.headers[HttpHeaders.Cookie] = "session=s3cret"
        request.headers["X-Api-Key"] = "k3y"
    }

    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://3.basecampapi.com/12345/projects/1.json",""" +
        """"app_url":"https://3.basecamp.com/12345/projects/1"}"""

    /** The API origin answers with [answer]; anything else is recorded as foreign and answered 200. */
    private fun engine(seen: MutableList<String>, answer: MockRequestHandleScope.(Url) -> HttpResponseData) =
        MockEngine { req ->
            seen += req.url.toString()
            if (req.url.host == "3.basecampapi.com") {
                answer(req.url)
            } else {
                respond(project, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
            }
        }

    private fun MockRequestHandleScope.redirectTo(location: String) =
        respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, location))

    private fun client(http: HttpClient) = testBasecampClient {
        auth(strategy); baseUrl = "https://3.basecampapi.com"
        httpClient = http; enableRetry = false
    }

    private val callerClients: List<Pair<String, (MockEngine) -> HttpClient>> = listOf(
        "a default HttpClient" to { e -> HttpClient(e) },
        "one with HttpRedirect installed explicitly" to { e -> HttpClient(e) { install(HttpRedirect) } },
        "one with expectSuccess" to { e -> HttpClient(e) { expectSuccess = true } },
    )

    @Test fun aCrossOriginRedirectIsRefusedAndTheOtherOriginSeesNothing() = runTest {
        for ((name, build) in callerClients) {
            val seen = mutableListOf<String>()
            val http = build(engine(seen) { redirectTo("https://elsewhere.example/collect?sig=S1GNED") })
            val client = client(http)
            val e = assertFailsWith<BasecampException.Api>(name) { client.forAccount("12345").projects.get(1L) }
            assertEquals(listOf("https://3.basecampapi.com/12345/projects/1"), seen.map { it.substringBefore(".json") }, name)
            assertEquals(302, e.httpStatus, name)
            assertFalse(e.retryable, name)
            val message = e.message!!
            assertTrue("https://elsewhere.example" in message, "$name: $message")
            assertFalse("collect" in message || "S1GNED" in message, "$name: $message")
            client.close()
            http.close()
        }
    }

    @Test fun aSameOriginRedirectIsStillFollowed() = runTest {
        for ((name, build) in callerClients.take(2)) {
            val seen = mutableListOf<String>()
            val http = build(engine(seen) { url ->
                if (url.encodedPath.startsWith("/moved")) {
                    respond(project, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
                } else {
                    redirectTo("/moved/12345/projects/1.json")
                }
            })
            val client = client(http)
            assertEquals(1L, client.forAccount("12345").projects.get(1L).id, name)
            assertEquals(2, seen.size, "$name: $seen")
            client.close()
            http.close()
        }
    }

    @Test fun aLocationCarryingUserinfoIsRefusedOnACallersClientToo() = runTest {
        val seen = mutableListOf<String>()
        val http = HttpClient(engine(seen) { redirectTo("https://user:pw@3.basecampapi.com/12345/again.json") })
        val client = client(http)
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(1, seen.size, seen.toString())
        assertTrue("username or password" in e.message!!, e.message)
        client.close()
        http.close()
    }

    @Test fun theCallersOwnRequestsOnTheSameClientAreLeftAlone() = runTest {
        val seen = mutableListOf<String>()
        val http = HttpClient(engine(seen) { redirectTo("https://elsewhere.example/landed") })
        val client = client(http)
        assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        seen.clear()
        assertEquals(HttpStatusCode.OK, http.get("https://3.basecampapi.com/mine").status)
        assertEquals(listOf("https://3.basecampapi.com/mine", "https://elsewhere.example/landed"), seen)
        client.close()
        http.close()
    }

    /**
     * The guard is installed once per HttpClient: two SDK clients over one
     * HttpClient count each hop once, so a same-origin chain of the full
     * [com.basecamp.sdk.http.BasecampHttpClient.MAX_REDIRECT_HOPS] is still
     * followed, where a guard per client would count every hop twice.
     */
    @Test fun clientsSharingOneHttpClientInstallTheGuardOnce() = runTest {
        val seen = mutableListOf<String>()
        val hops = com.basecamp.sdk.http.BasecampHttpClient.MAX_REDIRECT_HOPS
        val http = HttpClient(engine(seen) { url ->
            val n = url.parameters["n"]?.toInt() ?: 0
            if (n >= hops) {
                respond(project, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
            } else {
                redirectTo("/12345/projects/1.json?n=${n + 1}")
            }
        })
        val first = client(http)
        val second = client(http)
        assertEquals(1L, second.forAccount("12345").projects.get(1L).id)
        assertEquals(hops + 1, seen.size, seen.toString())
        first.close()
        second.close()
        http.close()
    }
}
