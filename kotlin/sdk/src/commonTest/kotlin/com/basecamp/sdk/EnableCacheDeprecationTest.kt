package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.Headers
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * `enableCache` has no effect until the SDK store lands (#1142): setting it
 * logs one warning per client, and every request goes out as it would without it.
 */
class EnableCacheDeprecationTest {

    private suspend fun sent(enableCache: Boolean): List<Headers> {
        val seen = mutableListOf<Headers>()
        val client = testBasecampClient {
            accessToken("t")
            @Suppress("DEPRECATION")
            this.enableCache = enableCache
            engine = MockEngine { req ->
                seen += req.headers
                respond("[]", HttpStatusCode.OK, headersOf("Content-Type" to listOf("application/json"), "ETag" to listOf("\"v1\"")))
            }
        }
        val account = client.forAccount("12345")
        account.projects.list()
        account.projects.list()
        client.forAccount("67890").projects.list()
        client.close()
        return seen
    }

    @Test
    fun settingEnableCacheWarnsOncePerClientAndChangesNothingElse() = runTest {
        val warnings = mutableListOf<String>()
        val saved = SdkWarnings.sink
        SdkWarnings.sink = { warnings += it }
        try {
            val without = sent(enableCache = false)
            assertEquals(emptyList(), warnings, "unset, nothing is logged")
            val with = sent(enableCache = true)
            assertEquals(1, warnings.size, "one warning for the client, not one per request or account: $warnings")
            assertTrue("enableCache" in warnings.single() && "no effect" in warnings.single(), warnings.single())
            assertEquals(3, with.size, "every read goes to the network: nothing is cached")
            assertEquals(
                without.map { h -> h.entries().associate { it.key.lowercase() to it.value } },
                with.map { h -> h.entries().associate { it.key.lowercase() to it.value } },
                "the requests are the same, header for header (no If-None-Match)",
            )
            sent(enableCache = true)
            assertEquals(2, warnings.size, "a second client warns once more")
        } finally {
            SdkWarnings.sink = saved
        }
    }
}
