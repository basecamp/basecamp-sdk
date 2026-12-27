package com.basecamp.sdk

import com.basecamp.sdk.generated.campfires
import com.basecamp.sdk.generated.models.Campfire
import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.models.ProjectPeople
import com.basecamp.sdk.generated.models.ProjectStatus
import com.basecamp.sdk.generated.models.ProjectTeam
import com.basecamp.sdk.generated.models.StarLink
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CampfiresApi
import com.basecamp.sdk.generated.services.ListCampfiresOptions
import com.basecamp.sdk.generated.services.ProjectsApi
import com.basecamp.sdk.generated.services.TodosApi
import com.basecamp.sdk.generated.todos
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue
import kotlin.time.Instant

/** App code under test: depends on the interface, never on the class. */
private suspend fun projectName(projects: ProjectsApi, projectId: Long): String =
    projects.get(projectId).name

class ServiceFakeTest {

    private val project = Project(
        id = 100, status = ProjectStatus.ACTIVE,
        createdAt = Instant.parse("2025-01-01T00:00:00Z"), updatedAt = Instant.parse("2025-01-01T00:00:00Z"),
        name = "Test Project", url = "https://3.basecampapi.com/12345/projects/100.json",
        appUrl = "https://3.basecamp.com/12345/projects/100",
        people = ProjectPeople(ProjectTeam(count = 0, sample = emptyList())),
    )

    /** The fake an app test writes: the one method its test reaches. */
    private fun fakeProjects() = object : ProjectsApi {
        override suspend fun get(projectId: Long, requestOptions: RequestOptions) = project
    }

    @Test
    fun fakeAnswersTheMethodItOverrides() = runTest {
        assertEquals("Test Project", projectName(fakeProjects(), 100))
    }

    @Test
    fun fakeThrowsNotImplementedForEveryOtherMethod() = runTest {
        val error = assertFailsWith<NotImplementedError> { fakeProjects().list() }
        assertEquals("ProjectsApi.list is not faked: override it in your fake", error.message)
    }

    /** A link sibling (SPEC.md §24) is a member too, so a fake can answer a call by link. */
    @Test
    fun fakeAnswersACallByLink() = runTest {
        val starred = mutableListOf<String>()
        val projects: ProjectsApi = object : ProjectsApi {
            override suspend fun starBucketByLink(link: StarLink, requestOptions: RequestOptions) {
                starred += link.url
            }
        }
        val link = StarLink("https://3.basecampapi.com/12345/buckets/100/stars.json")
        projects.starBucketByLink(link)
        projects.starBucketByLink(link, RequestOptions.Default)
        assertEquals(listOf(link.url, link.url), starred)

        val error = assertFailsWith<NotImplementedError> { fakeProjects().unstarBucketByLink(link) }
        assertEquals("ProjectsApi.unstarBucketByLink is not faked: override it in your fake", error.message)
    }

    /** A PaginationOptions compatibility overload forwards to the primary, faked or not. */
    @Test
    fun compatibilityOverloadForwardsToTheFakedPrimary() = runTest {
        var seen: ListCampfiresOptions? = null
        val fake = object : CampfiresApi {
            override suspend fun list(options: ListCampfiresOptions, requestOptions: RequestOptions): ListResult<Campfire> {
                seen = options
                return ListResult(emptyList(), ListMeta(totalCount = 0, truncated = false))
            }
        }
        fake.list(PaginationOptions(maxItems = 3, page = 2))
        assertEquals(ListCampfiresOptions(maxItems = 3, page = 2), seen)
    }

    /** The real services behind the interface type go to the wire. */
    @Test
    fun realServicesSatisfyTheInterfaces() = runTest {
        val paths = mutableListOf<String>()
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                paths += request.url.encodedPath
                respond(
                    content = """{"id": 100, "status": "active", "name": "Test Project",
                        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
                        "url": "https://3.basecampapi.com/12345/projects/100.json",
                        "app_url": "https://3.basecamp.com/12345/projects/100", "people": {"team": {"count": 0, "sample": []}}}""",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        val account = client.forAccount("12345")

        assertEquals("Test Project", projectName(account.projects, 100))
        assertEquals(listOf("/12345/projects/100.json"), paths)

        // A hand-written subclass (composites) and a compat-overload service
        // are interface instances too.
        val todos: TodosApi = account.todos
        val campfires: CampfiresApi = account.campfires
        assertTrue(todos === account.todos && campfires === account.campfires)
        client.close()
    }
}
