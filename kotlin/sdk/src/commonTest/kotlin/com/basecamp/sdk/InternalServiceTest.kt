package com.basecamp.sdk

import com.basecamp.sdk.generated.`internal`
import com.basecamp.sdk.generated.models.DevicePlatform
import com.basecamp.sdk.generated.services.CreateDeviceBody
import com.basecamp.sdk.generated.services.CreateReplyBody
import com.basecamp.sdk.generated.services.GetNavigationPingsOptions
import com.basecamp.sdk.generated.services.UpdateDeviceBody
import io.ktor.http.content.TextContent
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

/**
 * The Internal service: operations only first-party clients (Basecamp's own
 * apps and CLI) may call. Personal access tokens and third-party OAuth clients
 * are refused with 404 (401 for the device operations). Both operations answer object envelopes, decoded into
 * their `*ResponseContent` models, so these tests pin the request and read the
 * decoded members.
 */
class InternalServiceTest {

    private fun mockClient(handler: MockRequestHandler): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine(handler)
        }

    private fun jsonHeaders() = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    private fun pingJson(id: Long, title: String, named: Boolean, campfireId: Long, extra: String) = """{
        "id": $id,
        "created_at": "2026-11-30T09:00:00.000Z",
        "updated_at": "2026-12-01T14:05:00.000Z",
        "title": "$title",
        "named": $named,
        "avatar_url": "https://3.basecamp-static.com/195539477/circles/$id/avatar",
        "url": "https://3.basecampapi.com/195539477/circles/$id",
        "app_url": "https://3.basecamp.com/195539477/circles/$id",
        "bookmark_url": "https://3.basecampapi.com/195539477/my/bookmarks/BAh7.json",
        "room_url": "https://3.basecampapi.com/195539477/buckets/$id/chats/$campfireId.json",
        "links": {
            "lines": "https://3.basecampapi.com/195539477/buckets/$id/chats/$campfireId/lines.json",
            "files": "https://3.basecampapi.com/195539477/buckets/$id/chats/$campfireId/uploads.json"
        },
        "people": [{"id": 1049715914, "name": "Victor Cooper"}],
        $extra
    }"""

    private val unreadExtra = """
        "unread_count": 3,
        "unread_at": "2026-12-01T14:05:00.000Z",
        "read_at": "2026-12-01T10:00:00.000Z",
        "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
        "text_excerpt": "Ship it Friday?",
        "text_excerpt_author": {"id": 1049715914, "name": "Victor Cooper"}
    """

    private val recentExtra = """
        "text_excerpt": "Thanks!",
        "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json"
    """

    @Test
    fun navigationPingsReadsUnreadsAndRecents() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/195539477/my/navigation/pings.json", request.url.encodedPath)
            assertEquals("5", request.url.parameters["limit"])
            respond(
                content = """{
                    "unreads": [${pingJson(2085958600, "Launch crew", true, 1069479600, unreadExtra)}],
                    "recents": [${pingJson(2085958601, "Cheryl Walters", false, 1069479601, recentExtra)}]
                }""",
                status = HttpStatusCode.OK,
                headers = jsonHeaders(),
            )
        }

        val nav = client.forAccount("195539477").`internal`
            .navigationPings(GetNavigationPingsOptions(limit = 5))

        val unread = nav.unreads.single()
        assertEquals(2085958600L, unread.id)
        assertEquals(3, unread.unreadCount)
        assertEquals("Ship it Friday?", unread.textExcerpt)
        assertEquals(1049715914L, unread.textExcerptAuthor?.id)
        val recent = nav.recents!!.single()
        assertEquals(2085958601L, recent.id)
        assertEquals("Thanks!", recent.textExcerpt)
        client.close()
    }

    @Test
    fun navigationPingsSendsNoLimitByDefault() = runTest {
        val client = mockClient { request ->
            assertNull(request.url.parameters["limit"])
            respond(content = """{"unreads": []}""", status = HttpStatusCode.OK, headers = jsonHeaders())
        }

        val nav = client.forAccount("195539477").`internal`.navigationPings()

        assertEquals(0, nav.unreads.size)
        assertNull(nav.recents, "recents is absent when there are none")
        client.close()
    }

    @Test
    fun navigationPingsMapsDisabledPingsToForbidden() = runTest {
        val client = mockClient {
            respond(
                content = """{"error":"Pings have been disabled"}""",
                status = HttpStatusCode.Forbidden,
                headers = jsonHeaders(),
            )
        }
        assertFailsWith<BasecampException.Forbidden> { client.forAccount("195539477").`internal`.navigationPings() }
        client.close()
    }

    @Test
    fun navigationAssignmentsReadsPrioritiesAndNonPriorities() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/195539477/my/navigation/assignment.json", request.url.encodedPath)
            respond(
                content = """{
                    "priorities": [
                        {"id": 9007199254741001, "type": "Todo", "content": "Draft the launch post", "due_on": "2026-12-05",
                         "app_url": "https://3.basecamp.com/195539477/buckets/2085958499/recordings/1", "completed": false,
                         "assignees": [], "comments_count": 0, "has_description": false, "children": [],
                         "parent": {"id": 1069479399, "title": "Launch", "app_url": "https://3.basecamp.com/195539477/buckets/2085958499/recordings/2"},
                         "bucket": {"id": 2085958499, "name": "Launch", "app_url": "https://3.basecamp.com/195539477/projects/2085958499"}, "priority_recording_id": 9007199254741101}
                    ],
                    "non_priorities": [
                        {"id": 9007199254741002, "type": "Kanban::Card", "content": "Review pricing page",
                         "app_url": "https://3.basecamp.com/195539477/buckets/2085958499/recordings/1", "completed": false,
                         "assignees": [], "comments_count": 0, "has_description": false, "children": [],
                         "parent": {"id": 1069479399, "title": "Launch", "app_url": "https://3.basecamp.com/195539477/buckets/2085958499/recordings/2"},
                         "bucket": {"id": 2085958499, "name": "Launch", "app_url": "https://3.basecamp.com/195539477/projects/2085958499"}}
                    ]
                }""",
                status = HttpStatusCode.OK,
                headers = jsonHeaders(),
            )
        }

        val nav = client.forAccount("195539477").`internal`.navigationAssignments()

        val priority = nav.priorities.single()
        assertEquals(9007199254741001L, priority.id)
        assertEquals(9007199254741101L, priority.priorityRecordingId)
        assertEquals("2026-12-05", priority.dueOn.toString())
        val other = nav.nonPriorities.single()
        assertEquals("Kanban::Card", other.type)
        client.close()
    }

    /** A client that is not one of Basecamp's own is refused with 404. */
    @Test
    fun navigationAssignmentsMapsARefusedClientToNotFound() = runTest {
        val client = mockClient {
            respond(content = """{"error":"Not found"}""", status = HttpStatusCode.NotFound, headers = jsonHeaders())
        }
        val e = assertFailsWith<BasecampException.NotFound> {
            client.forAccount("195539477").`internal`.navigationAssignments()
        }
        assertEquals(404, e.httpStatus)
        client.close()
    }

    // Device registration (Internal::DevicesController). Unlike the navigation
    // reads, bc3 refuses a client it does not trust with 401, not 404.

    private val deviceJson = """{
        "id": 1069479901,
        "user_id": 1049715920,
        "name": "Annie's iPhone",
        "platform": "ios",
        "token": "apns-device-token",
        "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
        "created_at": "2026-11-30T09:00:00.000Z",
        "updated_at": "2026-12-01T14:05:00.000Z"
    }"""

    @Test
    fun createDevicePostsAFlatBodyAndDecodesTheDevice() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertEquals("/195539477/internal/devices.json", request.url.encodedPath)
            val sent = Json.parseToJsonElement((request.body as TextContent).text).jsonObject
            assertEquals(setOf("name", "token", "platform", "uuid"), sent.keys, "flat, with no device wrapper")
            assertEquals("ios", sent["platform"]?.jsonPrimitive?.content)
            respond(content = deviceJson, status = HttpStatusCode.OK, headers = jsonHeaders())
        }

        val device = client.forAccount("195539477").`internal`.createDevice(
            CreateDeviceBody(
                name = "Annie's iPhone",
                token = "apns-device-token",
                platform = DevicePlatform.IOS,
                uuid = "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
            )
        )

        assertEquals(1069479901L, device.id)
        assertEquals(1049715920L, device.userId)
        assertEquals(DevicePlatform.IOS, device.platform)
        assertEquals("7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77", device.uuid)
        client.close()
    }

    /** A client bc3 does not trust is refused with 401 here, not 404. */
    @Test
    fun createDeviceMapsAnUntrustedClientToAuth() = runTest {
        val client = mockClient { respond(content = "", status = HttpStatusCode.Unauthorized) }
        assertFailsWith<BasecampException.Auth> {
            client.forAccount("195539477").`internal`.createDevice(
                CreateDeviceBody(name = "Annie's iPhone", token = "t", platform = DevicePlatform.IOS, uuid = "u")
            )
        }
        client.close()
    }

    @Test
    fun deviceDecodesALegacyRowWithoutPlatformOrUuid() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/195539477/internal/devices/1069479901.json", request.url.encodedPath)
            respond(
                content = deviceJson.replace("\"ios\"", "null").replace("\"7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77\"", "null"),
                status = HttpStatusCode.OK,
                headers = jsonHeaders(),
            )
        }

        val device = client.forAccount("195539477").`internal`.device(1069479901L)

        assertEquals("Annie's iPhone", device.name)
        assertNull(device.platform)
        assertNull(device.uuid)
        client.close()
    }

    @Test
    fun updateDevicePutsOnlyTheMembersGiven() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Put, request.method)
            assertEquals("/195539477/internal/devices/1069479901.json", request.url.encodedPath)
            val sent = Json.parseToJsonElement((request.body as TextContent).text).jsonObject
            assertEquals(setOf("token"), sent.keys)
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("195539477").`internal`.updateDevice(1069479901L, UpdateDeviceBody(token = "fresh-token"))
        client.close()
    }

    @Test
    fun deleteDeviceSendsDeleteAndMapsNotFound() = runTest {
        var calls = 0
        val client = mockClient { request ->
            calls++
            assertEquals(HttpMethod.Delete, request.method)
            assertEquals("/195539477/internal/devices/1069479901.json", request.url.encodedPath)
            if (calls == 1) {
                respond(content = "", status = HttpStatusCode.NoContent)
            } else {
                respond(content = """{"error":"Not found"}""", status = HttpStatusCode.NotFound, headers = jsonHeaders())
            }
        }

        client.forAccount("195539477").`internal`.deleteDevice(1069479901L)
        assertFailsWith<BasecampException.NotFound> { client.forAccount("195539477").`internal`.deleteDevice(1069479901L) }
        client.close()
    }

    @Test
    fun createReplyPostsTheContentAndMapsNotFound() = runTest {
        var calls = 0
        val client = mockClient { request ->
            calls++
            assertEquals(HttpMethod.Post, request.method)
            assertEquals("/195539477/internal/replies/1069479400.json", request.url.encodedPath)
            val sent = Json.parseToJsonElement((request.body as TextContent).text).jsonObject
            assertEquals("On my way", sent.getValue("content").jsonPrimitive.content)
            if (calls == 1) {
                respond(content = "", status = HttpStatusCode.NoContent)
            } else {
                respond(content = """{"error":"Not found"}""", status = HttpStatusCode.NotFound, headers = jsonHeaders())
            }
        }

        val internal = client.forAccount("195539477").`internal`
        internal.createReply(1069479400L, CreateReplyBody(content = "On my way"))
        assertFailsWith<BasecampException.NotFound> { internal.createReply(1069479400L, CreateReplyBody(content = "On my way")) }
        assertEquals(2, calls)
        client.close()
    }

    @Test
    fun timeZoneSuggestionReadsTheZoneToOfferOrNull() = runTest {
        val client = mockClient { request ->
            assertEquals("/195539477/my/time_zone_suggestion.json", request.url.encodedPath)
            if (request.url.parameters["device_time_zone_name"] == "Europe/London") {
                respond(
                    """{"time_zone_name": "London", "time_zone_label": "London", "current_time_zone_label": "UTC",
                        "parts_on": "2027-03-28", "difference": 3600}""",
                    HttpStatusCode.OK,
                    jsonHeaders(),
                )
            } else {
                respond("", HttpStatusCode.NoContent)
            }
        }
        val internal = client.forAccount("195539477").internal

        val suggestion = internal.timeZoneSuggestion("Europe/London")

        assertEquals("London", suggestion?.timeZoneName)
        assertEquals("2027-03-28", suggestion?.partsOn?.toString())
        assertNull(internal.timeZoneSuggestion("Etc/UTC"))
        client.close()
    }
}
