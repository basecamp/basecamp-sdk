package com.basecamp.sdk

import com.basecamp.sdk.generated.models.TemplateAnchorKind
import com.basecamp.sdk.generated.services.CreateProjectFromTemplateBody
import com.basecamp.sdk.generated.services.CreateTemplateBody
import com.basecamp.sdk.generated.services.CreateTemplateLibraryCopyBody
import com.basecamp.sdk.generated.templates
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class TemplatesServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    @Test
    fun createProjectNestsBodyUnderProjectEnvelope() = runTest {
        var capturedRequest: HttpRequestData? = null
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedRequest = request
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = """{"id": 900, "status": "completed"}""",
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        account.templates.createProject(
            templateId = 456,
            body = CreateProjectFromTemplateBody(
                project = buildJsonObject {
                    put("name", "New Project")
                    put("description", "From template")
                },
            ),
        )

        assertEquals(HttpMethod.Post, capturedRequest!!.method)
        assertTrue(capturedRequest!!.url.encodedPath.endsWith("/templates/456/project_constructions.json"))

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertFalse(bodyJson.containsKey("name"))
        val project = bodyJson["project"]!!.jsonObject
        assertEquals("New Project", project["name"]!!.jsonPrimitive.content)
        assertEquals("From template", project["description"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun createProjectSendsEndDateUnderProjectEnvelope() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = """{"id": 598194964, "status": "pending"}""",
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        account.templates.createProject(
            templateId = 2085958507,
            body = CreateProjectFromTemplateBody(
                project = buildJsonObject {
                    put("name", "Marketing Campaign")
                    put("end_date", "2026-11-20")
                },
            ),
        )

        val project = json.parseToJsonElement(capturedBody!!).jsonObject["project"]!!.jsonObject
        assertEquals("2026-11-20", project["end_date"]!!.jsonPrimitive.content)
        assertFalse(project.containsKey("start_date"))

        client.close()
    }

    @Test
    fun anchorKindReadsBackAndIsSentOnlyWhenSet() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = """{"id": 2085958501, "name": "Launch", "created_at": "2022-10-28T08:23:58.169Z", "updated_at": "2022-11-22T17:56:27.363Z", "anchor_kind": "deadline"}""",
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val template = account.templates.create(CreateTemplateBody(name = "Launch", anchorKind = TemplateAnchorKind.DEADLINE))
        assertEquals(TemplateAnchorKind.DEADLINE, template.anchorKind)
        assertEquals("deadline", json.parseToJsonElement(capturedBody!!).jsonObject["anchor_kind"]!!.jsonPrimitive.content)

        account.templates.create(CreateTemplateBody(name = "Launch"))
        assertFalse(json.parseToJsonElement(capturedBody!!).jsonObject.containsKey("anchor_kind"))

        client.close()
    }

    @Test
    fun createProjectSendsStartDateUnderProjectEnvelope() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = """{"id": 598194962, "status": "pending"}""",
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        account.templates.createProject(
            templateId = 2085958507,
            body = CreateProjectFromTemplateBody(
                project = buildJsonObject {
                    put("name", "Marketing Campaign")
                    put("description", "For Client: Xyz Corp Conference")
                    put("start_date", "2026-09-01")
                },
            ),
        )

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertFalse(bodyJson.containsKey("start_date"))
        val project = bodyJson["project"]!!.jsonObject
        assertEquals("2026-09-01", project["start_date"]!!.jsonPrimitive.content)
        assertEquals("Marketing Campaign", project["name"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun createLibraryCopyExposesPeopleRequiringConfirmation() = runTest {
        val client = mockClient {
            respond(
                content = """{"error":"Adding people requires confirmation","people":[{"id":4,"name":"Victor","avatar_url":"https://example.test/avatar.png"}]}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val error = assertFailsWith<BasecampException.PeopleConfirmationRequired> {
            client.forAccount("12345").templates.createLibraryCopy(
                CreateTemplateLibraryCopyBody(
                    templateRecordingId = 3,
                    destinationParentId = 9,
                ),
            )
        }

        assertEquals(BasecampException.CODE_VALIDATION, error.code)
        assertEquals(4, error.people.single().id)
        assertEquals("Victor", error.people.single().name)
        client.close()
    }
}
