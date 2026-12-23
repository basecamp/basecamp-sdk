package com.basecamp.sdk

import com.basecamp.sdk.generated.documents
import com.basecamp.sdk.generated.services.ReplaceDocumentBody
import com.basecamp.sdk.generated.services.UpdateDocumentBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/**
 * The `update` / `edit` composites and the raw `replace` beside them.
 *
 * Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113): `update`
 * sends only the fields set, `edit` only the fields its block assigned, and
 * `replace` sends an unset field as cleared (`""`).
 */
class DocumentsServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    // -- update / edit / replace --

    private fun fullDocumentJson(id: Long = 42) = """{
        "id": $id, "status": "active", "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
        "title": "Kickoff notes", "inherits_status": true, "type": "Document",
        "url": "https://3.basecampapi.com/12345/buckets/1/documents/$id.json",
        "app_url": "https://3.basecamp.com/12345/buckets/1/documents/$id",
        "parent": {"id": 2, "title": "Docs & Files", "type": "Vault", "url": "https://3.basecampapi.com/12345/buckets/1/vaults/2.json", "app_url": "https://3.basecamp.com/12345/buckets/1/vaults/2"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "creator": {"id": 1, "name": "Test", "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z"},
        "content_attachments": [],
        "content": "<p>From the kickoff</p>",
        "position": 1
    }"""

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
            content = fullDocumentJson(),
            status = HttpStatusCode.OK,
            headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
        )
    }

    @Test
    fun updateIsOnePutOfTheSetFieldsAlone() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val result = client.forAccount("12345").documents.update(42, UpdateDocumentBody(title = "Q3 Plan"))

        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"title":"Q3 Plan"}""").jsonObject, capture.putBody)
        assertEquals(42L, result.id)

        client.close()
    }

    @Test
    fun updateSendsAnExplicitEmptyStringAsAClear() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.update(42, UpdateDocumentBody(content = ""))

        assertEquals(json.parseToJsonElement("""{"content":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun updateThatSetsNothingSendsAnEmptyBody() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.update(42, UpdateDocumentBody())

        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("{}").jsonObject, capture.putBody)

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
                respond(fullDocumentJson(), HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
            }
            this.hooks = hooks
        }

        client.forAccount("12345").documents.update(42, UpdateDocumentBody(title = "observed"))
        client.forAccount("12345").documents.edit(42) { title = "edited" }

        assertEquals(listOf("ReplaceDocument", "GetDocument", "ReplaceDocument"), operations)

        client.close()
    }

    @Test
    fun editSeesTheReadAndSendsOnlyWhatItAssigned() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.edit(42) {
            assertEquals("Kickoff notes", title)
            assertEquals("<p>From the kickoff</p>", content)
            content = ""
        }

        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"content":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun editSendsATitleAssignedTheValueItAlreadyHolds() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.edit(42) { title = title }

        assertEquals(json.parseToJsonElement("""{"title":"Kickoff notes"}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun editThatAssignsNothingSendsNoPutAndReturnsTheRead() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val result = client.forAccount("12345").documents.edit(42) { }

        assertEquals(listOf("GET"), capture.methods)
        assertEquals("Kickoff notes", result.title)

        client.close()
    }

    /** Serves a read at version 1069479400, and refuses every PUT with [conflict] as someone saved since. */
    private fun staleClient(capture: WriteCapture, conflict: String): BasecampClient = mockClient { request ->
        capture.methods.add(request.method.value)
        val put = request.method == HttpMethod.Put
        if (put) {
            capture.putBody = json.parseToJsonElement(
                (request.body as io.ktor.http.content.TextContent).text
            ).jsonObject
        }
        respond(
            content = if (put) conflict else fullDocumentJson().replaceFirst("{", """{"content_version": "1069479400","""),
            status = if (put) HttpStatusCode.Conflict else HttpStatusCode.OK,
            headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
        )
    }

    @Test
    fun aStaleUpdateIsRefusedWithTheVersionBasecampHoldsNow() = runTest {
        val capture = WriteCapture()
        val client = staleClient(capture, """{"error": "It changed.", "content_version": "1069479412"}""")

        val conflict = assertFailsWith<BasecampException.ContentVersionConflict> {
            client.forAccount("12345").documents.update(42, UpdateDocumentBody(content = "new", contentVersion = "1"))
        }

        assertEquals("1069479412", conflict.contentVersion)
        assertEquals("api_error", conflict.code)
        assertEquals(409, conflict.httpStatus)
        assertEquals(false, conflict.retryable)
        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"content":"new","content_version":"1"}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun anEditSavedBetweenTheReadAndTheWriteIsNotOverwritten() = runTest {
        val capture = WriteCapture()
        val client = staleClient(capture, """{"error": "It changed.", "content_version": "1069479412"}""")

        assertFailsWith<BasecampException.ContentVersionConflict> {
            client.forAccount("12345").documents.edit(42) { title = "New" }
        }

        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(
            json.parseToJsonElement("""{"title":"New","content_version":"1069479400"}""").jsonObject,
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun replaceGivenOnlyAVersionClearsNothing() = runTest {
        val capture = WriteCapture()
        val client = staleClient(capture, """{"error": "It changed.", "content_version": "1069479412"}""")

        assertFailsWith<BasecampException.ContentVersionConflict> {
            client.forAccount("12345").documents.replace(42, ReplaceDocumentBody(contentVersion = "1"))
        }

        assertEquals(json.parseToJsonElement("""{"content_version":"1"}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun aConflictNamingNoVersionStaysAPlainApiError() = runTest {
        for (body in listOf("""{"error": "Someone is editing"}""", """{"content_version": ""}""", """{"content_version": 12}""")) {
            val client = staleClient(WriteCapture(), body)
            val error = assertFailsWith<BasecampException.Api> {
                client.forAccount("12345").documents.update(42, UpdateDocumentBody(content = "new"))
            }
            assertEquals(409, error.httpStatus)
            client.close()
        }
    }

    @Test
    fun editBlockErrorAbortsWithoutPut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        assertFailsWith<IllegalStateException> {
            client.forAccount("12345").documents.edit(42) {
                title = "never written"
                error("abort")
            }
        }

        assertEquals(listOf("GET"), capture.methods)

        client.close()
    }

    @Test
    fun replaceSendsEveryUnsetClearableFieldAsClearedWithNoGet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val document = client.forAccount("12345").documents
            .replace(42, ReplaceDocumentBody(title = "the whole new document"))

        assertEquals(42L, document.id)
        assertEquals(listOf("PUT"), capture.methods)
        // The raw path is destructive by design: what the caller left out is
        // sent cleared, stated as "" rather than left to the server.
        assertEquals(
            kotlinx.serialization.json.JsonObject(
                mapOf(
                    "title" to kotlinx.serialization.json.JsonPrimitive("the whole new document"),
                    "content" to kotlinx.serialization.json.JsonPrimitive(""),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun replaceKeepsACallerSetContentOverTheFill() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.replace(42, ReplaceDocumentBody(content = "<p>body</p>"))

        assertEquals(
            kotlinx.serialization.json.JsonObject(
                mapOf(
                    "title" to kotlinx.serialization.json.JsonPrimitive(""),
                    "content" to kotlinx.serialization.json.JsonPrimitive("<p>body</p>"),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun replaceWithNoMemberSetSendsAnEmptyBody() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("12345").documents.replace(42, ReplaceDocumentBody())

        // No member set: the body goes out as is, and an empty one stays the
        // server's 400 to give rather than becoming a body that clears both.
        assertEquals(kotlinx.serialization.json.JsonObject(emptyMap()), capture.putBody)

        client.close()
    }
}
