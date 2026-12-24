package com.basecamp.sdk

import com.basecamp.sdk.generated.calendars
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.schedules
import com.basecamp.sdk.generated.services.CreateScheduleEntryBody
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandler
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * The reading and ping fields bc3 serves on the Hey! menu, read through the
 * shared `spec/fixtures/my_notifications/get.json`, and `time_zone_name` on a
 * schedule entry create. The typed Notification is what would drop a field
 * the spec leaves out, so this decodes through it. JVM-only because
 * `commonTest` has no filesystem.
 */
class NotificationFieldsTest {

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    private fun fixture(path: String): String = File(repoRoot(), "spec/fixtures/$path").readText()

    private fun jsonHeaders() = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    private fun client(handler: MockRequestHandler): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine(handler)
        }

    @Test
    fun readsIconTypeAndAPingsAvatarUrl() = runTest {
        val client = client { respond(fixture("my_notifications/get.json"), HttpStatusCode.OK, jsonHeaders()) }

        val result = client.forAccount("195539477").myNotifications.myNotifications()
        val (message, event, direct, group) = result.unreads

        assertEquals("message", message.iconType)
        assertNull(message.avatarUrl)
        assertEquals("Event", event.type)
        assertEquals("todo_scheduled", event.iconType)
        assertEquals("chat", direct.iconType)
        assertEquals(false, direct.named)
        assertEquals(direct.participants?.single()?.avatarUrl, direct.avatarUrl)
        assertNotNull(direct.avatarUrl)
        assertEquals(true, group.named)
        assertEquals(group.imageUrl, group.avatarUrl)
        assertEquals(2, group.participants?.size)
        assertEquals("message", result.bubbleUps.first().iconType)
        client.close()
    }

    @Test
    fun readsALinkAnnouncementsExternalUrl() = runTest {
        val body = fixture("my_notifications/get.json")
        val list = Json.parseToJsonElement(body).jsonObject.getValue("bubble_ups").toString()
        val client = client { request ->
            val content = if (request.url.encodedPath.endsWith("/bubble_ups.json")) list else body
            respond(content, HttpStatusCode.OK, jsonHeaders())
        }
        val notifications = client.forAccount("195539477").myNotifications

        for (items in listOf(notifications.myNotifications().bubbleUps, notifications.bubbleUps())) {
            val (message, link) = items
            assertEquals("Bulletin", link.type)
            assertEquals("https://37signals.com/", link.externalUrl)
            assertNull(message.externalUrl)
        }
        client.close()
    }

    /** An announcement's sender is built into Basecamp, and its id is a word. */
    @Test
    fun readsAnAnnouncementFromASenderWithAWordForAnId() = runTest {
        val fixture = fixture("my_notifications/get.json")
        val body = fixture.replace("\"id\": 0,", "\"id\": \"bulletins\",")
        assertNotEquals(fixture, body)
        val client = client { respond(body, HttpStatusCode.OK, jsonHeaders()) }

        val announcement = client.forAccount("195539477").myNotifications.myNotifications().bubbleUps.last()
        assertEquals(0L, announcement.creator.id)
        assertEquals("bulletins", announcement.creator.systemLabel)
        assertEquals("Basecamp", announcement.creator.name)
        client.close()
    }

    @Test
    fun readsACalendarWithNoColor() = runTest {
        val calendar = """{"id":1,"type":"Calendar","name":"Honcho","color":null,"created_at":"2026-05-28T17:22:22Z",
            "updated_at":"2026-05-28T17:22:22Z","url":"u","app_url":"a","schedule_url":"s"}"""
        val client = client { respond(calendar, HttpStatusCode.OK, jsonHeaders()) }

        assertNull(client.forAccount("195539477").calendars.getCalendar(1).color)
        client.close()
    }

    @Test
    fun readsWhatBasecampSendsOnAPreviewableAttachment() = runTest {
        val client = client { respond(fixture("my_notifications/get.json"), HttpStatusCode.OK, jsonHeaders()) }

        val result = client.forAccount("195539477").myNotifications.myNotifications()
        val (logo, video) = assertNotNull(result.unreads.first().previewableAttachments)

        val key = "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff"
        assertEquals("The new logo", logo.caption)
        assertEquals(1281L, logo.byteSize)
        assertEquals("https://3.basecampapi.com/195539477/blobs/$key/download/company-logo.png", logo.downloadUrl)
        assertEquals("https://preview.3.basecamp.com/195539477/blobs/$key/previews/full", logo.previewUrl)
        assertEquals("https://preview.3.basecamp.com/195539477/blobs/$key/previews/card", logo.thumbnailUrl)
        assertEquals(true, logo.previewable)
        assertNull(logo.processingPreview)
        assertNotNull(logo.sgid)
        assertEquals(logo.sgid, logo.attachableSgid)
        assertEquals("https://upload.3.basecamp.com/195539477/attachments/${logo.sgid}.json", logo.statusUrl)
        assertEquals(key, logo.key)
        assertNull(video.caption)
        assertEquals(true, video.processingPreview)
        client.close()
    }

    @Test
    fun createSendsTimeZoneNameOnlyWhenSet() = runTest {
        val bodies = mutableListOf<String>()
        val client = client { request ->
            bodies += request.body.toByteArray().decodeToString()
            respond(fixture("schedules/entry_get.json"), HttpStatusCode.Created, jsonHeaders())
        }
        val schedules = client.forAccount("195539477").schedules

        schedules.createEntry(
            1069479338,
            CreateScheduleEntryBody(
                summary = "Standup",
                startsAt = "2026-03-02T15:00:00Z",
                endsAt = "2026-03-02T15:15:00Z",
                recurrenceSchedule = buildJsonObject { put("frequency", "every_week") },
                timeZoneName = "America/Chicago",
            ),
        )
        schedules.createEntry(
            1069479338,
            CreateScheduleEntryBody(summary = "Standup", startsAt = "2026-03-02T15:00:00Z", endsAt = "2026-03-02T15:15:00Z"),
        )

        val (withZone, withoutZone) = bodies.map { Json.parseToJsonElement(it).jsonObject }
        assertEquals("America/Chicago", withZone.getValue("time_zone_name").jsonPrimitive.content)
        assertFalse("time_zone_name" in withoutZone)
        client.close()
    }
}
