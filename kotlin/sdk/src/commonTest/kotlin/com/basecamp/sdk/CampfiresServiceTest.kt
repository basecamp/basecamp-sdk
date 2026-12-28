package com.basecamp.sdk

import com.basecamp.sdk.generated.campfires
import com.basecamp.sdk.generated.models.CampfireLineOriginal
import com.basecamp.sdk.generated.models.RecordingStatus
import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.services.CreateCampfireLineBody
import com.basecamp.sdk.generated.services.CreateCampfireUploadOptions
import com.basecamp.sdk.generated.services.UpdateCampfireLineBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class CampfiresServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    private fun lineJson(id: Long, content: String) = """{
        "id": $id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2025-01-01T00:00:00Z",
        "updated_at": "2025-01-01T00:00:00Z",
        "title": "Test line",
        "inherits_status": true,
        "type": "Chat::Lines::Text",
        "url": "https://3.basecampapi.com/12345/buckets/1/chats/42/lines/$id.json",
        "app_url": "https://3.basecamp.com/12345/buckets/1/chats/42/lines/$id",
        "content": "$content",
        "parent": {"id": 42, "title": "Campfire", "type": "Chat::Transcript", "url": "https://3.basecampapi.com/12345/buckets/1/chats/42.json", "app_url": "https://3.basecamp.com/12345/buckets/1/chats/42"},
        "bucket": {"id": 1, "name": "Project", "type": "Project"},
        "creator": {"id": 1, "name": "Test User", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z"}
    }"""

    @Test
    fun createLine() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertTrue(request.url.encodedPath.contains("/chats/42/lines.json"))
            assertEquals("Bearer test-token", request.headers["Authorization"])
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = lineJson(300, "Hello everyone!"),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val line = account.campfires.createLine(
            campfireId = 42,
            body = CreateCampfireLineBody(content = "Hello everyone!"),
        )

        assertEquals(300L, line!!.id)
        assertEquals("Hello everyone!", line.content)

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("Hello everyone!", bodyJson["content"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun createReplyLine() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()
            // The quoted line (chats/lines/_original) has no parent, bucket or
            // updated_at, and a minimal creator.
            val reply = lineJson(301, "Morning!").trimEnd('}') + """,
                "original_id": 300,
                "original": {
                    "id": 300, "status": "active", "title": "Hello everyone!",
                    "created_at": "2025-01-01T00:00:00Z", "type": "Chat::Lines::Text",
                    "url": "https://3.basecampapi.com/12345/buckets/1/chats/42/lines/300.json",
                    "app_url": "https://3.basecamp.com/12345/buckets/1/chats/42/lines/300",
                    "creator": {"id": 1, "name": "Test User", "avatar_url": "https://example.com/a.png"},
                    "excerpt": "Hello", "content": "Hello everyone!"
                }
            }"""
            respond(
                content = reply,
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val line = account.campfires.createLine(
            campfireId = 42,
            body = CreateCampfireLineBody(content = "Morning!", originalId = 300L, excerpt = "Hello", uuid = "abc-123"),
        )

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("300", bodyJson["original_id"]!!.jsonPrimitive.content)
        assertEquals("Hello", bodyJson["excerpt"]!!.jsonPrimitive.content)
        assertEquals("abc-123", bodyJson["uuid"]!!.jsonPrimitive.content)

        assertEquals(300L, line!!.originalId)
        assertEquals("Hello", line.original?.excerpt)
        assertEquals("Test User", line.original!!.creator.name)
        assertEquals(RecordingStatus.ACTIVE, line.original!!.status)
        assertEquals(RecordingType.CHAT_LINES_TEXT, line.original!!.type)

        client.close()
    }

    @Test
    fun createALineOfSeveralUploadedFiles() = runTest {
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()
            respond(
                content = lineJson(301, "2 images"),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        client.forAccount("12345").campfires.createLine(
            campfireId = 42,
            body = CreateCampfireLineBody(type = "upload", name = "2 images", sgid = listOf("sgid-one", "sgid-two")),
        )

        assertEquals(
            json.parseToJsonElement("""{"type":"upload","name":"2 images","sgid":["sgid-one","sgid-two"]}"""),
            json.parseToJsonElement(capturedBody!!),
        )
        client.close()
    }

    /** Basecamp takes a chatbot's command and answers no line: 202 with no body. */
    @Test
    fun aChatbotCommandAnswersNoLine() = runTest {
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()
            respond(content = "", status = HttpStatusCode.Accepted)
        }

        val line = client.forAccount("12345").campfires.createLine(
            campfireId = 42,
            body = CreateCampfireLineBody(
                content = "!deploy beta", type = "integration_command", serviceName = "deploy", command = "beta",
            ),
        )

        assertNull(line)
        assertEquals(
            json.parseToJsonElement(
                """{"content":"!deploy beta","type":"integration_command","service_name":"deploy","command":"beta"}""",
            ),
            json.parseToJsonElement(capturedBody!!),
        )
        client.close()
    }

    @Test
    fun anUploadCarriesItsUuid() = runTest {
        val queries = mutableListOf<String>()
        val client = mockClient { request ->
            queries += request.url.encodedQuery
            respond(
                content = lineJson(302, "a.png"),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val campfires = client.forAccount("12345").campfires

        campfires.createUpload(42, byteArrayOf(1), "image/png", "a.png", CreateCampfireUploadOptions(uuid = "abc-123"))
        campfires.createUpload(42, byteArrayOf(1), "image/png", "a.png")

        assertEquals(listOf("name=a.png&uuid=abc-123", "name=a.png"), queries)
        client.close()
    }

    // The quoted line's status and type are the open RecordingStatus and
    // RecordingType (SPEC.md §10 "Open Enums"): a value this SDK does not list
    // decodes, keeps its raw string, and re-encodes unchanged.
    @Test
    fun getLineKeepsAnUnknownOriginalStatusAndType() = runTest {
        val client = mockClient { _ ->
            val reply = lineJson(301, "Morning!").trimEnd('}') + """,
                "original_id": 300,
                "original": {
                    "id": 300, "status": "frozen", "title": "Hello everyone!",
                    "created_at": "2025-01-01T00:00:00Z", "type": "Chat::Lines::Poll",
                    "url": "https://3.basecampapi.com/12345/buckets/1/chats/42/lines/300.json",
                    "app_url": "https://3.basecamp.com/12345/buckets/1/chats/42/lines/300",
                    "creator": {"id": 1, "name": "Test User", "avatar_url": "https://example.com/a.png"}
                }
            }"""
            respond(
                content = reply,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val original = client.forAccount("12345").campfires.getLine(campfireId = 42, lineId = 301).original!!
        assertEquals("frozen", original.status.value)
        assertFalse(original.status.isKnown)
        assertEquals("Chat::Lines::Poll", original.type.value)
        assertFalse(original.type.isKnown)

        val out = json.parseToJsonElement(json.encodeToString(CampfireLineOriginal.serializer(), original)).jsonObject
        assertEquals("frozen", out["status"]!!.jsonPrimitive.content)
        assertEquals("Chat::Lines::Poll", out["type"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun getLine() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/chats/42/lines/300.json"))

            respond(
                content = lineJson(300, "Hello everyone!"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val line = account.campfires.getLine(campfireId = 42, lineId = 300)

        assertEquals(300L, line.id)
        assertEquals("Chat::Lines::Text", line.type)

        client.close()
    }

    @Test
    fun updateLine() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            capturedBody = request.body.toByteArray().decodeToString()
            assertTrue(request.url.encodedPath.contains("/chats/42/lines/300.json"))

            // BC3 #14536: a JSON line update answers 200 with the line.
            respond(
                content = lineJson(300, "<div>Edited!</div>"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val line = account.campfires.updateLine(
            campfireId = 42,
            lineId = 300,
            body = UpdateCampfireLineBody(content = "Edited!"),
        )

        assertEquals(HttpMethod.Put, capturedMethod)
        assertEquals(300L, line.id)
        assertEquals("<div>Edited!</div>", line.content)

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("Edited!", bodyJson["content"]!!.jsonPrimitive.content)
        assertEquals(setOf("content"), bodyJson.keys)

        client.close()
    }

    @Test
    fun updateLineValidationThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Unprocessable"}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.campfires.updateLine(
                campfireId = 42,
                lineId = 300,
                body = UpdateCampfireLineBody(content = "Edited!"),
            )
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Validation) {
            assertEquals("Unprocessable", e.message)
        }

        client.close()
    }

    @Test
    fun getChatbotAsNonAdminOmitsBothAdminOnlyUrls() = runTest {
        // command_url and lines_url are admin-only in responses: a non-admin
        // requester gets neither key at all (absent, not null).
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertTrue(request.url.encodedPath.contains("/buckets/100/chats/200/integrations/300.json"))

            respond(
                content = """{
                    "id": 300,
                    "created_at": "2022-11-22T08:25:04.466Z",
                    "updated_at": "2022-11-22T08:25:04.466Z",
                    "service_name": "Capistrano",
                    "url": "https://3.basecampapi.com/12345/buckets/100/chats/200/integrations/300.json",
                    "app_url": "https://3.basecamp.com/12345/buckets/100/chats/200/integrations/300"
                }""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val chatbot = account.campfires.getChatbot(bucketId = 100, campfireId = 200, chatbotId = 300)

        assertEquals(300L, chatbot.id)
        assertEquals("Capistrano", chatbot.serviceName)
        assertEquals(null, chatbot.commandUrl)
        assertEquals(null, chatbot.linesUrl)

        client.close()
    }

    @Test
    fun deleteLine() = runTest {
        var capturedMethod: HttpMethod? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            assertTrue(request.url.encodedPath.contains("/chats/42/lines/300.json"))

            respond(
                content = "",
                status = HttpStatusCode.NoContent,
            )
        }

        val account = client.forAccount("12345")
        account.campfires.deleteLine(campfireId = 42, lineId = 300)

        assertEquals(HttpMethod.Delete, capturedMethod)

        client.close()
    }
}
