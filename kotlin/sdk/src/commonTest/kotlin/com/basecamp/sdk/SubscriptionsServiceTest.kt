package com.basecamp.sdk

import com.basecamp.sdk.generated.services.GetSubscriptionOptions
import com.basecamp.sdk.generated.subscriptions
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

class SubscriptionsServiceTest {

    @Test
    fun getAsksForAPageOnlyWhenGivenOne() = runTest {
        val queries = mutableListOf<String>()
        val account = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                queries += request.url.encodedQuery
                respond(
                    content = """{"subscribed": true, "count": 51, "url": "x"}""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }.forAccount("12345")

        account.subscriptions.get(100)
        val second = account.subscriptions.get(100, GetSubscriptionOptions(page = 2))

        assertEquals(listOf("", "page=2"), queries)
        assertEquals(51, second.count)
    }
}
