package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.reports
import com.basecamp.sdk.generated.services.ListProjectsPageOptions
import com.basecamp.sdk.generated.services.GetPersonProgressPageOptions
import com.basecamp.sdk.generated.services.PersonProgressPageResult
import com.basecamp.sdk.services.BaseService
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
 * Page siblings of link-paginated operations (SPEC section 8, "Single-Page
 * Reads"): one request per call, that page's items, and a continuation that
 * round-trips as a plain string.
 */
class PageReadTest {

    private val origin = "https://3.basecampapi.com"

    private class Recorded(val urls: MutableList<String> = mutableListOf(), val operations: MutableList<String> = mutableListOf())

    private fun mockClient(recorded: Recorded, handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine { request ->
            recorded.urls += request.url.toString()
            handler(request)
        }
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            hooks = object : BasecampHooks {
                override fun onOperationStart(info: OperationInfo) {
                    recorded.operations += info.operation
                }
            }
        }
    }

    private fun projectJson(id: Long) = """{
        "id": $id, "status": "active", "name": "Project $id",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/12345/projects/$id.json",
        "app_url": "https://3.basecamp.com/12345/projects/$id"
    }"""

    private fun progressJson(vararg ids: Long) =
        """{"person":{"id":456,"name":"Jane Doe"},"events":[""" +
            ids.joinToString(",") { """{"id":$it,"action":"created","target":"todo","title":"Event $it"}""" } +
            "]}"

    private fun MockRequestHandleScope.json(body: String, vararg headers: Pair<String, String>) = respond(
        content = body,
        status = HttpStatusCode.OK,
        headers = headersOf(
            *(listOf(HttpHeaders.ContentType to ContentType.Application.Json.toString()) + headers)
                .map { it.first to listOf(it.second) }.toTypedArray()
        ),
    )

    // =========================================================================
    // Bare array: ProjectsService.listPage
    // =========================================================================

    @Test
    fun firstPageSendsOneRequestAndReturnsTheContinuation() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) {
            json(
                "[${projectJson(1)},${projectJson(2)}]",
                "Link" to """</12345/projects.json?page=2>; rel="next"""",
                "X-Total-Count" to "75",
            )
        }

        val page: Page<com.basecamp.sdk.generated.models.Project> = client.forAccount("12345").projects.listPage()

        assertEquals(listOf("$origin/12345/projects.json"), recorded.urls)
        assertEquals(listOf("ListProjects"), recorded.operations, "hooks name the walking operation")
        assertEquals(listOf(1L, 2L), page.items.map { it.id })
        assertEquals(listOf(1L, 2L), page.map { it.id }, "a page iterates its items")
        assertEquals("$origin/12345/projects.json?page=2", page.next)
        assertTrue(page.hasNext)
        assertEquals(75, page.totalCount)
        client.close()
    }

    @Test
    fun lastPageHasNoContinuationAndANullTotalCount() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[${projectJson(1)}]") }

        val page = client.forAccount("12345").projects.listPage()

        assertEquals(1, recorded.urls.size)
        assertEquals(1, page.items.size)
        assertNull(page.next)
        assertFalse(page.hasNext)
        assertNull(page.totalCount, "an absent X-Total-Count is null, not ListMeta's 0")
        client.close()
    }

    @Test
    fun firstPageSendsTheWalksQueryIncludingAPinnedPage() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        client.forAccount("12345").projects.listPage(ListProjectsPageOptions(status = "archived", page = 3))

        assertEquals(listOf("$origin/12345/projects.json?status=archived&page=3"), recorded.urls)
        client.close()
    }

    @Test
    fun followingAContinuationSendsExactlyOneRequestToThatUrl() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[${projectJson(3)}]") }
        val continuation = "$origin/12345/projects/archive.json?page=2&status=trashed"

        // Options are ignored once a continuation is given: it already carries
        // the query of the walk it continues.
        val page = client.forAccount("12345").projects
            .listPage(ListProjectsPageOptions(status = "archived"), continuation = continuation)

        assertEquals(listOf(continuation), recorded.urls)
        assertEquals(listOf(3L), page.items.map { it.id })
        assertNull(page.next)
        client.close()
    }

    @Test
    fun anEmptyContinuationReadsTheFirstPage() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        client.forAccount("12345").projects.listPage(continuation = "")

        assertEquals(listOf("$origin/12345/projects.json"), recorded.urls)
        client.close()
    }

    @Test
    fun aRelativeNextLinkResolvesAgainstTheResponseUrl() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) {
            json("[${projectJson(1)}]", "Link" to """<projects.json?page=2>; rel="next"""")
        }

        val page = client.forAccount("12345").projects.listPage()

        assertEquals("$origin/12345/projects.json?page=2", page.next)
        client.close()
    }

    @Test
    fun aCrossOriginNextLinkIsRefused() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) {
            json("[${projectJson(1)}]", "Link" to """<https://evil.example.com/12345/projects.json?page=2>; rel="next"""")
        }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.listPage()
        }

        assertTrue(error.message!!.contains("different origin"), error.message)
        assertEquals(1, recorded.urls.size)
        client.close()
    }

    @Test
    fun aCrossOriginContinuationIsRefusedBeforeAnyRequest() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        val error = assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects
                .listPage(continuation = "https://evil.example.com/12345/projects.json?page=2")
        }

        assertEquals("usage", error.code)
        assertEquals(emptyList(), recorded.urls)
        client.close()
    }

    @Test
    fun aDowngradedContinuationIsRefusedBeforeAnyRequest() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects
                .listPage(continuation = "http://3.basecampapi.com/12345/projects.json?page=2")
        }

        assertEquals(emptyList(), recorded.urls)
        client.close()
    }

    @Test
    fun aRelativeContinuationIsRefusedBeforeAnyRequest() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        val error = assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects.listPage(continuation = "/12345/projects.json?page=2")
        }

        assertEquals("usage", error.code)
        assertEquals(emptyList(), recorded.urls)
        client.close()
    }

    @Test
    fun aContinuationRoundTripsAsAPlainString() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            when (request.url.parameters["page"]) {
                null -> json("[${projectJson(1)}]", "Link" to """</12345/projects.json?page=2>; rel="next"""")
                else -> json("[${projectJson(2)}]")
            }
        }
        val projects = client.forAccount("12345").projects

        val saved: String = projects.listPage().next!!
        val second = projects.listPage(continuation = String(saved.toCharArray()))

        assertEquals(listOf(2L), second.items.map { it.id })
        assertEquals(listOf("$origin/12345/projects.json", "$origin/12345/projects.json?page=2"), recorded.urls)
        client.close()
    }

    @Test
    fun theWalkFollowsTheSameResolvedNextLink() = runTest {
        // One code path: a relative Link the page read resolves under the
        // response's directory is the page the walk fetches next.
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            when (request.url.parameters["page"]) {
                null -> json("[${projectJson(1)}]", "Link" to """<projects.json?page=2>; rel="next"""")
                else -> json("[${projectJson(2)}]")
            }
        }

        val all = client.forAccount("12345").projects.list()

        assertEquals(listOf(1L, 2L), all.map { it.id })
        assertEquals("$origin/12345/projects.json?page=2", recorded.urls[1])
        client.close()
    }

    // =========================================================================
    // Wrapped: ReportsService.personProgressPage
    // =========================================================================

    @Test
    fun wrappedPageReturnsTheWrapperWithOnePageOfEvents() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) {
            json(
                progressJson(1, 2),
                "Link" to """</12345/reports/users/progress/456.json?page=2>; rel="next"""",
                "X-Total-Count" to "3",
            )
        }

        val result: PersonProgressPageResult = client.forAccount("12345").reports.personProgressPage(456)

        assertEquals(listOf("$origin/12345/reports/users/progress/456.json"), recorded.urls)
        assertEquals(listOf("GetPersonProgress"), recorded.operations)
        assertEquals(456L, result.person.id)
        assertEquals("Jane Doe", result.person.name)
        assertEquals(listOf(1L, 2L), result.events.items.map { it.id })
        assertEquals("$origin/12345/reports/users/progress/456.json?page=2", result.events.next)
        assertTrue(result.events.hasNext)
        assertEquals(3, result.events.totalCount)
        client.close()
    }

    @Test
    fun wrappedLastPageHasNoContinuation() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json(progressJson(3)) }

        val result = client.forAccount("12345").reports.personProgressPage(456)

        assertEquals(1, recorded.urls.size)
        assertEquals(listOf(3L), result.events.items.map { it.id })
        assertNull(result.events.next)
        assertFalse(result.events.hasNext)
        assertNull(result.events.totalCount)
        client.close()
    }

    @Test
    fun wrappedFollowingAContinuationSendsOneRequestToThatUrl() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json(progressJson(3)) }
        val continuation = "$origin/12345/reports/users/progress/456.json?page=2"

        val result = client.forAccount("12345").reports
            .personProgressPage(456, GetPersonProgressPageOptions(page = 9), continuation)

        assertEquals(listOf(continuation), recorded.urls)
        assertEquals(listOf(3L), result.events.items.map { it.id })
        client.close()
    }

    @Test
    fun wrappedCrossOriginNextLinkIsRefused() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) {
            json(progressJson(1), "Link" to """<https://evil.example.com/12345/reports/users/progress/456.json?page=2>; rel="next"""")
        }

        assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").reports.personProgressPage(456)
        }
        assertEquals(1, recorded.urls.size)
        client.close()
    }

    @Test
    fun wrappedCrossOriginAndRelativeContinuationsAreRefusedBeforeAnyRequest() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json(progressJson(1)) }
        val reports = client.forAccount("12345").reports

        assertFailsWith<BasecampException.Usage> {
            reports.personProgressPage(456, continuation = "https://evil.example.com/12345/reports/users/progress/456.json?page=2")
        }
        assertFailsWith<BasecampException.Usage> {
            reports.personProgressPage(456, continuation = "reports/users/progress/456.json?page=2")
        }
        assertEquals(emptyList(), recorded.urls)
        client.close()
    }

    // =========================================================================
    // Page and resolveUrl
    // =========================================================================

    @Test
    fun pageHasNextFollowsNext() {
        assertTrue(Page(listOf(1), "https://x.example/p?page=2", 3).hasNext)
        assertFalse(Page(listOf(1), null, null).hasNext)
    }

    @Test
    fun resolveUrlFollowsRfc3986() {
        val base = "https://h.example/999/projects.json?page=1#frag"
        fun r(ref: String) = BaseService.resolveUrl(base, ref)
        assertEquals("https://other.example/x", r("https://other.example/x"))
        assertEquals("HTTPS://other.example/x", r("HTTPS://other.example/x"))
        assertEquals("https://other.example/x", r("//other.example/x"))
        assertEquals("https://h.example/999/projects.json?page=2", r("/999/projects.json?page=2"))
        assertEquals("https://h.example/999/projects.json?page=2", r("projects.json?page=2"))
        assertEquals("https://h.example/999/projects.json?page=2", r("?page=2"))
        assertEquals("https://h.example/other.json", r("../other.json"))
        assertEquals("https://h.example/999/a/c", r("./a/b/../c"))
        assertEquals("https://h.example/x", r("/../x"))
        assertEquals("https://h.example/x", BaseService.resolveUrl("https://h.example", "x"))
        assertEquals("https://h.example/x?q", BaseService.resolveUrl("https://h.example?a", "x?q"))
    }
}
