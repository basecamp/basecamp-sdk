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
}
