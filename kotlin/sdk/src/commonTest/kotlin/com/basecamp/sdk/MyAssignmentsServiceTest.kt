package com.basecamp.sdk

import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.myAssignments
import com.basecamp.sdk.generated.services.ListMyCompletedAssigningsOptions
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * The by-project, assigned-to-others and paged completed lists: the cursor a
 * Link carries goes back as it came, a project that repeats stays repeated,
 * and the paged completed list asks for page 1.
 */
class MyAssignmentsServiceTest {

    /** A cursor with the escaped characters a decode and a rebuild would change. */
    private val cursor = "eyJwYWdlIjoyfQ%2B%2F%3D%3D"

    private fun assignment(id: Long) =
        """{"id":$id,"content":"Task $id","due_on":null,"completed":false,"type":"todo","assignees":[],"comments_count":0,"has_description":false,
            "app_url":"https://3.basecamp.com/12345/buckets/2/todos/$id","children":[],
            "bucket":{"id":2,"name":"Project 2","app_url":"https://3.basecamp.com/12345/buckets/2"},
            "parent":{"id":20,"title":"List","app_url":"https://3.basecamp.com/12345/buckets/2/todolists/20"}}"""

    private fun project(id: Long, list: Long, vararg assignments: Long) =
        """{"id":$id,"name":"Project $id","app_url":"https://3.basecamp.com/12345/buckets/$id","starred":true,
            "lists":[{"id":$list,"type":"Kanban::OnHold","title":"List: Group","app_url":"https://3.basecamp.com/12345/buckets/$id/todolists/$list",
            "assignments":[${assignments.joinToString(",") { assignment(it) }}]}]}"""

    /** Answers a path's first request with [first] and a next link, and that link with [second]; records each request's path and query. */
    private fun twoPages(page: String, first: String, second: String, sent: MutableList<String>): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                sent += request.url.encodedPathAndQuery
                val last = request.url.encodedQuery == "page=$page"
                respond(
                    content = if (last) second else first,
                    status = HttpStatusCode.OK,
                    headers = headers {
                        append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
                        if (!last) append(HttpHeaders.Link, "<${request.url.encodedPath}?page=$page>; rel=\"next\"")
                    },
                )
            }
        }

    @Test
    fun byProjectListsFollowTheCursorAndKeepAProjectThatRepeats() = runTest {
        for (path in listOf("/12345/my/assignments/buckets.json", "/12345/my/assignings/buckets.json")) {
            val sent = mutableListOf<String>()
            val client = twoPages(cursor, "[${project(1, 10, 100)},${project(2, 20, 200)}]", "[${project(2, 20, 201)}]", sent)
            val service = client.forAccount("12345").myAssignments

            val projects =
                if ("assignings" in path) service.listMyAssigningsByProject() else service.listMyAssignmentsByProject()

            assertEquals(listOf(path, "$path?page=$cursor"), sent)
            assertEquals(listOf(1L, 2L, 2L), projects.map { it.id })
            assertTrue(projects[0].starred)
            assertEquals(RecordingType.KANBAN_ON_HOLD, projects[0].lists[0].type)
            assertEquals("List: Group", projects[0].lists[0].title)
            assertEquals(201L, projects[2].lists[0].assignments[0].id)
            client.close()
        }
    }

    @Test
    fun byProjectPageReadsOnePageAndFollowsItsContinuation() = runTest {
        val sent = mutableListOf<String>()
        val client = twoPages(cursor, "[${project(1, 10, 100)}]", "[${project(1, 10, 101)}]", sent)
        val service = client.forAccount("12345").myAssignments

        val first = service.listMyAssignmentsByProjectPage()
        assertEquals(1, sent.size)
        assertNull(first.totalCount)
        val last = service.listMyAssignmentsByProjectPage(first.next)

        assertEquals("/12345/my/assignments/buckets.json?page=$cursor", sent[1])
        assertEquals(1L, last.items.single().id)
        assertFalse(last.hasNext)
        client.close()
    }

    @Test
    fun overdueAssigningsFollowTheCursor() = runTest {
        val sent = mutableListOf<String>()
        val client = twoPages(cursor, "[${assignment(1)}]", "[${assignment(2)}]", sent)

        val overdue = client.forAccount("12345").myAssignments.listMyOverdueAssignings()

        assertEquals(listOf(1L, 2L), overdue.map { it.id })
        assertEquals(
            listOf("/12345/my/assignings/overdue.json", "/12345/my/assignings/overdue.json?page=$cursor"), sent)
        client.close()
    }

    @Test
    fun completedAssigningsSendNoPageUnlessAsked() = runTest {
        val sent = mutableListOf<String>()
        val client = twoPages("2", "[${assignment(1)}]", "[${assignment(2)}]", sent)
        val service = client.forAccount("12345").myAssignments

        assertEquals(2, service.listMyCompletedAssignings().size)
        assertEquals(2L, service.listMyCompletedAssignings(ListMyCompletedAssigningsOptions(page = 2)).single().id)

        val path = "/12345/my/assignings/completed.json"
        assertEquals(listOf(path, "$path?page=2", "$path?page=2"), sent)
        client.close()
    }

    /** Without a page Basecamp answers the whole list; page=1 is what makes it page. */
    @Test
    fun completedAssignmentsAskForPageOne() = runTest {
        val sent = mutableListOf<String>()
        val client = twoPages("2", "[${assignment(1)}]", "[${assignment(2)}]", sent)
        val service = client.forAccount("12345").myAssignments

        service.myCompletedAssignments()
        assertEquals(2, service.listMyCompletedAssignments().size)
        val first = service.listMyCompletedAssignmentsPage()
        service.listMyCompletedAssignmentsPage(first.next)

        val path = "/12345/my/assignments/completed.json"
        assertEquals(listOf(path, "$path?page=1", "$path?page=2", "$path?page=1", "$path?page=2"), sent)
        client.close()
    }

    /** These operations send no page of the caller's, so a page can't pin one; maxItems still caps the walk. */
    @Test
    fun aPageOptionDoesNotStopAWalkWhoseOperationSendsNoPage() = runTest {
        val sent = mutableListOf<String>()
        val client = twoPages("2", "[${assignment(1)}]", "[${assignment(2)}]", sent)
        val service = client.forAccount("12345").myAssignments

        val all = service.listMyCompletedAssignments(PaginationOptions(page = 2))
        assertEquals(listOf(1L, 2L), all.map { it.id })
        assertFalse(all.meta.truncated)
        assertEquals(listOf(1L), service.listMyCompletedAssignments(PaginationOptions(maxItems = 1)).map { it.id })

        val path = "/12345/my/assignments/completed.json"
        assertEquals(listOf("$path?page=1", "$path?page=2", "$path?page=1"), sent)
        client.close()
    }

    @Test
    fun byProjectMapsForbidden() = runTest {
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { respondError(HttpStatusCode.Forbidden) }
        }
        assertFailsWith<BasecampException.Forbidden> {
            client.forAccount("12345").myAssignments.listMyAssignmentsByProject()
        }
        client.close()
    }
}
