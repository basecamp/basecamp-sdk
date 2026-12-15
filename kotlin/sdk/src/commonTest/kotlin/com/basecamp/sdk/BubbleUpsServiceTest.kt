package com.basecamp.sdk

import com.basecamp.sdk.generated.bubbleUps
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.time.Instant

/**
 * GetBubbleUp (BC3 #15046). Bodies are the keys and values of
 * `spec/fixtures/bubble_ups/get.json` and `get-scheduled.json`: `commonTest`
 * has no filesystem.
 */
class BubbleUpsServiceTest {

    private fun mockClient(handler: MockRequestHandler): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine(handler)
        }

    private fun jsonHeaders() = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    @Test
    fun getBubbleUpReadsANullBubbleUpAt() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/12345/recordings/900/bubble_up.json", request.url.encodedPath)
            respond("""{"bubbled": false, "bubble_up_at": null}""", HttpStatusCode.OK, jsonHeaders())
        }

        val status = client.forAccount("12345").bubbleUps.getBubbleUp(900L)

        assertFalse(status.bubbled)
        assertNull(status.bubbleUpAt)
        client.close()
    }

    @Test
    fun getBubbleUpReadsAScheduledTime() = runTest {
        val client = mockClient {
            respond("""{"bubbled": false, "bubble_up_at": "2026-12-16T08:00:00Z"}""", HttpStatusCode.OK, jsonHeaders())
        }

        val status = client.forAccount("12345").bubbleUps.getBubbleUp(900L)

        assertFalse(status.bubbled)
        assertEquals(Instant.parse("2026-12-16T08:00:00Z"), status.bubbleUpAt)
        client.close()
    }

    @Test
    fun getBubbleUpMapsNotFound() = runTest {
        val client = mockClient { respond("""{"error":"Not found"}""", HttpStatusCode.NotFound, jsonHeaders()) }
        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("12345").bubbleUps.getBubbleUp(999L)
        }
        client.close()
    }
}
