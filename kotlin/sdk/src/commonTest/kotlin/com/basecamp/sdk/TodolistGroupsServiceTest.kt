package com.basecamp.sdk

import com.basecamp.sdk.generated.services.CreateTodolistGroupBody
import com.basecamp.sdk.generated.services.RepositionTodolistGroupBody
import com.basecamp.sdk.generated.services.UngroupTodolistGroupOptions
import com.basecamp.sdk.generated.services.UpdateTodolistGroupBody
import com.basecamp.sdk.generated.todolistGroups
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull

/**
 * `GET /todolists/{todolistId}/groups.json` and its create sibling.
 *
 * BC3 has no group model: `todolists/groups/{index,show}.json.jbuilder` render
 * `todolists/_todolist.json.jbuilder`, so these operations answer with the same
 * flat `Todolist` shape a list does — including `description` and
 * `description_attachments`, which the pre-#544 group projection modelled away.
 * A group is discriminated structurally, by `group_position_url` standing in
 * for `groups_url`, never by the `type` string (it is `"Todolist"` for both).
 */
class TodolistGroupsServiceTest {

    private val api = "https://3.basecampapi.com/12345/buckets/1"

    /** A group's parent is a Todolist. That, not `type`, is what differs. */
    private fun groupBody(
        id: Long,
        name: String,
        description: String,
    ): String = """{
        "id": $id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z",
        "updated_at": "2026-01-01T00:00:00Z",
        "title": "$name",
        "inherits_status": true,
        "type": "Todolist",
        "url": "$api/todolists/$id.json",
        "app_url": "https://3.basecamp.com/12345/buckets/1/todolists/$id",
        "bubble_up_url": "$api/recordings/$id/bubble_up.json",
        "parent": {"id": 2, "title": "Hardware", "type": "Todolist",
                   "url": "$api/todolists/2.json",
                   "app_url": "https://3.basecamp.com/12345/buckets/1/todolists/2"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "creator": {"id": 1, "name": "Test User"},
        "description": "$description",
        "description_attachments": [],
        "completed": false,
        "completed_ratio": "1/3",
        "position": 1,
        "name": "$name",
        "color": null,
        "group_position_url": "$api/todolists/groups/$id/position.json",
        "todos_url": "$api/todolists/$id/todos.json",
        "comments_app_url": "https://3.basecamp.com/12345/buckets/1/recordings/$id/comments"
    }"""

    private fun mockClient(body: String, totalCount: String? = null): BasecampClient {
        val engine = MockEngine { _ ->
            respond(
                content = body,
                status = HttpStatusCode.OK,
                headers = headers {
                    append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
                    totalCount?.let { append("X-Total-Count", it) }
                },
            )
        }
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    /**
     * The list response is an ARRAY of the flat to-do list shape, and every
     * element carries its own description. Before #544 this operation was typed
     * to a group-only projection that modelled no description at all, so the
     * field was unreachable through the SDK's own model.
     */
    @Test
    fun listDecodesAnArrayOfTheFlatTodolistShape() = runTest {
        val body = "[${groupBody(7, "Phase 1", "<div>Phase one hardware work</div>")}," +
            "${groupBody(8, "Phase 2", "")}]"
        val client = mockClient(body, totalCount = "2")

        val groups = client.forAccount("12345").todolistGroups.list(todolistId = 2)

        assertEquals(2, groups.size)
        assertEquals(2L, groups.meta.totalCount)

        val first = groups[0]
        assertEquals("Phase 1", first.name)
        assertEquals("<div>Phase one hardware work</div>", first.description)
        assertEquals(emptyList(), first.descriptionAttachments)
        assertEquals("Todolist", first.type)
        assertEquals("$api/todolists/groups/7/position.json", first.groupPositionUrl)
        assertNull(first.groupsUrl, "a group's parent is a Todolist, so it has no groups_url")
        assertNull(first.color)

        // "" is a real value, not an absence: BC3's format_api_content renders
        // a blank rich text as "" and never as JSON null.
        assertEquals("", groups[1].description)
        assertEquals("Phase 2", groups[1].name)

        client.close()
    }

    /** Create answers with the same flat shape the list does. */
    @Test
    fun createDecodesIntoTheTodolistShape() = runTest {
        val client = mockClient(groupBody(7, "Phase 1", "<div>Phase one hardware work</div>"))

        val group = client.forAccount("12345").todolistGroups
            .create(todolistId = 2, body = CreateTodolistGroupBody(name = "Phase 1"))

        assertEquals(7L, group.id)
        assertEquals("Phase 1", group.name)
        assertEquals("<div>Phase one hardware work</div>", group.description)
        assertEquals("$api/todolists/groups/7/position.json", group.groupPositionUrl)
        assertNull(group.groupsUrl)

        client.close()
    }

    /**
     * Ungroup shares its route with the plain DELETE that archives a group
     * with its to-dos still in it; only `ungroup=true` tells BC3 to dissolve
     * it. The literal in the URI must reach the wire as a real query
     * parameter, not as an escaped `%3F` inside the path.
     */
    @Test
    fun ungroupSendsUngroupTrueAsAQueryParameter() = runTest {
        var captured: Url? = null
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                captured = request.url
                assertEquals(HttpMethod.Delete, request.method)
                respond(content = "", status = HttpStatusCode.NoContent)
            }
        }

        client.forAccount("12345").todolistGroups.ungroupTodolistGroup(todolistId = 2, groupId = 7)

        val url = captured!!
        assertEquals("/12345/todolists/2/groups/7.json", url.encodedPath)
        assertEquals("true", url.parameters["ungroup"])
        assertFalse("%3F" in url.toString(), "the query literal was escaped into the path: $url")
        client.close()
    }

    /** parent_id joins the literal in one query: a second ? would leave it inside the ungroup value. */
    @Test
    fun ungroupSendsParentIdBesideTheLiteral() = runTest {
        var captured: Url? = null
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                captured = request.url
                respond(content = "", status = HttpStatusCode.NoContent)
            }
        }

        client.forAccount("12345").todolistGroups.ungroupTodolistGroup(
            todolistId = 2,
            groupId = 7,
            options = UngroupTodolistGroupOptions(parentId = 9),
        )

        val url = captured!!
        assertEquals("/12345/todolists/2/groups/7.json", url.encodedPath)
        assertEquals("true", url.parameters["ungroup"])
        assertEquals("9", url.parameters["parent_id"])
        assertEquals(setOf("ungroup", "parent_id"), url.parameters.names())
        client.close()
    }

    @Test
    fun ungroupNotFoundThrows() = runTest {
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine {
                respond(
                    content = """{"error":"Not found"}""",
                    status = HttpStatusCode.NotFound,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("12345").todolistGroups.ungroupTodolistGroup(todolistId = 2, groupId = 7)
        }
        client.close()
    }

    /**
     * One PUT to the group's own route. A color alone must not bring the name
     * along: BC3 rebuilds the group from a name and erases its description.
     */
    @Test
    fun groupWritesSendOnlyWhatTheyAreGiven() = runTest {
        val sent = mutableListOf<String>()
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                val text = (request.body as io.ktor.http.content.TextContent).text
                sent += "${request.method.value} ${request.url.encodedPath} $text"
                respond(
                    groupBody(7, "Phase 1", ""),
                    HttpStatusCode.OK,
                    headersOf(HttpHeaders.ContentType, "application/json"),
                )
            }
        }
        val groups = client.forAccount("12345").todolistGroups

        assertEquals("Phase 1", groups.update(1, 2, 7, UpdateTodolistGroupBody(color = "green")).name)
        groups.update(1, 2, 7, UpdateTodolistGroupBody(color = ""))
        groups.create(2, CreateTodolistGroupBody(name = "Phase 1", color = "green"))
        groups.reposition(7, RepositionTodolistGroupBody(position = 1, parentId = 9))

        assertEquals(
            listOf(
                """PUT /12345/buckets/1/todolists/2/groups/7.json {"color":"green"}""",
                """PUT /12345/buckets/1/todolists/2/groups/7.json {"color":""}""",
                """POST /12345/todolists/2/groups.json {"name":"Phase 1","color":"green"}""",
                """PUT /12345/todolists/groups/7/position.json {"position":1,"parent_id":9}""",
            ),
            sent,
        )
        client.close()
    }

    @Test
    fun updateNotFoundThrows() = runTest {
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { respond("", HttpStatusCode.NotFound) }
        }
        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("12345").todolistGroups.update(1, 2, 999, UpdateTodolistGroupBody(color = "green"))
        }
        client.close()
    }
}
