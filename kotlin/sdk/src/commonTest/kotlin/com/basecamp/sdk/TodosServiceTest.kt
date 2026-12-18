package com.basecamp.sdk

import com.basecamp.sdk.generated.services.CreateTodoBody
import com.basecamp.sdk.generated.services.ReplaceTodoBody
import com.basecamp.sdk.generated.services.UpdateTodoBody
import com.basecamp.sdk.generated.todos
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import com.basecamp.sdk.generated.models.RecurrenceFrequency
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class TodosServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    private fun todoJson(
        id: Long,
        content: String,
        completed: Boolean = false,
        attachments: String = "[]",
        extras: String = "",
    ) = """{
        "id": $id, "content": "$content", "completed": $completed,
        "status": "active", "title": "$content", "type": "Todo",
        "visible_to_clients": false, "inherits_status": true,
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/1/buckets/1/todos/$id.json",
        "app_url": "https://3.basecamp.com/1/buckets/1/todos/$id",
        "creator": {"id": 1, "name": "Test", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "parent": {"id": 2, "title": "Todolist", "type": "Todolist", "url": "https://3.basecampapi.com/1/buckets/1/todolists/2.json", "app_url": "https://3.basecamp.com/1/buckets/1/todolists/2"},
        "description_attachments": $attachments
        ${if (extras.isNotEmpty()) ", $extras" else ""}
    }"""

    @Test
    fun listTodos() = runTest {
        val client = mockClient { request ->
            val path = request.url.encodedPath
            assertTrue(path.contains("/todolists/2/todos.json"), "Path: $path")
            assertEquals("Bearer test-token", request.headers["Authorization"])

            respond(
                content = """[
                    ${todoJson(100, "Buy milk")},
                    ${todoJson(101, "Walk dog", completed = true)}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("2"),
                ),
            )
        }

        val account = client.forAccount("12345")
        val todos = account.todos.list(todolistId = 2)

        assertEquals(2, todos.size)
        assertEquals(100L, todos[0].id)
        assertEquals("Buy milk", todos[0].content)
        assertEquals(false, todos[0].completed)
        assertEquals(101L, todos[1].id)
        assertEquals(true, todos[1].completed)
        assertEquals(2L, todos.meta.totalCount)

        client.close()
    }

    @Test
    fun getTodo() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/todos/100.json"))

            respond(
                content = todoJson(100, "Buy milk", extras = """"position": 1"""),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val todo = account.todos.get(todoId = 100)

        assertEquals(100L, todo.id)
        assertEquals("Buy milk", todo.content)
        assertEquals(1, todo.position)

        client.close()
    }

    @Test
    fun createTodo() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/todolists/2/todos.json"))
            assertEquals(HttpMethod.Post, request.method)
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = todoJson(200, "New todo"),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val todo = account.todos.create(
            todolistId = 2,
            body = CreateTodoBody(content = "New todo", description = "Details here"),
        )

        assertEquals(200L, todo.id)
        assertEquals("New todo", todo.content)

        // Verify the request body was properly serialized
        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("New todo", bodyJson["content"]!!.jsonPrimitive.content)
        assertEquals("Details here", bodyJson["description"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun completeTodo() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath

            respond(
                content = "",
                status = HttpStatusCode.NoContent,
            )
        }

        val account = client.forAccount("12345")
        account.todos.complete(todoId = 100)

        assertEquals(HttpMethod.Post, capturedMethod)
        assertTrue(capturedPath!!.contains("/todos/100/completion.json"))

        client.close()
    }

    @Test
    fun todoNotFoundThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.todos.get(todoId = 999)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.NotFound) {
            assertEquals("Not found", e.message)
        }

        client.close()
    }

    @Test
    fun listTodosPaginated() = runTest {
        var requestCount = 0

        val client = mockClient { request ->
            requestCount++
            val page = if (request.url.parameters["page"] == "2") 2 else 1

            when (page) {
                1 -> respond(
                    content = """[${todoJson(1, "Todo 1")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Link" to listOf("""<https://3.basecampapi.com/12345/todolists/2/todos.json?page=2>; rel="next""""),
                        "X-Total-Count" to listOf("2"),
                    ),
                )
                else -> respond(
                    content = """[${todoJson(2, "Todo 2")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    ),
                )
            }
        }

        val account = client.forAccount("12345")
        val todos = account.todos.list(todolistId = 2)

        assertEquals(2, todos.size)
        assertEquals(1L, todos[0].id)
        assertEquals(2L, todos[1].id)
        assertEquals(2L, todos.meta.totalCount)
        assertEquals(false, todos.meta.truncated)

        client.close()
    }

    // -- update / edit / replace --

    private fun fullTodoJson(id: Long = 42) = todoJson(
        id, "Buy milk",
        extras = """
            "description": "<p>From the store</p>",
            "due_on": "2024-03-01",
            "starts_on": "2024-02-01",
            "assignees": [{"id": 100, "name": "Jane Doe", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"}],
            "completion_subscribers": [{"id": 555, "name": "Sub Scriber", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"}]
        """.trimIndent(),
    )

    private class WriteCapture {
        val methods = mutableListOf<String>()
        var putBody: kotlinx.serialization.json.JsonObject? = null
    }

    private fun captureClient(capture: WriteCapture): BasecampClient = mockClient { request ->
        capture.methods.add(request.method.value)
        if (request.method == HttpMethod.Put) {
            capture.putBody = json.parseToJsonElement(
                (request.body as io.ktor.http.content.TextContent).text
            ).jsonObject
        }
        respond(
            content = fullTodoJson(),
            status = HttpStatusCode.OK,
            headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
        )
    }

    private fun ids(body: JsonObject, key: String) = body[key]?.jsonArray?.map { it.jsonPrimitive.content.toLong() }

    // SPEC §18: edit sends a field the block assigned or changed. A list
    // changed in place, through a cast (or from Java, where the List is a
    // java.util.List), is found against a copy of its seed.
    @Test
    fun editSendsAnIdListChangedInPlace() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture) // reads assignees [100], completion subscribers [555]
        val todos = client.forAccount("12345").todos

        todos.edit(42) {
            @Suppress("UNCHECKED_CAST")
            (assigneeIds as MutableList<Long>).add(7L)
        }
        assertEquals(listOf(100L, 7L), ids(capture.putBody!!, "assignee_ids"))
        assertEquals(setOf("assignee_ids"), capture.putBody!!.keys)

        todos.edit(42) {
            content = "x"
            @Suppress("UNCHECKED_CAST")
            (completionSubscriberIds as MutableList<Long>).clear()
        }
        assertEquals(setOf("content", "completion_subscriber_ids"), capture.putBody!!.keys)
        assertEquals(emptyList(), ids(capture.putBody!!, "completion_subscriber_ids"))

        client.close()
    }

    @Test
    fun editSendsNothingForAnInPlaceChangeUndone() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.edit(42) {
            @Suppress("UNCHECKED_CAST")
            val ids = assigneeIds as MutableList<Long>
            ids.add(7L)
            ids.remove(7L)
        }

        assertEquals(listOf("GET"), capture.methods)
        client.close()
    }

    @Test
    fun updateIsOnePutOfTheSetFieldsAlone() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val todo = client.forAccount("12345").todos
            .update(42, UpdateTodoBody(content = "Updated task"))

        assertEquals(42L, todo.id)
        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(JsonObject(mapOf("content" to JsonPrimitive("Updated task"))), capture.putBody)

        client.close()
    }

    @Test
    fun updateSendsExplicitEmptiesAsClears() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.update(
            42,
            UpdateTodoBody(description = "", assigneeIds = emptyList(), dueOn = ""),
        )

        assertEquals(
            JsonObject(
                mapOf(
                    "description" to JsonPrimitive(""),
                    "assignee_ids" to JsonArray(emptyList()),
                    "due_on" to JsonPrimitive(""),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun updateSendsNotifyOnlyWhenTrue() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val todos = client.forAccount("12345").todos

        todos.update(42, UpdateTodoBody(content = "ping", notify = true))
        assertEquals(JsonPrimitive(true), capture.putBody!!["notify"])

        todos.update(42, UpdateTodoBody(content = "ping", notify = false))
        assertTrue("notify" !in capture.putBody!!, "notify false is not sent")

        client.close()
    }

    @Test
    fun updateThatSetsNothingSendsAnEmptyBody() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.update(42, UpdateTodoBody())

        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(JsonObject(emptyMap()), capture.putBody)

        client.close()
    }

    @Test
    fun updateHooksObserveReplaceAlone() = runTest {
        val operations = mutableListOf<String>()
        val hooks = object : BasecampHooks {
            override fun onOperationStart(info: OperationInfo) {
                operations.add(info.operation)
            }
        }
        val engine = MockEngine { request ->
            respond(
                content = fullTodoJson(),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            this.hooks = hooks
        }

        client.forAccount("12345").todos.update(42, UpdateTodoBody(content = "observed"))
        client.forAccount("12345").todos.edit(42) { content = "edited" }

        assertEquals(listOf("ReplaceTodo", "GetTodo", "ReplaceTodo"), operations)

        client.close()
    }

    @Test
    fun editSeesTheReadAndSendsOnlyWhatItAssigned() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val todo = client.forAccount("12345").todos.edit(42) {
            assertEquals("Buy milk", content)
            assertEquals("<p>From the store</p>", description)
            assertEquals(listOf(100L), assigneeIds)
            assertEquals(listOf(555L), completionSubscriberIds)
            assertEquals("2024-03-01", dueOn)
            assertEquals("2024-02-01", startsOn)
            content = "🚨 $content"
        }

        assertEquals(42L, todo.id)
        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(JsonObject(mapOf("content" to JsonPrimitive("🚨 Buy milk"))), capture.putBody)

        client.close()
    }

    @Test
    fun editSendsAFieldAssignedTheValueItAlreadyHolds() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.edit(42) {
            description = description
            assigneeIds = assigneeIds
        }

        val body = capture.putBody!!
        assertEquals(setOf("description", "assignee_ids"), body.keys)
        assertEquals("<p>From the store</p>", body["description"]?.jsonPrimitive?.content)
        assertEquals(listOf(100L), ids(body, "assignee_ids"))

        client.close()
    }

    @Test
    fun editClearsWhatItAssignsEmpty() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.edit(42) {
            description = ""
            assigneeIds = emptyList()
            completionSubscriberIds = emptyList()
            dueOn = ""
        }

        assertEquals(
            JsonObject(
                mapOf(
                    "description" to JsonPrimitive(""),
                    "assignee_ids" to JsonArray(emptyList()),
                    "completion_subscriber_ids" to JsonArray(emptyList()),
                    "due_on" to JsonPrimitive(""),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun editThatAssignsNothingSendsNoPutAndReturnsTheRead() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val todo = client.forAccount("12345").todos.edit(42) {
            assertEquals("Buy milk", content)
            notify = false
        }

        assertEquals(listOf("GET"), capture.methods)
        assertEquals("Buy milk", todo.content)

        // notify is a directive: true by itself still decides nothing.
        client.forAccount("12345").todos.edit(42) { notify = true }
        assertEquals(listOf("GET", "GET"), capture.methods)

        client.close()
    }

    @Test
    fun editSendsNotifyOnlyWhenTrue() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos.edit(42) {
            content = "ping"
            notify = true
        }

        assertEquals(
            JsonObject(mapOf("content" to JsonPrimitive("ping"), "notify" to JsonPrimitive(true))),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun editBlockErrorAbortsWithoutPut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        try {
            client.forAccount("12345").todos.edit(42) {
                content = "never written"
                error("abort")
            }
            kotlin.test.fail("expected the block error to propagate")
        } catch (e: IllegalStateException) {
            assertEquals("abort", e.message)
        }

        assertEquals(listOf("GET"), capture.methods)

        client.close()
    }

    // -- Attachment dimension decode (SPEC.md §10 Type Fidelity) --
    //
    // A Todo's rich-text description is paired with a description_attachments
    // array whose pixel dimensions arrive float-spelled (1024.0) for images and
    // null for non-image blobs. The generated RichTextAttachment gives
    // width/height a nullable `Int?` decoded through FlexibleIntSerializer, so
    // Kotlin decodes both faithfully — matching Go/Swift/Ruby: a served null
    // stays null (not a sentinel 0), and a float-spelled 1024.0 becomes 1024.

    private fun attachmentJson(width: String, height: String) = """{
        "id": 1069480000, "sgid": "BAh-img", "filename": "leto-schematic.png",
        "content_type": "image/png", "byte_size": 284111,
        "download_url": "https://3.basecampapi.com/1/buckets/1/blobs/img/download/leto-schematic.png",
        "width": $width, "height": $height, "previewable": true,
        "preview_url": "https://3.basecampapi.com/1/buckets/1/blobs/img/previews/leto-schematic.png",
        "thumbnail_url": "https://3.basecampapi.com/1/buckets/1/blobs/img/thumbnails/leto-schematic.png"
    }"""

    @Test
    fun descriptionAttachmentNullDimensionsDecodeToNull() = runTest {
        val client = mockClient { _ ->
            respond(
                content = todoJson(
                    300, "With null-dimension attachment",
                    attachments = "[${attachmentJson("null", "null")}]",
                ),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val todo = client.forAccount("12345").todos.get(todoId = 300)
        val attachment = todo.descriptionAttachments.single()
        // A non-image blob's null dimensions decode to null, not a sentinel 0.
        assertNull(attachment.width)
        assertNull(attachment.height)

        client.close()
    }

    @Test
    fun descriptionAttachmentFloatDimensionDecodesToInt() = runTest {
        val client = mockClient { _ ->
            respond(
                content = todoJson(
                    301, "With float-spelled attachment",
                    attachments = "[${attachmentJson("1024.0", "768")}]",
                ),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val todo = client.forAccount("12345").todos.get(todoId = 301)
        val attachment = todo.descriptionAttachments.single()
        // The BC3 API's float-spelled 1024.0 decodes to the integer 1024.
        assertEquals(1024, attachment.width)
        assertEquals(768, attachment.height)

        client.close()
    }

    @Test
    fun replaceSendsEveryUnsetClearableFieldAsClearedWithNoGet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val todo = client.forAccount("12345").todos
            .replace(42, ReplaceTodoBody(content = "the whole new todo"))

        assertEquals(42L, todo.id)
        assertEquals(listOf("PUT"), capture.methods)
        // The explicitClears are stated, never left to the server's clearing of
        // an omitted key; notify (a directive) and the repetition schedule (a
        // carve-out) stay off the wire, and nothing is ever null.
        assertEquals(
            JsonObject(
                mapOf(
                    "content" to JsonPrimitive("the whole new todo"),
                    "description" to JsonPrimitive(""),
                    "assignee_ids" to JsonArray(emptyList()),
                    "completion_subscriber_ids" to JsonArray(emptyList()),
                    "due_on" to JsonPrimitive(""),
                    "starts_on" to JsonPrimitive(""),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun replaceSendsAStartDateAloneWithTheSameDueDate() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").todos
            .replace(42, ReplaceTodoBody(content = "c", startsOn = "2024-02-01"))

        // bc3 fills a blank due date from starts_on; an explicit "" would clear both.
        val body = capture.putBody!!
        assertEquals(JsonPrimitive("2024-02-01"), body["starts_on"])
        assertEquals(JsonPrimitive("2024-02-01"), body["due_on"])

        client.close()
    }

    @Test
    fun replaceKeepsEveryCallerSetValueOverTheFill() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val schedule = buildJsonObject { putJsonObject("schedule") { put("frequency", "every_day") } }

        client.forAccount("12345").todos.replace(
            42,
            ReplaceTodoBody(
                content = "c",
                description = "<p>d</p>",
                assigneeIds = listOf(1, 2),
                completionSubscriberIds = listOf(3),
                notify = true,
                dueOn = "2024-03-01",
                startsOn = "2024-02-01",
                repetitionScheduleAttributes = schedule,
            ),
        )

        assertEquals(
            JsonObject(
                mapOf(
                    "content" to JsonPrimitive("c"),
                    "description" to JsonPrimitive("<p>d</p>"),
                    "assignee_ids" to JsonArray(listOf(JsonPrimitive(1), JsonPrimitive(2))),
                    "completion_subscriber_ids" to JsonArray(listOf(JsonPrimitive(3))),
                    "notify" to JsonPrimitive(true),
                    "due_on" to JsonPrimitive("2024-03-01"),
                    "starts_on" to JsonPrimitive("2024-02-01"),
                    "repetition_schedule_attributes" to schedule,
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    // -- Repetition schedule and dates (SPEC.md §5) --

    private fun undatedTodoJson(id: Long = 42) = todoJson(
        id, "Buy milk",
        extras = """
            "description": "",
            "assignees": [],
            "completion_subscribers": []
        """.trimIndent(),
    )

    private fun captureClientServing(capture: WriteCapture, todo: String): BasecampClient = mockClient { request ->
        capture.methods.add(request.method.value)
        if (request.method == HttpMethod.Put) {
            capture.putBody = json.parseToJsonElement(
                (request.body as io.ktor.http.content.TextContent).text
            ).jsonObject
        }
        respond(
            content = todo,
            status = HttpStatusCode.OK,
            headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
        )
    }

    private val repeatingExtras = """
        "due_on": "2024-03-01",
        "repetition_schedule": {
            "frequency": "every_week", "days": [5], "hour": 0, "minute": 0,
            "week_instance": null, "week_interval": null, "month_interval": null,
            "start_date": "2024-03-01", "end_date": null, "duration": null
        }
    """.trimIndent()

    @Test
    fun updateOmitsRepetitionScheduleUnlessSet() = runTest {
        val capture = WriteCapture()
        val client = captureClientServing(capture, todoJson(42, "Buy milk", extras = repeatingExtras))

        client.forAccount("12345").todos.update(42, UpdateTodoBody(content = "New title"))

        val body = capture.putBody!!
        assertTrue("repetition_schedule_attributes" !in body, "an unset schedule must not be sent")
        assertTrue("repetition_schedule" !in body, "the read shape must never be sent back")

        client.close()
    }

    @Test
    fun updateSendsRepetitionScheduleWhenSet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val schedule = buildJsonObject {
            putJsonObject("schedule") { put("frequency", RecurrenceFrequency.EVERY_WEEK.value) }
            put("repeats_until", "2024-06-30")
        }

        client.forAccount("12345").todos.update(42, UpdateTodoBody(repetitionScheduleAttributes = schedule))

        assertEquals(schedule, capture.putBody!!["repetition_schedule_attributes"])

        client.close()
    }

    @Test
    fun updateBlankFrequencyEncodesAsEmptyString() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val stop = buildJsonObject {
            putJsonObject("schedule") { put("frequency", RecurrenceFrequency("").value) }
        }

        client.forAccount("12345").todos.update(42, UpdateTodoBody(repetitionScheduleAttributes = stop))

        val sent = capture.putBody!!["repetition_schedule_attributes"]
        assertEquals(Json.parseToJsonElement("""{"schedule":{"frequency":""}}"""), sent)

        client.close()
    }

    @Test
    fun updateLeavesScheduleNullMembersOut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val stop = Json.parseToJsonElement("""{"schedule":{"frequency":"","days":null},"repeats_until":null}""").jsonObject

        client.forAccount("12345").todos.update(42, UpdateTodoBody(repetitionScheduleAttributes = stop))

        val sent = capture.putBody!!["repetition_schedule_attributes"]
        assertEquals(Json.parseToJsonElement("""{"schedule":{"frequency":""}}"""), sent)

        client.close()
    }

    // A schedule with no frequency once its nulls are dropped would go out as
    // {} and stop the to-do repeating; it is not sent, as if unset.
    @Test
    fun updateDoesNotSendAScheduleWithNoFrequency() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val todos = client.forAccount("12345").todos

        for (attrs in listOf(
            """{"schedule":null}""",
            """{"schedule":{"frequency":null}}""",
            """{"repeats_until":"2024-06-30"}""",
            """{}""",
        )) {
            val schedule = Json.parseToJsonElement(attrs).jsonObject
            todos.update(42, UpdateTodoBody(content = "kept", repetitionScheduleAttributes = schedule))
            assertEquals(JsonObject(mapOf("content" to JsonPrimitive("kept"))), capture.putBody, attrs)
        }

        client.close()
    }

    @Test
    fun editWithOnlyAScheduleWithNoFrequencySendsNothing() = runTest {
        val capture = WriteCapture()
        val client = captureClientServing(capture, todoJson(42, "Buy milk", extras = repeatingExtras))

        client.forAccount("12345").todos.edit(42) {
            repetitionScheduleAttributes = buildJsonObject { put("schedule", kotlinx.serialization.json.JsonNull) }
        }

        assertEquals(listOf("GET"), capture.methods)
        client.close()
    }

    @Test
    fun editSendsRepetitionScheduleOnlyWhenSet() = runTest {
        val capture = WriteCapture()
        val client = captureClientServing(capture, todoJson(42, "Buy milk", extras = repeatingExtras))

        client.forAccount("12345").todos.edit(42) {
            assertNull(repetitionScheduleAttributes, "never populated from the GET")
            content = "renamed"
        }
        assertTrue("repetition_schedule_attributes" !in capture.putBody!!)

        val schedule = buildJsonObject { putJsonObject("schedule") { put("frequency", "every_day") } }
        client.forAccount("12345").todos.edit(42) { repetitionScheduleAttributes = schedule }
        assertEquals(schedule, capture.putBody!!["repetition_schedule_attributes"])

        client.close()
    }

    @Test
    fun updateSendsTheDatesAsSetAndLeavesSettlingToBasecamp() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture) // reads due_on 2024-03-01, starts_on 2024-02-01
        val todos = client.forAccount("12345").todos

        todos.update(42, UpdateTodoBody(dueOn = ""))
        assertEquals(JsonObject(mapOf("due_on" to JsonPrimitive(""))), capture.putBody)

        todos.update(42, UpdateTodoBody(startsOn = "2024-02-01"))
        assertEquals(JsonObject(mapOf("starts_on" to JsonPrimitive("2024-02-01"))), capture.putBody)

        assertEquals(listOf("PUT", "PUT"), capture.methods)
        client.close()
    }

    @Test
    fun editSendsOnlyTheDateItAssigned() = runTest {
        val capture = WriteCapture()
        val client = captureClientServing(capture, undatedTodoJson())

        client.forAccount("12345").todos.edit(42) {
            assertEquals("", dueOn)
            startsOn = "2024-02-01"
        }

        assertEquals(JsonObject(mapOf("starts_on" to JsonPrimitive("2024-02-01"))), capture.putBody)

        client.close()
    }

    @Test
    fun getDecodesRepetitionSchedule() = runTest {
        val client = mockClient { _ ->
            respond(
                content = todoJson(42, "Buy milk", extras = repeatingExtras),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val schedule = client.forAccount("12345").todos.get(todoId = 42).repetitionSchedule
        assertEquals(RecurrenceFrequency.EVERY_WEEK, schedule?.frequency)
        assertEquals(listOf(5), schedule?.days)
        assertEquals("2024-03-01", schedule?.startDate.toString())
        assertEquals(0, schedule?.hour)

        client.close()
    }
}
