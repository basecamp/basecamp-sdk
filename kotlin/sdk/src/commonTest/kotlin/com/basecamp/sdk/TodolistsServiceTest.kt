package com.basecamp.sdk

import com.basecamp.sdk.generated.services.CreateTodolistBody
import com.basecamp.sdk.generated.services.RepositionTodolistBody
import com.basecamp.sdk.generated.services.UpdateTodolistBody
import com.basecamp.sdk.generated.services.UpdateTodolistOrGroupBody
import com.basecamp.sdk.generated.todolists
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue
import kotlin.test.fail

/**
 * The `update` / `edit` composites, the raw `replace` beside them, and the
 * decode of the one shape this route answers with.
 *
 * `GET /todolists/{id}` is polymorphic in the resource it addresses but not in
 * the JSON it returns: BC3 has no group model, and
 * `todolists/groups/{index,show}.json.jbuilder` render
 * `todolists/_todolist.json.jbuilder`, so a group is a `Todolist` — same flat
 * body, same `"type": "Todolist"`, same `description`. The structural
 * discriminator is `group_position_url` in place of `groups_url`, never the
 * type string, and these composites never look at either.
 */
class TodolistsServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private val api = "https://3.basecampapi.com/12345/buckets/1"

    /** A to-do list's parent is the project's Todoset. */
    private val todosetParent = """{"id": 3, "title": "To-dos", "type": "Todoset",
        "url": "$api/todosets/3.json", "app_url": "https://3.basecamp.com/12345/buckets/1/todosets/3"}"""

    /** A GROUP's parent is a Todolist. That, not `type`, is what differs. */
    private val todolistParent = """{"id": 7, "title": "Roadmap", "type": "Todolist",
        "url": "$api/todolists/7.json", "app_url": "https://3.basecamp.com/12345/buckets/1/todolists/7"}"""

    /**
     * A complete flat to-do list body, assembled member by member so a test can
     * OMIT a key rather than string-surgery it out.
     *
     * @param name raw JSON for the `name` member, or null to omit the key
     * @param description raw JSON for `description`, or null to omit the key
     * @param color raw JSON for `color` — `null` for an uncolored list or group,
     *   which is the ordinary case for a group. The key itself is always emitted:
     *   it is required-and-nullable, so this takes raw JSON rather than a String?
     *   that would omit it.
     * @param trailing the variant-specific members (`groups_url` for a list,
     *   `group_position_url` for a group)
     */
    private fun todolistBody(
        id: Long = 42,
        name: String? = "\"Launch list\"",
        description: String? = "\"<p>Things to do before launch</p>\"",
        descriptionAttachments: String = "[]",
        parent: String = todosetParent,
        color: String = "\"blue\"",
        trailing: List<String> = listOf("\"groups_url\": \"$api/todolists/$id/groups.json\""),
    ): String {
        val members = mutableListOf(
            "\"id\": $id",
            "\"status\": \"active\"",
            "\"visible_to_clients\": false",
            "\"created_at\": \"2026-01-01T00:00:00Z\"",
            "\"updated_at\": \"2026-01-01T00:00:00Z\"",
            "\"title\": \"Launch list\"",
            "\"inherits_status\": true",
            "\"type\": \"Todolist\"",
            "\"url\": \"$api/todolists/$id.json\"",
            "\"app_url\": \"https://3.basecamp.com/12345/buckets/1/todolists/$id\"",
            "\"bubble_up_url\": \"$api/recordings/$id/bubble_up.json\"",
            "\"parent\": $parent",
            "\"bucket\": {\"id\": 1, \"name\": \"Project\", \"type\": \"Project\"}",
            "\"creator\": {\"id\": 1, \"name\": \"Test User\"}",
            "\"description_attachments\": $descriptionAttachments",
            "\"completed\": false",
            "\"completed_ratio\": \"0/5\"",
            "\"position\": 1",
            "\"todos_url\": \"$api/todolists/$id/todos.json\"",
            // Both keys are @required in the published contract: the jbuilder
            // emits color in both branches of its todolist_group? conditional and
            // comments_app_url from a route helper. Neither is ever absent.
            "\"color\": $color",
            "\"comments_app_url\": \"https://3.basecamp.com/12345/buckets/1/recordings/$id/comments\"",
        )
        name?.let { members += "\"name\": $it" }
        description?.let { members += "\"description\": $it" }
        members += trailing
        return members.joinToString(",\n", "{\n", "\n}")
    }

    private val todolistJson = todolistBody()

    /**
     * The same URI addresses a to-do list group. BC3 renders it through
     * `todolists/_todolist.json.jbuilder`, so it carries `description` and
     * `description_attachments` like any list; only the parent and the
     * `group_position_url`/`groups_url` pair differ.
     */
    private val todolistGroupJson = todolistBody(
        id = 42,
        name = "\"Hardware\"",
        description = "\"<p>Ship the hardware</p>\"",
        parent = todolistParent,
        color = "null",
        trailing = listOf(
            "\"group_position_url\": \"$api/todolists/groups/42/position.json\"",
        ),
    )

    @Test
    fun getEmitsTodolistIdAsResourceId() = runTest {
        var capturedInfo: OperationInfo? = null
        val hooks = object : BasecampHooks {
            override fun onOperationStart(info: OperationInfo) {
                if (info.operation == "GetTodolistOrGroup") capturedInfo = info
            }
        }
        val engine = MockEngine { _ ->
            respond(
                content = todolistJson,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            this.hooks = hooks
        }

        client.forAccount("12345").todolists.get(id = 42)

        assertNotNull(capturedInfo)
        assertEquals(42L, capturedInfo!!.resourceId)

        client.close()
    }

    @Test
    fun updateEmitsTodolistIdAsResourceId() = runTest {
        var capturedInfo: OperationInfo? = null
        val hooks = object : BasecampHooks {
            override fun onOperationStart(info: OperationInfo) {
                if (info.operation == "UpdateTodolistOrGroup") capturedInfo = info
            }
        }
        val engine = MockEngine { _ ->
            respond(
                content = todolistJson,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            this.hooks = hooks
        }

        client.forAccount("12345").todolists.update(
            id = 42,
            body = UpdateTodolistBody(name = "Updated list"),
        )

        assertNotNull(capturedInfo)
        assertEquals(42L, capturedInfo!!.resourceId)

        client.close()
    }

    // -- Decode: one flat shape for both variants (#544) --

    /**
     * The route is polymorphic, the payload is not. `get` returns a decoded
     * `Todolist` for a GROUP too: same required `description` and
     * `description_attachments`, `group_position_url` where a list carries
     * `groups_url`.
     *
     * Before #544 the spec modelled this response as a `oneOf`, so Kotlin's
     * generator handed back an untyped `JsonElement` and no decoder ever ran —
     * a group's description was reachable only by hand-walking the tree. This
     * is the test that would have caught that.
     */
    @Test
    fun getDecodesAGroupIntoTheTodolistShape() = runTest {
        val attachment = """[{
            "id": 9, "sgid": "sgid-9", "filename": "spec.pdf",
            "content_type": "application/pdf", "byte_size": 1024,
            "download_url": "$api/attachments/9/spec.pdf",
            "previewable": true,
            "preview_url": "$api/attachments/9/preview",
            "thumbnail_url": "$api/attachments/9/thumb"
        }]"""
        val body = todolistBody(
            id = 7,
            name = "\"Phase 1\"",
            description = "\"<div>Phase one hardware work</div>\"",
            descriptionAttachments = attachment,
            parent = todolistParent,
            color = "null",
            trailing = listOf(
                "\"group_position_url\": \"$api/todolists/groups/7/position.json\"",
            ),
        )
        val engine = MockEngine { _ ->
            respond(
                content = body,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }

        val group = client.forAccount("12345").todolists.get(id = 7)

        assertEquals("Phase 1", group.name)
        // A group DOES carry a description. The pre-#544 group projection
        // modelled none, so this is the field the flat shape recovers.
        assertEquals("<div>Phase one hardware work</div>", group.description)
        assertEquals(1, group.descriptionAttachments.size)
        assertEquals("spec.pdf", group.descriptionAttachments[0].filename)
        // Structural discrimination: group_position_url XOR groups_url. The
        // `type` string is "Todolist" for both, which is why nothing branches
        // on it.
        assertEquals("Todolist", group.type)
        assertEquals("$api/todolists/groups/7/position.json", group.groupPositionUrl)
        assertNull(group.groupsUrl, "a group's parent is a Todolist, so it has no groups_url")
        assertNull(group.color)
        assertEquals(
            "https://3.basecamp.com/12345/buckets/1/recordings/7/comments",
            group.commentsAppUrl,
        )

        client.close()
    }

    /** The list variant is the mirror image: groups_url present, no group_position_url. */
    @Test
    fun getDecodesAListIntoTheTodolistShape() = runTest {
        val engine = MockEngine { _ ->
            respond(
                content = todolistBody(trailing = listOf(
                    "\"groups_url\": \"$api/todolists/42/groups.json\"",
                )),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }

        val list = client.forAccount("12345").todolists.get(id = 42)

        assertEquals("Launch list", list.name)
        assertEquals("<p>Things to do before launch</p>", list.description)
        assertEquals("Todolist", list.type)
        assertEquals("$api/todolists/42/groups.json", list.groupsUrl)
        assertNull(list.groupPositionUrl, "a list's parent is a Todoset, so it has no group_position_url")
        assertEquals("blue", list.color)

        client.close()
    }

    /**
     * Write-only: no response says whether a list is tracked, so an unset one
     * stays off the wire, and an explicit false does not.
     */
    @Test
    fun trackTodolistIsSentOnlyWhenSet() = runTest {
        for (track in listOf(null, true, false)) {
            val sent = if (track == null) "" else ""","track_todolist":$track"""
            val bodies = mutableListOf<JsonObject>()
            val client = testBasecampClient {
                accessToken("test-token")
                engine = MockEngine { request ->
                    (request.body as? io.ktor.http.content.TextContent)
                        ?.let { bodies += json.parseToJsonElement(it.text).jsonObject }
                    respond(todolistJson, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
                }
            }
            val todolists = client.forAccount("12345").todolists

            todolists.update(42, UpdateTodolistBody(trackTodolist = track))
            todolists.edit(42) {
                assertNull(trackTodolist)
                trackTodolist = track
            }
            todolists.replace(42, UpdateTodolistOrGroupBody(name = "Launch list", trackTodolist = track))
            todolists.create(3, CreateTodolistBody(name = "Launch list", trackTodolist = track))

            // update sends only what it was given (an empty body when that is
            // nothing); edit sends nothing when its block assigned only a null,
            // and a track alone goes with the name it read, since Basecamp
            // refuses track_todolist by itself; replace states its explicit
            // clear (description ""); create stays sparse.
            val updated = if (track == null) "{}" else """{"track_todolist":$track}"""
            val edited = if (track == null) emptyList() else listOf("""{"name":"Launch list","track_todolist":$track}""")
            val replaced = """{"name":"Launch list","description":""$sent}"""
            val sparse = """{"name":"Launch list"$sent}"""
            assertEquals(
                (listOf(updated) + edited + listOf(replaced, sparse)).map { json.parseToJsonElement(it) },
                bodies.toList<Any>(),
            )
            client.close()
        }
    }

    @Test
    fun repositionSendsShowCompletedAndParentIdOnlyWhenSet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val todolists = client.forAccount("12345").todolists

        todolists.reposition(42, RepositionTodolistBody(position = 3))
        assertEquals(json.parseToJsonElement("""{"position":3}""").jsonObject, capture.putBody)

        todolists.reposition(42, RepositionTodolistBody(position = 3, showCompleted = true, parentId = 7))
        assertEquals(
            json.parseToJsonElement("""{"position":3,"show_completed":true,"parent_id":7}""").jsonObject,
            capture.putBody,
        )
        client.close()
    }

    // -- update / edit / replace (SPEC.md §5, §18) --

    private class WriteCapture {
        val methods = mutableListOf<String>()
        var putBody: JsonObject? = null
    }

    private fun captureClient(capture: WriteCapture, getBody: String = todolistJson): BasecampClient {
        val engine = MockEngine { request ->
            capture.methods.add(request.method.value)
            if (request.method == HttpMethod.Put) {
                capture.putBody = json.parseToJsonElement(
                    (request.body as io.ktor.http.content.TextContent).text
                ).jsonObject
            }
            respond(
                content = getBody,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    @Test
    fun updateIsOnePutOfTheSetFieldsAlone() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val result = client.forAccount("12345").todolists.update(42, UpdateTodolistBody(name = "Renamed"))

        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"name":"Renamed"}""").jsonObject, capture.putBody)
        assertEquals(42L, result.id)

        client.close()
    }

    @Test
    fun updateSendsAnExplicitEmptyDescriptionAsAClear() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todolists.update(42, UpdateTodolistBody(description = ""))

        assertEquals(json.parseToJsonElement("""{"description":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun updateSendsAnEmptyNameAsGivenForBasecampToRefuse() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todolists.update(42, UpdateTodolistBody(name = ""))

        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"name":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun updateIsVariantAgnosticForGroups() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture, todolistGroupJson)

        val result = client.forAccount("12345").todolists.update(42, UpdateTodolistBody(name = "Peripherals"))

        assertEquals(json.parseToJsonElement("""{"name":"Peripherals"}""").jsonObject, capture.putBody)
        assertNotNull(result.groupPositionUrl)

        client.close()
    }

    @Test
    fun updateAndEditHooksObserveTheWireOperations() = runTest {
        val operations = mutableListOf<String>()
        val hooks = object : BasecampHooks {
            override fun onOperationStart(info: OperationInfo) {
                operations.add(info.operation)
            }
        }
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { _ ->
                respond(todolistJson, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
            }
            this.hooks = hooks
        }

        client.forAccount("12345").todolists.update(42, UpdateTodolistBody(name = "observed"))
        client.forAccount("12345").todolists.edit(42) { name = "edited" }

        assertEquals(listOf("UpdateTodolistOrGroup", "GetTodolistOrGroup", "UpdateTodolistOrGroup"), operations)

        client.close()
    }

    @Test
    fun editSeesTheReadAndSendsOnlyWhatItAssigned() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todolists.edit(42) {
            assertEquals("Launch list", name)
            assertEquals("<p>Things to do before launch</p>", description)
            description = ""
        }

        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"description":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun editSendsANameAssignedTheValueItAlreadyHolds() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todolists.edit(42) { name = name }

        assertEquals(json.parseToJsonElement("""{"name":"Launch list"}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun editSendsATrackBesideAnAssignedFieldWithoutTheReadName() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todolists.edit(42) {
            description = ""
            trackTodolist = false
        }

        assertEquals(
            json.parseToJsonElement("""{"description":"","track_todolist":false}""").jsonObject,
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun editThatAssignsNothingSendsNoPutAndReturnsTheRead() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val result = client.forAccount("12345").todolists.edit(42) { assertEquals("Launch list", name) }

        assertEquals(listOf("GET"), capture.methods)
        assertEquals("Launch list", result.name)

        client.close()
    }

    @Test
    fun editBlockErrorAbortsWithoutPut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        assertFailsWith<IllegalStateException> {
            client.forAccount("12345").todolists.edit(42) {
                name = "never written"
                error("abort")
            }
        }

        assertEquals(listOf("GET"), capture.methods, "nothing may be written")

        client.close()
    }

    @Test
    fun replaceSendsAnUnsetDescriptionAsClearedWithNoGet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val result = client.forAccount("12345").todolists
            .replace(42, UpdateTodolistOrGroupBody(name = "The whole new list"))

        assertEquals(listOf("PUT"), capture.methods, "the raw path never reads before it writes")
        val body = capture.putBody!!
        // An unset description is stated as "", never null and never left to the
        // server's clearing of an omitted key; track_todolist (a carve-out)
        // stays off the wire.
        assertEquals(
            JsonObject(
                mapOf(
                    "name" to kotlinx.serialization.json.JsonPrimitive("The whole new list"),
                    "description" to kotlinx.serialization.json.JsonPrimitive(""),
                ),
            ),
            body,
        )
        assertEquals(42L, result.id)

        client.close()
    }
}
