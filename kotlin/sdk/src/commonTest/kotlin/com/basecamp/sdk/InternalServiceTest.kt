package com.basecamp.sdk

import com.basecamp.sdk.generated.`internal`
import com.basecamp.sdk.generated.services.GetNavigationPingsOptions
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull

/**
 * The Internal service: operations only first-party clients (Basecamp's own
 * apps and CLI) may call. Personal access tokens and third-party OAuth clients
 * are refused with 404. Both operations answer inline
 * envelopes the Kotlin generator leaves as `JsonElement`, so these tests pin
 * the request and read the envelope's keys.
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
            .jsonObject

        val unread = nav["unreads"]!!.jsonArray.single().jsonObject
        assertEquals(2085958600L, unread["id"]!!.jsonPrimitive.long)
        assertEquals(3, unread["unread_count"]!!.jsonPrimitive.int)
        assertEquals("Ship it Friday?", unread["text_excerpt"]!!.jsonPrimitive.content)
        val recent = nav["recents"]!!.jsonArray.single().jsonObject
        assertEquals(2085958601L, recent["id"]!!.jsonPrimitive.long)
        assertFalse("unread_count" in recent, "a recent Ping carries no unread_count")
        client.close()
    }

    @Test
    fun navigationPingsSendsNoLimitByDefault() = runTest {
        val client = mockClient { request ->
            assertNull(request.url.parameters["limit"])
            respond(content = """{"unreads": []}""", status = HttpStatusCode.OK, headers = jsonHeaders())
        }

        val nav = client.forAccount("195539477").`internal`.navigationPings().jsonObject

        assertEquals(0, nav["unreads"]!!.jsonArray.size)
        assertNull(nav["recents"], "recents is absent when there are none")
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
                         "bucket": {"id": 2085958499, "name": "Launch"}, "priority_recording_id": 9007199254741101}
                    ],
                    "non_priorities": [
                        {"id": 9007199254741002, "type": "Kanban::Card", "content": "Review pricing page",
                         "bucket": {"id": 2085958499, "name": "Launch"}}
                    ]
                }""",
                status = HttpStatusCode.OK,
                headers = jsonHeaders(),
            )
        }

        val nav = client.forAccount("195539477").`internal`.navigationAssignments().jsonObject

        val priority = nav["priorities"]!!.jsonArray.single().jsonObject
        assertEquals(9007199254741001L, priority["id"]!!.jsonPrimitive.long)
        assertEquals(9007199254741101L, priority["priority_recording_id"]!!.jsonPrimitive.long)
        val other = nav["non_priorities"]!!.jsonArray.single().jsonObject
        assertEquals("Kanban::Card", other["type"]!!.jsonPrimitive.content)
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
}
