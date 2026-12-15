package com.basecamp.sdk

import com.basecamp.sdk.generated.people
import com.basecamp.sdk.generated.services.ListProjectAutocompletablesOptions
import com.basecamp.sdk.generated.services.UpdateProjectClientAccessBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PeopleServiceTest {

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    private fun personJson(id: Long, name: String, email: String = "test@example.com", admin: Boolean = false) = """{
        "id": $id, "name": "$name",
        "email_address": "$email",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "admin": $admin, "owner": false, "client": false, "employee": false,
        "can_manage_projects": false, "can_manage_people": false,
        "can_ping": true, "can_access_timesheet": false, "can_access_hill_charts": false
    }"""

    @Test
    fun listPeople() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/people.json"))
            assertEquals("Bearer test-token", request.headers["Authorization"])

            respond(
                content = """[
                    ${personJson(1, "Alice")},
                    ${personJson(2, "Bob", admin = true)}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("2"),
                ),
            )
        }

        val account = client.forAccount("12345")
        val people = account.people.list()

        assertEquals(2, people.size)
        assertEquals(1L, people[0].id)
        assertEquals("Alice", people[0].name)
        assertEquals(false, people[0].admin)
        assertEquals(2L, people[1].id)
        assertEquals("Bob", people[1].name)
        assertEquals(true, people[1].admin)

        client.close()
    }

    @Test
    fun getPerson() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/people/42.json"))

            respond(
                content = personJson(42, "Charlie", "charlie@example.com"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val person = account.people.get(personId = 42)

        assertEquals(42L, person.id)
        assertEquals("Charlie", person.name)
        assertEquals("charlie@example.com", person.emailAddress)

        client.close()
    }

    @Test
    fun aPersonCarriesDatesAwayAndRemoval() = runTest {
        val client = mockClient { request ->
            val person = if (request.url.encodedPath.endsWith("/people/1.json")) {
                """{"id": 1, "name": "Away", "out_of_office":
                    {"start_date": "Sep 01", "end_date": "Oct 10", "back_on_date": "Oct 11"}}"""
            } else {
                """{"id": 2, "name": "Removed", "tombstoned_at": "2026-05-28T17:22:27.508Z"}"""
            }
            respond(
                content = person,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val account = client.forAccount("12345")

        // Display strings, not dates.
        val away = account.people.get(personId = 1)
        assertEquals("Sep 01", away.outOfOffice?.startDate)
        assertEquals("Oct 10", away.outOfOffice?.endDate)
        assertEquals("Oct 11", away.outOfOffice?.backOnDate)
        assertNull(away.tombstonedAt)

        val removed = account.people.get(personId = 2)
        assertEquals("2026-05-28T17:22:27.508Z", removed.tombstonedAt?.toString())
        assertNull(removed.outOfOffice)

        client.close()
    }

    @Test
    fun getMyProfile() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/my/profile.json"))

            respond(
                content = personJson(1, "Me", "me@example.com", admin = true),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val me = account.people.me()

        assertEquals(1L, me.id)
        assertEquals("Me", me.name)
        assertEquals(true, me.admin)

        client.close()
    }

    @Test
    fun listPingablePeople() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/circles/people.json"))

            respond(
                content = """[${personJson(1, "Alice")}]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("1"),
                ),
            )
        }

        val account = client.forAccount("12345")
        val people = account.people.listPingable()

        assertEquals(1, people.size)
        assertEquals("Alice", people[0].name)
        assertEquals(true, people[0].canPing)

        client.close()
    }

    @Test
    fun listPeopleForProject() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/projects/5/people.json"))

            respond(
                content = """[
                    ${personJson(1, "Alice")},
                    ${personJson(2, "Bob")}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("2"),
                ),
            )
        }

        val account = client.forAccount("12345")
        val people = account.people.listForProject(projectId = 5)

        assertEquals(2, people.size)
        assertEquals(1L, people[0].id)
        assertEquals(2L, people[1].id)

        client.close()
    }

    @Test
    fun personNotFoundThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.people.get(personId = 999)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.NotFound) {
            assertEquals("Not found", e.message)
        }

        client.close()
    }

    @Test
    fun listPeoplePaginated() = runTest {
        val client = mockClient { request ->
            val page = request.url.parameters["page"]?.toIntOrNull() ?: 1

            when (page) {
                1 -> respond(
                    content = """[${personJson(1, "Alice")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Link" to listOf("""<https://3.basecampapi.com/12345/people.json?page=2>; rel="next""""),
                        "X-Total-Count" to listOf("2"),
                    ),
                )
                else -> respond(
                    content = """[${personJson(2, "Bob")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    ),
                )
            }
        }

        val account = client.forAccount("12345")
        val people = account.people.list()

        assertEquals(2, people.size)
        assertEquals("Alice", people[0].name)
        assertEquals("Bob", people[1].name)

        client.close()
    }

    @Test
    fun updateProjectClientAccess() = runTest {
        var capturedBody = ""
        val client = mockClient { request ->
            assertEquals(HttpMethod.Put, request.method)
            assertTrue(request.url.encodedPath.endsWith("/projects/100/people/client_users.json"))
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = """{
                    "granted": [${personJson(444, "annie@example.com", email = "annie@example.com").replace("\"client\": false", "\"client\": true")}],
                    "revoked": [${personJson(333, "Former Client").replace("\"client\": false", "\"client\": true")}]
                }""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val result = account.people.updateProjectClientAccess(
            projectId = 100,
            body = UpdateProjectClientAccessBody(
                revoke = listOf(333),
                create = listOf(buildJsonObject {
                    put("email_address", "annie@example.com")
                    put("company_name", "Springfield Elementary")
                }),
            ),
        )

        val sent = Json.parseToJsonElement(capturedBody).jsonObject
        assertNull(sent["grant"])
        assertEquals(listOf(333L), sent["revoke"]!!.jsonArray.map { it.jsonPrimitive.content.toLong() })
        val row = sent["create"]!!.jsonArray.single().jsonObject
        assertEquals("annie@example.com", row["email_address"]!!.jsonPrimitive.content)
        assertEquals("Springfield Elementary", row["company_name"]!!.jsonPrimitive.content)
        assertNull(row["name"], "name is optional; bc3 defaults it to the address")

        val granted = result.granted!!
        assertEquals(listOf(444L), granted.map { it.id })
        assertEquals(true, granted.single().client)
        assertEquals(listOf(333L), result.revoked!!.map { it.id })

        client.close()
    }

    // Clients must be enabled on the project first; bc3 answers `head :forbidden`.
    @Test
    fun updateProjectClientAccessForbiddenUntilEnabled() = runTest {
        val client = mockClient { _ ->
            respond(content = "", status = HttpStatusCode.Forbidden)
        }

        val account = client.forAccount("12345")
        try {
            account.people.updateProjectClientAccess(projectId = 100, body = UpdateProjectClientAccessBody(grant = listOf(111)))
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }

    // An invalid create row rejects the whole batch with the offending addresses.
    @Test
    fun updateProjectClientAccessInvalidRowIsValidation() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"errors": [{"email_address": "not-an-address", "messages": ["Email address must be valid"]}]}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.people.updateProjectClientAccess(
                projectId = 100,
                body = UpdateProjectClientAccessBody(create = listOf(buildJsonObject { put("email_address", "not-an-address") })),
            )
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Validation) {
            assertEquals(422, e.httpStatus)
        }

        client.close()
    }

    @Test
    fun enableProjectClients() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertTrue(request.url.encodedPath.endsWith("/projects/100/client_enablement.json"))

            respond(
                content = """{"clients_enabled": true}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val result = account.people.enableProjectClients(projectId = 100)

        assertTrue(result.clientsEnabled)

        client.close()
    }

    @Test
    fun disableProjectClients() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Delete, request.method)
            assertTrue(request.url.encodedPath.endsWith("/projects/100/client_enablement.json"))

            respond(
                content = """{"clients_enabled": false}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val result = account.people.disableProjectClients(projectId = 100)

        assertFalse(result.clientsEnabled)

        client.close()
    }

    // Disabling is refused while the project still has client users.
    @Test
    fun disableProjectClientsForbiddenWhileClientsRemain() = runTest {
        val client = mockClient { _ ->
            respond(content = "", status = HttpStatusCode.Forbidden)
        }

        val account = client.forAccount("12345")
        try {
            account.people.disableProjectClients(projectId = 100)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }

    @Test
    fun updateMyAvatarSendsOneAvatarFilePart() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null
        var capturedContentType: String? = null
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath
            capturedContentType = request.body.contentType?.toString()
            capturedBody = request.body.toByteArray().decodeToString()
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        val result: Unit = client.forAccount("12345").people.updateMyAvatar(
            data = "avatar-bytes".encodeToByteArray(),
            filename = "me.png",
            contentType = "image/png",
        )

        assertEquals(Unit, result)
        assertEquals(HttpMethod.Put, capturedMethod)
        assertEquals("/12345/my/avatar.json", capturedPath)
        assertTrue(capturedContentType!!.startsWith("multipart/form-data"), capturedContentType)
        val body = capturedBody!!
        assertEquals(1, Regex("Content-Disposition: form-data").findAll(body).count(), body)
        assertTrue(body.contains("name=\"avatar\"; filename=\"me.png\""), body)
        assertTrue(body.contains("Content-Type: image/png"), body)
        assertTrue(body.contains("\r\n\r\navatar-bytes\r\n"), body)

        client.close()
    }

    @Test
    fun updateMyAvatarRefusedImageThrowsValidation() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Avatar is not an allowed image type"}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").people.updateMyAvatar(
                data = "not an image".encodeToByteArray(),
                filename = "a.txt",
                contentType = "text/plain",
            )
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Validation) {
            assertEquals(422, e.httpStatus)
        }

        client.close()
    }

    @Test
    fun deleteMyAvatar() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        val result: Unit = client.forAccount("12345").people.deleteMyAvatar()

        assertEquals(Unit, result)
        assertEquals(HttpMethod.Delete, capturedMethod)
        assertEquals("/12345/my/avatar.json", capturedPath)

        client.close()
    }

    @Test
    fun deleteMyAvatarForbiddenThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Access denied"}""",
                status = HttpStatusCode.Forbidden,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").people.deleteMyAvatar()
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }

    // The project people-picker (BC3 #15048): person and group entries only.
    // BC3 reads each flag only as the string "true".
    @Test
    fun projectAutocompletablesSendsItsFlagsAndReadsPeopleAndGroups() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/12345/autocompletables/buckets/2085958499/people.json", request.url.encodedPath)
            assertEquals("team_users", request.url.parameters["people_scope"])
            assertEquals("true", request.url.parameters["include_groups"])
            assertEquals("true", request.url.parameters["exclude_agents"])
            assertEquals("true", request.url.parameters["mentionable"])
            respond(
                content = """[
                    {"type": "person", "value": 1049715938, "name": "Annie Bryan",
                     "avatar_url": "https://3.basecamp-static.com/195539477/people/BAh7/avatar",
                     "client": false, "agent": false, "employee": true, "company_id": 1033447817,
                     "company_name": "Honcho Design",
                     "mentionable": {"sgid": "BAh7CEkiCGdpZAY6BkVU", "gid": "gid://bc3/Person/1049715938",
                                     "name": "Annie Bryan", "type": "person"},
                     "out_of_office": {"start_date": "Dec 14", "end_date": "Dec 18", "back_on_date": "Dec 21"}},
                    {"type": "group", "value": "1049715913,1049715938", "name": "Programmers (2)",
                     "avatar_url": "https://3.basecamp-static.com/assets/icons/group.svg"}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val (person, group) = client.forAccount("12345").people.listProjectAutocompletables(
            2085958499L,
            ListProjectAutocompletablesOptions(
                peopleScope = "team_users",
                includeGroups = true,
                excludeAgents = true,
                mentionable = true,
            ),
        )

        assertEquals(kotlinx.serialization.json.JsonPrimitive(1049715938L), person.value)
        assertEquals("gid://bc3/Person/1049715938", person.mentionable?.gid)
        assertEquals("Dec 21", person.outOfOffice?.backOnDate)
        assertEquals(kotlinx.serialization.json.JsonPrimitive("1049715913,1049715938"), group.value)
        assertNull(group.rank)
        client.close()
    }

    @Test
    fun projectAutocompletablesMapsNotFound() = runTest {
        val client = mockClient {
            respond(
                content = """{"error":"Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        kotlin.test.assertFailsWith<BasecampException.NotFound> {
            client.forAccount("12345").people.listProjectAutocompletables(1L)
        }
        client.close()
    }
}
