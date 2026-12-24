package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateProjectBody
import com.basecamp.sdk.generated.services.ListProjectsDirectoryOptions
import com.basecamp.sdk.generated.services.ListProjectsOptions
import com.basecamp.sdk.generated.services.UpdateProjectBody
import com.basecamp.sdk.generated.services.UpdateProjectWallpaperOptions
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ProjectsServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    private fun projectJson(id: Long, name: String, description: String? = null, starred: Boolean = false) = """{
        "id": $id, "status": "active", "name": "$name",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "start_date": "2024-01-01", "end_date": "2024-03-31",
        "url": "https://3.basecampapi.com/12345/projects/$id.json",
        "app_url": "https://3.basecamp.com/12345/projects/$id", "people": {"team": {"count": 0, "sample": []}},
        "star_url": "https://3.basecampapi.com/12345/buckets/$id/stars.json",
        "bookmarked": true, "starred": $starred,
        "dock": []
        ${if (description != null) """, "description": "$description"""" else ""}
    }"""

    @Test
    fun listProjects() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/projects.json"))
            assertEquals("Bearer test-token", request.headers["Authorization"])

            respond(
                content = """[
                    ${projectJson(1, "Project Alpha", starred = true)},
                    ${projectJson(2, "Project Beta")}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("2"),
                ),
            )
        }

        val account = client.forAccount("12345")
        val projects = account.projects.list()

        assertEquals(2, projects.size)
        assertEquals(1L, projects[0].id)
        assertEquals("Project Alpha", projects[0].name)
        assertEquals(2L, projects[1].id)
        assertEquals("Project Beta", projects[1].name)
        // starred implies bookmarked, never the reverse: Beta is pinned but unstarred.
        assertEquals(listOf(true, true), projects.map { it.bookmarked })
        assertEquals(listOf(true, false), projects.map { it.starred })
        assertEquals("https://3.basecampapi.com/12345/buckets/2/stars.json", projects[1].starUrl)
        assertEquals(2L, projects.meta.totalCount)

        client.close()
    }

    @Test
    fun listProjectsWithStatusFilter() = runTest {
        var capturedUrl: String? = null

        val client = mockClient { request ->
            capturedUrl = request.url.toString()
            respond(
                content = """[]""",
                status = HttpStatusCode.OK,
                headers = headersOf(
                    HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    "X-Total-Count" to listOf("0"),
                ),
            )
        }

        val account = client.forAccount("12345")
        account.projects.list(options = ListProjectsOptions(status = "archived"))

        assertTrue(capturedUrl!!.contains("status=archived"), "URL should contain status filter: $capturedUrl")
        client.close()
    }

    @Test
    fun getProject() = runTest {
        val client = mockClient { request ->
            assertTrue(request.url.encodedPath.contains("/projects/42.json"))

            respond(
                content = projectJson(42, "My Project", "A test project"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val project = account.projects.get(projectId = 42)

        assertEquals(42L, project.id)
        assertEquals("My Project", project.name)
        assertEquals("A test project", project.description)
        assertEquals(CalendarDate.parse("2024-01-01"), project.startDate)
        assertEquals(CalendarDate.parse("2024-03-31"), project.endDate)

        client.close()
    }

    @Test
    fun createProject() = runTest {
        var capturedBody: String? = null

        val client = mockClient { request ->
            assertEquals(HttpMethod.Post, request.method)
            assertTrue(request.url.encodedPath.contains("/projects.json"))
            capturedBody = request.body.toByteArray().decodeToString()

            respond(
                content = projectJson(99, "New Project"),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val project = account.projects.create(
            body = CreateProjectBody(name = "New Project", description = "Created via SDK"),
        )

        assertEquals(99L, project.id)
        assertEquals("New Project", project.name)

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("New Project", bodyJson["name"]!!.jsonPrimitive.content)
        assertEquals("Created via SDK", bodyJson["description"]!!.jsonPrimitive.content)

        client.close()
    }

    @Test
    fun updateProject() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedBody: String? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            capturedBody = request.body.toByteArray().decodeToString()
            assertTrue(request.url.encodedPath.contains("/projects/42.json"))

            respond(
                content = projectJson(42, "Updated Name"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val project = account.projects.update(
            projectId = 42,
            body = UpdateProjectBody(name = "Updated Name"),
        )

        assertEquals(HttpMethod.Put, capturedMethod)
        assertEquals(42L, project.id)
        assertEquals("Updated Name", project.name)

        val bodyJson = json.parseToJsonElement(capturedBody!!).jsonObject
        assertEquals("Updated Name", bodyJson["name"]!!.jsonPrimitive.content)

        client.close()
    }

    // The recently-visited list is the standard projection plus bookmarked
    // only — the wire omits starred here (BC3 #13043).
    private fun recentProjectJson(id: Long, name: String, bookmarked: Boolean) = """{
        "id": $id, "status": "active", "name": "$name",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/12345/projects/$id.json",
        "app_url": "https://3.basecamp.com/12345/projects/$id", "people": {"team": {"count": 0, "sample": []}},
        "star_url": "https://3.basecampapi.com/12345/buckets/$id/stars.json",
        "bookmarked": $bookmarked,
        "dock": []
    }"""

    @Test
    fun listRecentProjects() = runTest {
        val client = mockClient { request ->
            assertEquals("/12345/my/recent_projects.json", request.url.encodedPath)

            respond(
                content = """[
                    ${recentProjectJson(2, "Visited Last", bookmarked = true)},
                    ${recentProjectJson(1, "Visited First", bookmarked = false)}
                ]""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        val projects = account.projects.listRecentProjects()

        assertEquals(listOf(2L, 1L), projects.map { it.id })
        assertEquals(listOf(true, false), projects.map { it.bookmarked })
        assertEquals(listOf(null, null), projects.map { it.starred })

        client.close()
    }

    @Test
    fun recordProjectVisit() = runTest {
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
        account.projects.recordProjectVisit(projectId = 42)

        assertEquals(HttpMethod.Post, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/projects/42/recent_visit.json"))

        client.close()
    }

    @Test
    fun joinProject() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null
        var capturedBodyLength: Long? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath
            capturedBodyLength = request.body.contentLength ?: 0L

            respond(
                content = "",
                status = HttpStatusCode.Created,
            )
        }

        val account = client.forAccount("12345")
        account.projects.joinProject(projectId = 42)

        assertEquals(HttpMethod.Post, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/buckets/42/admissions.json"))
        assertEquals(0L, capturedBodyLength)

        client.close()
    }

    // A person who already has access gets a 302 to the project. No write's
    // redirect is followed, so it surfaces as an API error carrying 302: the
    // person is on the project either way.
    @Test
    fun joinProjectAlreadyOnProjectIsA302ApiError() = runTest {
        val paths = mutableListOf<String>()
        val client = mockClient { request ->
            paths += "${request.method.value} ${request.url.encodedPath}"
            if (request.method == HttpMethod.Post) {
                respond(
                    content = "",
                    status = HttpStatusCode.Found,
                    headers = headersOf(HttpHeaders.Location, "https://3.basecampapi.com/12345/projects/42"),
                )
            } else {
                respond(
                    content = """{"id": 42}""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }

        val account = client.forAccount("12345")
        try {
            account.projects.joinProject(projectId = 42)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Api) {
            assertEquals(302, e.httpStatus)
        }
        assertEquals(listOf("POST /12345/buckets/42/admissions.json"), paths)

        client.close()
    }

    // A missing project, or one whose policy doesn't admit the person.
    @Test
    fun joinProjectNotFoundThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.projects.joinProject(projectId = 999)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.NotFound) {
            assertEquals(404, e.httpStatus)
        }

        client.close()
    }

    // An inaccessible project answers 404; archived/trashed ones still 204.
    @Test
    fun recordProjectVisitNotFoundThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.projects.recordProjectVisit(projectId = 999)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.NotFound) {
            assertEquals(404, e.httpStatus)
        }

        client.close()
    }

    @Test
    fun trashProject() = runTest {
        var capturedMethod: HttpMethod? = null

        val client = mockClient { request ->
            capturedMethod = request.method
            assertTrue(request.url.encodedPath.contains("/projects/42.json"))

            respond(
                content = "",
                status = HttpStatusCode.NoContent,
            )
        }

        val account = client.forAccount("12345")
        account.projects.trash(projectId = 42)

        assertEquals(HttpMethod.Delete, capturedMethod)

        client.close()
    }

    @Test
    fun archiveProject() = runTest {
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
        account.projects.archive(projectId = 42)

        assertEquals(HttpMethod.Put, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/projects/42/status/archived.json"))

        client.close()
    }

    @Test
    fun unarchiveProject() = runTest {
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
        account.projects.unarchive(projectId = 42)

        assertEquals(HttpMethod.Put, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/projects/42/status/active.json"))

        client.close()
    }

    // The admin pro pack can limit archiving to admins and the project's creator,
    // which bc3 answers with `head :forbidden`.
    @Test
    fun archiveProjectForbiddenThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Access denied"}""",
                status = HttpStatusCode.Forbidden,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.projects.archive(projectId = 42)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }

    // The only behavioural evidence for ProjectLimitError. A 507 is an account
    // limit, so it maps to limit_exceeded and is NOT retryable — no backoff frees
    // a project slot (SPEC.md §6, step 11).
    @Test
    fun unarchiveProjectAtProjectLimitThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "The project limit for this account has been reached."}""",
                status = HttpStatusCode.InsufficientStorage,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.projects.unarchive(projectId = 42)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.LimitExceeded) {
            assertEquals(507, e.httpStatus)
            assertEquals("The project limit for this account has been reached.", e.message)
            assertTrue(!e.retryable, "an account limit is never retryable")
        }

        client.close()
    }

    @Test
    fun projectNotFoundThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val account = client.forAccount("12345")
        try {
            account.projects.get(projectId = 999)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.NotFound) {
            assertEquals("Not found", e.message)
        }

        client.close()
    }

    @Test
    fun listProjectsPaginated() = runTest {
        val client = mockClient { request ->
            val page = request.url.parameters["page"]?.toIntOrNull() ?: 1

            when (page) {
                1 -> respond(
                    content = """[${projectJson(1, "P1")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "Link" to listOf("""<https://3.basecampapi.com/12345/projects.json?page=2>; rel="next""""),
                        "X-Total-Count" to listOf("2"),
                    ),
                )
                else -> respond(
                    content = """[${projectJson(2, "P2")}]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                    ),
                )
            }
        }

        val account = client.forAccount("12345")
        val projects = account.projects.list()

        assertEquals(2, projects.size)
        assertEquals(1L, projects[0].id)
        assertEquals(2L, projects[1].id)

        client.close()
    }

    @Test
    fun getProjectDecodesWallpaper() = runTest {
        val client = mockClient { _ ->
            respond(
                content = projectJson(42, "Walled").trimEnd().removeSuffix("}") +
                    """, "wallpaper": {"url": "https://3.basecampapi.com/12345/projects/42/wallpaper?v=1669139787", "mode": "tile"}}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val project = client.forAccount("12345").projects.get(projectId = 42)

        assertEquals("tile", project.wallpaper?.mode)
        assertEquals("https://3.basecampapi.com/12345/projects/42/wallpaper?v=1669139787", project.wallpaper?.url)

        client.close()
    }

    @Test
    fun updateProjectSendsWallpaperMode() = runTest {
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedBody = request.body.toByteArray().decodeToString()
            respond(
                content = projectJson(42, "Walled"),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        client.forAccount("12345").projects.update(42, UpdateProjectBody(name = "Walled", wallpaperMode = "fill"))

        assertEquals("fill", json.parseToJsonElement(capturedBody!!).jsonObject["wallpaper_mode"]?.jsonPrimitive?.content)

        client.close()
    }

    @Test
    fun updateProjectWallpaperSendsMultipartWithMode() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedUrl: Url? = null
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedUrl = request.url
            capturedBody = request.body.toByteArray().decodeToString()
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.updateProjectWallpaper(
            projectId = 42,
            data = "fake-webp-data".encodeToByteArray(),
            filename = "beach.webp",
            contentType = "image/webp",
            options = UpdateProjectWallpaperOptions(mode = "tile"),
        )

        assertEquals(HttpMethod.Put, capturedMethod)
        assertTrue(capturedUrl!!.encodedPath.endsWith("/projects/42/wallpaper.json"))
        assertEquals("tile", capturedUrl!!.parameters["mode"])
        assertTrue(capturedBody!!.contains("name=\"wallpaper\"; filename=\"beach.webp\""), capturedBody)
        assertTrue(capturedBody!!.contains("fake-webp-data"), capturedBody)

        client.close()
    }

    @Test
    fun updateProjectWallpaperOmitsModeWhenAbsent() = runTest {
        var capturedUrl: Url? = null
        val client = mockClient { request ->
            capturedUrl = request.url
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.updateProjectWallpaper(
            projectId = 42,
            data = "data".encodeToByteArray(),
            filename = "beach.png",
            contentType = "image/png",
        )

        assertEquals(null, capturedUrl!!.parameters["mode"])

        client.close()
    }

    @Test
    fun updateProjectWallpaperRefusedFormatThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Wallpaper is not an allowed image type"}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").projects.updateProjectWallpaper(
                projectId = 42,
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
    fun removeProjectWallpaper() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.removeProjectWallpaper(projectId = 42)

        assertEquals(HttpMethod.Delete, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/projects/42/wallpaper.json"))

        client.close()
    }

    @Test
    fun removeProjectWallpaperForbiddenThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Access denied"}""",
                status = HttpStatusCode.Forbidden,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").projects.removeProjectWallpaper(projectId = 42)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }
    @Test
    fun updateProjectLogoSendsMultipartWithMode() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedUrl: Url? = null
        var capturedBody: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedUrl = request.url
            capturedBody = request.body.toByteArray().decodeToString()
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.updateProjectLogo(
            projectId = 42,
            data = "fake-webp-data".encodeToByteArray(),
            filename = "beach.webp",
            contentType = "image/webp",
        )

        assertEquals(HttpMethod.Put, capturedMethod)
        assertTrue(capturedUrl!!.encodedPath.endsWith("/projects/42/logo.json"))
        assertTrue(capturedBody!!.contains("name=\"logo\"; filename=\"beach.webp\""), capturedBody)
        assertTrue(capturedBody!!.contains("fake-webp-data"), capturedBody)

        client.close()
    }

    @Test
    fun updateProjectLogoOmitsModeWhenAbsent() = runTest {
        var capturedUrl: Url? = null
        val client = mockClient { request ->
            capturedUrl = request.url
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.updateProjectLogo(
            projectId = 42,
            data = "data".encodeToByteArray(),
            filename = "beach.png",
            contentType = "image/png",
        )

        assertEquals(null, capturedUrl!!.parameters["mode"])

        client.close()
    }

    @Test
    fun updateProjectLogoRefusedFormatThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Logo is not an allowed image type"}""",
                status = HttpStatusCode.UnprocessableEntity,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").projects.updateProjectLogo(
                projectId = 42,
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
    fun removeProjectLogo() = runTest {
        var capturedMethod: HttpMethod? = null
        var capturedPath: String? = null
        val client = mockClient { request ->
            capturedMethod = request.method
            capturedPath = request.url.encodedPath
            respond(content = "", status = HttpStatusCode.NoContent)
        }

        client.forAccount("12345").projects.removeProjectLogo(projectId = 42)

        assertEquals(HttpMethod.Delete, capturedMethod)
        assertTrue(capturedPath!!.endsWith("/projects/42/logo.json"))

        client.close()
    }

    @Test
    fun removeProjectLogoForbiddenThrows() = runTest {
        val client = mockClient { _ ->
            respond(
                content = """{"error": "Access denied"}""",
                status = HttpStatusCode.Forbidden,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        try {
            client.forAccount("12345").projects.removeProjectLogo(projectId = 42)
            assertTrue(false, "Should have thrown")
        } catch (e: BasecampException.Forbidden) {
            assertEquals(403, e.httpStatus)
        }

        client.close()
    }

    private fun directoryEntryJson(id: Long, name: String, color: String?, extra: String = "") = """{
        "id": $id, "status": "active", "name": "$name",
        "app_url": "https://3.basecamp.com/12345/projects/$id", "people": {"team": {"count": 0, "sample": []}},
        "bookmark_url": "https://3.basecampapi.com/12345/my/bookmarks/BAh7.json",
        "star_url": "https://3.basecampapi.com/12345/buckets/$id/stars.json",
        "bookmarked": false, "color": ${if (color == null) "null" else "\"$color\""}, "can_join": true
        $extra
    }"""

    @Test
    fun listProjectsDirectoryFollowsLinkPagination() = runTest {
        val requested = mutableListOf<Url>()
        val client = mockClient { request ->
            requested += request.url
            if (request.url.parameters["page"] == null) {
                respond(
                    content = """[
                        ${directoryEntryJson(2085958499, "Launch", "#3b8fd8", """, "description": "Ship it", "client_name": "Honcho Design"""")},
                        ${directoryEntryJson(2085958500, "Launch party", null)}
                    ]""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(
                        HttpHeaders.ContentType to listOf(ContentType.Application.Json.toString()),
                        "X-Total-Count" to listOf("3"),
                        "Link" to listOf("<https://3.basecampapi.com/12345/projects/directory.json?name_filter=Launch&page=2>; rel=\"next\""),
                    ),
                )
            } else {
                respond(
                    content = "[${directoryEntryJson(2085958501, "Launch retro", null)}]",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }

        val entries = client.forAccount("12345").projects.listProjectsDirectory(
            ListProjectsDirectoryOptions(nameFilter = "Launch", showArchivedAndTrashed = true),
        )

        assertEquals("/12345/projects/directory.json", requested[0].encodedPath)
        assertEquals("Launch", requested[0].parameters["name_filter"])
        assertEquals("true", requested[0].parameters["show_archived_and_trashed"])
        assertEquals(2, requested.size)
        assertEquals(listOf(2085958499L, 2085958500L, 2085958501L), entries.map { it.id })
        assertEquals(3L, entries.meta.totalCount)
        assertEquals("#3b8fd8", entries[0].color)
        assertEquals("Honcho Design", entries[0].clientName)
        assertNull(entries[1].color, "an unset colour is JSON null")
        assertTrue(entries[1].canJoin)
        client.close()
    }

    @Test
    fun listProjectsDirectorySendsInactiveView() = runTest {
        val requested = mutableListOf<Url>()
        val client = mockClient { request ->
            requested += request.url
            respond(
                content = "[${directoryEntryJson(2085958500, "Launch party", null)}]",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val entries = client.forAccount("12345").projects.listProjectsDirectory(
            ListProjectsDirectoryOptions(view = "inactive"),
        )

        assertEquals("inactive", requested.single().parameters["view"])
        assertEquals(listOf(2085958500L), entries.map { it.id })
        client.close()
    }

    @Test
    fun listProjectsDirectoryForbiddenThrows() = runTest {
        val client = mockClient {
            respond(
                content = """{"error":"Forbidden"}""",
                status = HttpStatusCode.Forbidden,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        assertFailsWith<BasecampException.Forbidden> { client.forAccount("12345").projects.listProjectsDirectory() }
        client.close()
    }

    @Test
    fun homeReadsPinnedProjectsStacksAndOrder() = runTest {
        val client = mockClient { request ->
            assertEquals(HttpMethod.Get, request.method)
            assertEquals("/12345/home.json", request.url.encodedPath)
            respond(
                content = """{
                    "projects": [${projectJson(2085958499, "Launch")}],
                    "stacks": [
                        {"id": 2085958700, "name": "Marketing", "type": "Stack",
                         "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
                         "bucket_ids": [2085958499], "is_emoji_only_name": false,
                         "star_url": "https://3.basecampapi.com/12345/stacks/2085958700/star.json",
                         "gauges_url": "https://3.basecampapi.com/12345/reports/gauges.json?bucket_ids=2085958499",
                         "gauges_app_url": "https://3.basecamp.com/12345/reports/gauges?bucket_ids=2085958499",
                         "color": null, "image_url": null,
                         "url": "https://3.basecampapi.com/12345/stacks/2085958700.json", "bookmarked": true}
                    ],
                    "ordered_root_bucket_ids": [2085958700, 2085958499]
                }""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        val home = client.forAccount("12345").projects.home()

        assertEquals(2085958499L, home.projects.single().id)
        val stack = home.stacks.single()
        assertEquals("Marketing", stack.name)
        assertEquals(listOf(2085958499L), stack.bucketIds)
        assertEquals(true, stack.bookmarked)
        // gauges_url is the API's gauges list; gauges_app_url the web page.
        assertEquals("https://3.basecampapi.com/12345/reports/gauges.json?bucket_ids=2085958499", stack.gaugesUrl)
        assertEquals("https://3.basecamp.com/12345/reports/gauges?bucket_ids=2085958499", stack.gaugesAppUrl)
        assertEquals(listOf(2085958700L, 2085958499L), home.orderedRootBucketIds)
        client.close()
    }

    @Test
    fun homeNotFoundThrows() = runTest {
        val client = mockClient {
            respond(
                content = """{"error":"Not found"}""",
                status = HttpStatusCode.NotFound,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        assertFailsWith<BasecampException.NotFound> { client.forAccount("12345").projects.home() }
        client.close()
    }
}
