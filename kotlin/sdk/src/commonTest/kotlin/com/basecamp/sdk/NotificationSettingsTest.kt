package com.basecamp.sdk

import com.basecamp.sdk.generated.models.NotificationSettingsState
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.services.SnoozeMyNotificationsBody
import com.basecamp.sdk.generated.services.UpdateMyNotificationSettingsBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import io.ktor.http.content.TextContent
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The current user's notification settings, a different route from the feed. */
class NotificationSettingsTest {

    private val settings = """{"state": "on", "hide_badge_counts": false, "sort_pings_first": true}"""

    private val snoozed = """{
        "state": "snoozed",
        "hide_badge_counts": true,
        "sort_pings_first": false,
        "refresh_in": 5400,
        "refresh_at": "2026-12-01T15:30:00.000Z"
    }"""

    private fun mockClient(handler: MockRequestHandler): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine(handler)
        }

    private fun jsonHeaders() = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    @Test
    fun readsSettingsWithNoSnoozeRunning() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/12345/my/notifications.json", request.url.encodedPath)
            respond(settings, HttpStatusCode.OK, jsonHeaders())
        }

        val result = client.forAccount("12345").myNotifications.myNotificationSettings()

        assertEquals(NotificationSettingsState.ON, result.state)
        assertFalse(result.hideBadgeCounts)
        assertTrue(result.sortPingsFirst)
        assertNull(result.refreshIn)
        assertNull(result.refreshAt)
        client.close()
    }

    @Test
    fun readsWhenASnoozeEnds() = runTest {
        val client = mockClient { respond(snoozed, HttpStatusCode.OK, jsonHeaders()) }

        val result = client.forAccount("12345").myNotifications.myNotificationSettings()

        assertEquals(NotificationSettingsState.SNOOZED, result.state)
        assertEquals(5400, result.refreshIn)
        assertNotNull(result.refreshAt)
        client.close()
    }

    @Test
    fun updateSendsFalse() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Put, request.method)
            assertEquals("/12345/my/notifications.json", request.url.encodedPath)
            val body = Json.parseToJsonElement((request.body as TextContent).text).jsonObject
            assertEquals(setOf("sort_pings_first"), body.keys)
            assertFalse(body.getValue("sort_pings_first").jsonPrimitive.boolean)
            respond(snoozed, HttpStatusCode.OK, jsonHeaders())
        }

        val result = client.forAccount("12345").myNotifications
            .updateMyNotificationSettings(UpdateMyNotificationSettingsBody(sortPingsFirst = false))

        assertFalse(result.sortPingsFirst)
        client.close()
    }

    @Test
    fun enablePostsAndReturnsTheSettings() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertEquals("/12345/my/notifications.json", request.url.encodedPath)
            respond(settings, HttpStatusCode.OK, jsonHeaders())
        }

        val result = client.forAccount("12345").myNotifications.enableMyNotifications()

        assertEquals(NotificationSettingsState.ON, result.state)
        client.close()
    }

    @Test
    fun disableDeletesAndDecodesThe200Body() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Delete, request.method)
            assertEquals("/12345/my/notifications.json", request.url.encodedPath)
            respond(
                """{"state": "off_by_choice", "hide_badge_counts": false, "sort_pings_first": true}""",
                HttpStatusCode.OK,
                jsonHeaders(),
            )
        }

        val result = client.forAccount("12345").myNotifications.disableMyNotifications()

        assertEquals(NotificationSettingsState.OFF_BY_CHOICE, result.state)
        assertNull(result.refreshIn)
        client.close()
    }

    @Test
    fun enableForbiddenIsAForbiddenError() = runTest {
        val client = mockClient { respond("", HttpStatusCode.Forbidden) }

        assertFailsWith<BasecampException.Forbidden> {
            client.forAccount("12345").myNotifications.enableMyNotifications()
        }
        client.close()
    }

    @Test
    fun disableForbiddenIsAForbiddenError() = runTest {
        val client = mockClient { respond("", HttpStatusCode.Forbidden) }

        assertFailsWith<BasecampException.Forbidden> {
            client.forAccount("12345").myNotifications.disableMyNotifications()
        }
        client.close()
    }

    @Test
    fun snoozeSendsTheDuration() = runTest {
        for (duration in listOf(5400, 0)) {
            val client = mockClient { request ->
                assertEquals(HttpMethod.Put, request.method)
                assertEquals("/12345/my/notifications/snooze.json", request.url.encodedPath)
                val body = Json.parseToJsonElement((request.body as TextContent).text).jsonObject
                assertEquals(setOf("duration"), body.keys)
                assertEquals(duration, body.getValue("duration").jsonPrimitive.int)
                respond(snoozed, HttpStatusCode.OK, jsonHeaders())
            }

            val result = client.forAccount("12345").myNotifications
                .snoozeMyNotifications(SnoozeMyNotificationsBody(duration = duration))

            assertEquals(NotificationSettingsState.SNOOZED, result.state)
            assertEquals(5400, result.refreshIn)
            client.close()
        }
    }

    @Test
    fun snoozeForbiddenIsAForbiddenError() = runTest {
        val client = mockClient { respond("", HttpStatusCode.Forbidden) }

        assertFailsWith<BasecampException.Forbidden> {
            client.forAccount("12345").myNotifications.snoozeMyNotifications(SnoozeMyNotificationsBody(duration = 3600))
        }
        client.close()
    }

    @Test
    fun unauthorizedIsAnAuthError() = runTest {
        val client = mockClient { respond("", HttpStatusCode.Unauthorized) }

        assertFailsWith<BasecampException.Auth> {
            client.forAccount("12345").myNotifications.myNotificationSettings()
        }
        client.close()
    }
}
