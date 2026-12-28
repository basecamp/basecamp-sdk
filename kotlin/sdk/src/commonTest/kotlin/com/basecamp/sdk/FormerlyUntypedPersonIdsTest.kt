package com.basecamp.sdk

import com.basecamp.sdk.generated.gauges
import com.basecamp.sdk.generated.myAssignments
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.people
import com.basecamp.sdk.generated.services.ListGaugeNeedlesOptions
import com.basecamp.sdk.generated.services.UpdateProjectClientAccessBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

/**
 * Sentinel person ids inside responses the SDK used to return untyped.
 *
 * These operations answered a bare `JsonElement`, and the generated service
 * rewrote the parsed tree with `normalizePersonIds` so a sentinel id read as
 * the number 0 plus `system_label`. They now decode into models, so the
 * label comes from `Person`'s own one-pass serializer, as it does for every
 * other typed read. These pin that the move kept the contract: a sentinel
 * becomes id 0 with its `system_label` (a spoofed label on the wire is
 * replaced), and a numeric string becomes its number with no label.
 */
class FormerlyUntypedPersonIdsTest {

    private val accountId = "999999999"
    private val projectId = 2085958500L

    private fun client(body: String) = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine { _ ->
            respond(
                content = body,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
    }

    private fun needle(id: Long, creator: String) = """{"id": $id, "type": "Gauge::Needle", "position": 72,
        "created_at": "2026-11-30T09:00:00.000Z", "updated_at": "2026-11-30T09:00:00.000Z",
        "description_attachments": [], "comment_count": 0,
        "creator": $creator}"""

    private val sentinel = """{"id": "basecamp", "name": "Basecamp", "personable_type": "LocalPerson", "system_label": "spoofed"}"""
    private val numericString = """{"id": "007", "name": "Bond", "personable_type": "User"}"""

    @Test
    fun aPaginatedListLabelsASentinelCreator() = runTest {
        val needles = client("[${needle(1, sentinel)}]")
            .forAccount(accountId).gauges.listGaugeNeedles(projectId, ListGaugeNeedlesOptions())

        val creator = needles[0].creator!!
        assertEquals(0L, creator.id)
        assertEquals("basecamp", creator.systemLabel)
    }

    @Test
    fun aPageReadLabelsASentinelCreatorLikeItsWalk() = runTest {
        val body = "[${needle(1, sentinel)}, ${needle(2, numericString)}]"

        val page = client(body).forAccount(accountId).gauges.listGaugeNeedlesPage(projectId)

        assertEquals(0L, page.items[0].creator!!.id)
        assertEquals("basecamp", page.items[0].creator!!.systemLabel)
        assertEquals(7L, page.items[1].creator!!.id)
        assertNull(page.items[1].creator!!.systemLabel)
    }

    @Test
    fun anEnvelopeLabelsNestedPeople() = runTest {
        val body = """{"bubble_ups_count": 0, "scheduled_bubble_ups_count": 0,
            "unreads": [{"id": 5, "created_at": "2026-11-30T09:00:00.000Z", "updated_at": "2026-11-30T09:00:00.000Z",
            "section": "inbox", "unread_count": 0, "readable_sgid": "s", "readable_identifier": "r", "title": "T", "type": "Message", "icon_type": "message",
            "bucket_name": "B", "app_url": "https://3.basecamp.com/1", "unread_url": "https://3.basecampapi.com/1/my/unreads/s.json", "bookmark_url": "https://3.basecampapi.com/1/my/bookmarks/s.json", "subscribed": true,
            "creator": {"id": "campfire", "name": "Campfire", "personable_type": "LocalPerson"},
            "participants": [$numericString]}], "reads": [], "memories": [], "bubble_ups": []}"""

        val readings = client(body).forAccount(accountId).myNotifications.myNotifications()

        val unread = readings.unreads.single()
        assertEquals(0L, unread.creator.id)
        assertEquals("campfire", unread.creator.systemLabel)
        val participant = unread.participants!!.single()
        assertEquals(7L, participant.id)
        assertNull(participant.systemLabel)
    }

    @Test
    fun aPeopleResultLabelsBothIdForms() = runTest {
        val body = """{"granted": [$sentinel, $numericString], "revoked": [{"id": 1049715914, "name": "Victor Cooper", "personable_type": "User"}]}"""

        val result = client(body).forAccount(accountId).people
            .updateProjectClientAccess(projectId, UpdateProjectClientAccessBody(grant = listOf(7)))

        val granted = result.granted!!
        assertEquals(0L, granted[0].id)
        assertEquals("basecamp", granted[0].systemLabel)
        assertEquals(7L, granted[1].id)
        assertNull(granted[1].systemLabel)
        assertEquals(1049715914L, result.revoked!!.single().id)
    }

    /** One My Assignments row, whole, so only the assignee under test can fail it. */
    private fun assignment(assigneeId: String) = """{"id": 9007199254741001, "app_url": "", "content": "Draft",
        "starts_on": null, "due_on": null, "completed": false, "type": "todo",
        "bucket": {"id": 1, "name": "P", "app_url": ""}, "parent": {"id": 2, "title": "L", "app_url": ""},
        "comments_count": 0, "has_description": false, "children": [],
        "assignees": [{"id": $assigneeId, "name": "Victor Cooper", "avatar_url": "https://example.com/a.png"}]}"""

    /**
     * An assignee is not a `Person`: bc3's `_assignable` partial renders a
     * plain integer id with no `personable_type`, read as an int64 as in Swift
     * and the reference (SPEC.md "Person Ids Off the Wire"). The tree rewrite
     * never touched it either, since it keys on `personable_type`. So a number
     * decodes, and a sentinel is refused rather than read as the system actor.
     */
    @Test
    fun anAssignmentAssigneeIdIsAnInteger() = runTest {
        fun assignments(assigneeId: String) =
            """{"priorities": [${assignment(assigneeId)}], "non_priorities": []}"""

        val read = client(assignments("1049715914")).forAccount(accountId).myAssignments.myAssignments()
        assertEquals(1049715914L, read.priorities!!.single().assignees!!.single().id)

        assertFailsWith<BasecampException> {
            client(assignments("\"basecamp\"")).forAccount(accountId).myAssignments.myAssignments()
        }
    }

    @Test
    fun completedAssignmentsDecodeAsAList() = runTest {
        val done = client("[${assignment("1049715914")}]").forAccount(accountId).myAssignments.myCompletedAssignments()

        assertEquals(listOf(1049715914L), done.single().assignees!!.map { it.id })
    }
}
