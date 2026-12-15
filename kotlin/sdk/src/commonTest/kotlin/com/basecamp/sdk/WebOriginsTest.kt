package com.basecamp.sdk

import com.basecamp.sdk.generated.models.SubscriptionLink
import com.basecamp.sdk.generated.subscriptions
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The `webOrigins` option (SPEC.md §24 step 2, §25 acceptedOrigins). */
class WebOriginsTest {

    private val origin = "https://staging-3.example.test"
    private val path = "/999/buckets/5/recordings/42/subscription"
    private val sent = mutableListOf<Pair<String, String?>>()

    private fun account(accountId: String = "999", vararg origins: String): AccountClient = testBasecampClient {
        accessToken("test-token")
        baseUrl = origin
        webOrigins = origins.toSet()
        developmentHttpHosts = setOf("dev.example.test")
        engine = MockEngine { request ->
            sent += request.url.toString() to request.headers[HttpHeaders.Authorization]
            respond("", HttpStatusCode.NoContent)
        }
    }.forAccount(accountId)

    @Test
    fun aLinkOnAListedOriginGoesToTheBaseUrlsOriginWithTheCredential() = runTest {
        for (listed in listOf(
            "https://app.example.test", "https://APP.example.test/", "https://app.example.test:443",
            "https://web.example.test:8443", "http://3.basecamp.localhost:3001", "http://dev.example.test:3001",
        )) {
            sent.clear()
            account("999", listed).subscriptions.unsubscribeByLink(SubscriptionLink(listed.removeSuffix("/") + path))
            assertEquals(listOf<Pair<String, String?>>(origin + path to "Bearer test-token"), sent, listed)
        }
    }

    @Test
    fun theMatchIsExactAndARefusalSendsNothing() = runTest {
        val account = account("999", "https://app.example.test")
        val links = listOf(
            "https://x.app.example.test", "https://example.test", "https://app.example.test.evil.test", "https://app.example.test.",
            "https://app.example.test:8443", "http://app.example.test", "https://u@app.example.test", "https://app.basecamp.com",
        ).map { it + path } + listOf(
            "/1234/buckets/5/recordings/42/subscription", "/999/my/bookmarks/x", "$path?x=1",
        ).map { "https://app.example.test$it" }
        for (link in links) {
            assertFailsWith<BasecampException.Usage>(link) { account.subscriptions.unsubscribeByLink(SubscriptionLink(link)) }
        }
        assertEquals(emptyList(), sent)
    }

    @Test
    fun noneIsListedByDefault() = runTest {
        assertEquals(emptySet(), BasecampConfig().webOrigins)
        assertFailsWith<BasecampException.Usage> {
            account().subscriptions.unsubscribeByLink(SubscriptionLink("https://app.example.test$path"))
        }
    }

    @Test
    fun theListIsReadOnceAtConstruction() {
        val origins = mutableSetOf("https://app.example.test")
        val config = BasecampConfig(webOrigins = origins)
        origins += "https://other.example.test"
        assertEquals(setOf("https://app.example.test"), config.acceptedWebOrigins)
    }

    @Test
    fun aMalformedEntryFailsConstruction() {
        for (entry in listOf(
            "", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
            "https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test", "https://app.example.test:0",
            "https://app.example.test:", "ftp://app.example.test", " https://app.example.test", "http://app.example.test",
        )) {
            assertFailsWith<IllegalArgumentException>(entry) { account("999", "https://fine.example.test", entry) }
            assertFailsWith<IllegalArgumentException>(entry) { BasecampConfig(webOrigins = setOf(entry)) }
        }
    }

    @Test
    fun itIsResolveUrlsDefaultWhichACallsOriginsAddTo() {
        val account = account("1234567", "https://app.example.test")
        val app = "https://app.example.test/1234567/buckets/1/todos/2"
        val call = "https://call.example.test/1234567/buckets/1/todos/2"
        assertIs<ResolvedUrl.Resource>(account.resolveUrl(app))
        assertIs<ResolvedUrl.Resource>(account.resolveUrl(app, listOf("https://call.example.test")))
        assertIs<ResolvedUrl.Resource>(account.resolveUrl(call, listOf("https://call.example.test")))
        assertIs<ResolvedUrl.Foreign>(account.resolveUrl(call))
    }

    // The public check (BasecampConfig.webOriginRefusal) is the one the
    // constructor applies to each webOrigins entry.

    @Test
    fun theCheckAcceptsOriginsAndRefusesEachMalformedClass() {
        for (good in listOf("https://app.example.test", "https://APP.example.test/", "https://web.example.test:8443", "http://localhost:3000")) {
            assertNull(BasecampConfig.webOriginRefusal(good), good)
        }
        assertNull(BasecampConfig.webOriginRefusal("http://dev.example.test:3001", setOf("DEV.example.test")))
        for (bad in listOf(
            "", "app.example.test", "https://app.example.test/999", "https://app.example.test?x", "https://u:p@app.example.test",
            "https://*.example.test", "ftp://app.example.test", " https://app.example.test", "http://app.example.test",
        )) {
            val refusal = BasecampConfig.webOriginRefusal(bad)
            assertNotNull(refusal, bad)
            assertEquals(bad, refusal.entry)
            assertTrue(refusal.reason.isNotBlank(), refusal.toString())
            assertEquals("\"$bad\": ${refusal.reason}", refusal.toString())
        }
    }

    @Test
    fun anInvalidDevelopmentHostInTheListIsIgnored() {
        // "dev.example.test:3001" is not a bare host, so it lists nothing: the
        // config built after filtering would carry no development host.
        assertNotNull(BasecampConfig.webOriginRefusal("http://dev.example.test:3001", setOf("dev.example.test:3001")))
        assertNotNull(BasecampConfig.webOriginRefusal("http://dev.example.test", setOf("http://dev.example.test", "*")))
        assertNull(BasecampConfig.webOriginRefusal("http://dev.example.test", setOf("http://dev.example.test", "dev.example.test")))
    }

    @Test
    fun theConstructorRefusesAnEntryExactlyWhenTheCheckDoes() {
        val dev = "dev.example.test"
        val origins = listOf(
            "https://app.example.test", "https://APP.example.test", "https://app.example.test/", "https://app.example.test:443",
            "https://web.example.test:8443", "HTTPS://app.example.test", "", " ", "app.example.test", "https://",
            "https://*.example.test", "https://app.example.test/999", "https://app.example.test//", "https://app.example.test?x",
            "https://app.example.test#x", "https://u@app.example.test", "https://u:p@app.example.test", "https://app.example.test:0",
            "https://app.example.test:", "ftp://app.example.test", " https://app.example.test", "https://app.example.test ",
            "https://bücher.example.test", "https://app.example.test\\x", "http://app.example.test", "http://localhost:3000",
            "http://3.basecamp.localhost:3001", "http://127.0.0.1", "http://$dev", "http://$dev:3001", "http://DEV.example.test",
            "http://other.$dev",
        )
        val hostLists = listOf(
            emptySet(), setOf(dev), setOf(dev.uppercase()), setOf("$dev:3001"), setOf("*", dev), setOf("http://$dev"),
        )
        for (hosts in hostLists) {
            val accepted = hosts.filter { BasecampConfig.developmentHttpHostRefusal(it) == null }.toSet()
            for (origin in origins) {
                val refusal = BasecampConfig.webOriginRefusal(origin, hosts)
                val failure = runCatching {
                    BasecampConfig(webOrigins = setOf(origin), developmentHttpHosts = accepted)
                }.exceptionOrNull()
                assertEquals(refusal != null, failure != null, "\"$origin\" with $hosts: check $refusal, constructor $failure")
                if (failure != null) {
                    assertIs<IllegalArgumentException>(failure)
                    assertEquals("webOrigins entry refused: ${refusal!!.reason}", failure.message)
                }
            }
        }
    }
}
