package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.recordings
import com.basecamp.sdk.generated.reports
import com.basecamp.sdk.generated.search
import com.basecamp.sdk.generated.services.ListProjectsOptions
import com.basecamp.sdk.generated.services.ListProjectsPageOptions
import com.basecamp.sdk.generated.services.GetPersonProgressOptions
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

    private class Recorded(
        val urls: MutableList<String> = mutableListOf(),
        val operations: MutableList<String> = mutableListOf(),
        val requestHooks: MutableList<String> = mutableListOf(),
    )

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

                override fun onRequestStart(info: RequestInfo) {
                    recorded.requestHooks += info.url
                }
            }
        }
    }

    private fun projectJson(id: Long) = """{
        "id": $id, "status": "active", "name": "Project $id",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/12345/projects/$id.json",
        "app_url": "https://3.basecamp.com/12345/projects/$id", "people": {"team": {"count": 0, "sample": []}}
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
        assertEquals(75L, page.totalCount)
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
    fun aZeroOrNegativePageIsNotSent() = runTest {
        // The walk reads page <= 0 as no pin; the sibling does not send it.
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            if (request.url.encodedPath.contains("/progress/")) json(progressJson()) else json("[]")
        }
        val projects = client.forAccount("12345").projects

        projects.listPage(ListProjectsPageOptions(page = 0))
        projects.listPage(ListProjectsPageOptions(status = "archived", page = -2))
        client.forAccount("12345").reports.personProgressPage(456, GetPersonProgressPageOptions(page = 0))

        assertEquals(
            listOf(
                "$origin/12345/projects.json",
                "$origin/12345/projects.json?status=archived",
                "$origin/12345/reports/users/progress/456.json",
            ),
            recorded.urls,
        )
        client.close()
    }

    @Test
    fun theWalksSendNoPageForAZeroOrNegativePage() = runTest {
        // A walk reads page <= 0 as no pin, so its first request carries no
        // page param at all (SPEC section 8) — through the operation's own
        // options class and through the PaginationOptions compat overload.
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            if (request.url.encodedPath.contains("/progress/")) json(progressJson()) else json("[]")
        }
        val account = client.forAccount("12345")

        account.projects.list(ListProjectsOptions(page = 0))
        account.projects.list(ListProjectsOptions(status = "archived", page = -1))
        account.reports.personProgress(456, GetPersonProgressOptions(page = 0))
        account.reports.personProgress(456, GetPersonProgressOptions(page = -1))
        account.reports.personProgress(456, PaginationOptions(page = 0))
        account.reports.personProgress(456, GetPersonProgressOptions(page = 2))

        assertEquals(
            listOf(
                "$origin/12345/projects.json",
                "$origin/12345/projects.json?status=archived",
                "$origin/12345/reports/users/progress/456.json",
                "$origin/12345/reports/users/progress/456.json",
                "$origin/12345/reports/users/progress/456.json",
                "$origin/12345/reports/users/progress/456.json?page=2",
            ),
            recorded.urls,
        )
        client.close()
    }

    @Test
    fun aPositivePageIsSentOnTheWrappedSibling() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json(progressJson(1)) }

        client.forAccount("12345").reports.personProgressPage(456, GetPersonProgressPageOptions(page = 2))

        assertEquals(listOf("$origin/12345/reports/users/progress/456.json?page=2"), recorded.urls)
        client.close()
    }

    @Test
    fun aPageReadFiresOperationAndRequestHooksForTheFirstPageAndAContinuation() = runTest {
        // SPEC section 8: operation and request hooks fire, named as the walking
        // operation. BasecampHooks has no per-page pagination hook to fire.
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }
        val projects = client.forAccount("12345").projects

        projects.listPage()
        projects.listPage(continuation = "$origin/12345/projects.json?page=2")

        assertEquals(listOf("ListProjects", "ListProjects"), recorded.operations)
        assertEquals(recorded.urls, recorded.requestHooks)
        client.close()
    }

    @Test
    fun followingAContinuationSendsExactlyOneRequestToThatUrl() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[${projectJson(3)}]") }
        val continuation = "$origin/12345/projects.json?page=2&status=trashed"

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
    fun aContinuationNeedsNoWalkRequiredQueryArgument() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }
        val account = client.forAccount("12345")

        account.search.searchPage(continuation = "$origin/12345/search.json?q=hello&page=2")
        assertEquals(listOf("$origin/12345/search.json?q=hello&page=2"), recorded.urls)

        val error = assertFailsWith<BasecampException.Usage> { account.search.searchPage() }
        assertTrue("q is required unless a continuation is given" in (error.message ?: ""), error.message)
        assertFailsWith<BasecampException.Usage> { account.recordings.listPage(continuation = "") }
        assertEquals(1, recorded.urls.size)
        client.close()
    }

    @Test
    fun aContinuationForAnotherPathIsRefusedBeforeAnyRequest() = runTest {
        // SPEC section 8, step 2c: same origin, but another operation, account or person.
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }
        val account = client.forAccount("12345")

        for (continuation in listOf("$origin/12345/people.json?page=2", "$origin/99999/projects.json?page=2")) {
            val error = assertFailsWith<BasecampException.Usage> { account.projects.listPage(continuation = continuation) }
            assertTrue("another list" in (error.message ?: ""), error.message)
        }
        assertFailsWith<BasecampException.Usage> {
            account.reports.personProgressPage(456, continuation = "$origin/12345/reports/users/progress/1.json?page=2")
        }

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
    fun aLocalhostContinuationOffTheBaseUrlsOriginIsRefusedBeforeAnyRequest() = runTest {
        // The transport lets any localhost origin through its HTTPS rule, so
        // only the continuation's own same-origin check refuses this one.
        val recorded = Recorded()
        val client = mockClient(recorded) { json("[]") }

        val error = assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").projects.listPage(continuation = "http://localhost/12345/projects.json?page=2")
        }

        assertEquals("usage", error.code)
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
    // Redirects: resolve against the URL that answered, check the origin of
    // the URL requested (SPEC section 8, step 5)
    // =========================================================================

    @Test
    fun aSameOriginRedirectResolvesNextAgainstTheUrlThatAnswered() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            if (request.url.encodedPath == "/12345/projects.json") {
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$origin/12345/moved/projects.json"))
            } else {
                json("[${projectJson(1)}]", "Link" to """<projects.json?page=2>; rel="next"""")
            }
        }

        val page = client.forAccount("12345").projects.listPage()

        assertEquals(listOf("$origin/12345/projects.json", "$origin/12345/moved/projects.json"), recorded.urls)
        assertEquals("$origin/12345/moved/projects.json?page=2", page.next)
        client.close()
    }

    /** First page redirected off the origin, answering with a relative Link that resolves there. */
    private fun crossOriginRedirectClient(recorded: Recorded) = mockClient(recorded) { request ->
        when (request.url.host) {
            "3.basecampapi.com" ->
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://other.example/12345/projects.json"))
            else -> when (request.url.parameters["page"]) {
                null -> json("[${projectJson(1)}]", "Link" to """</12345/projects.json?page=2>; rel="next"""")
                else -> json("[${projectJson(2)}]")
            }
        }
    }

    @Test
    fun aNextLinkIsCheckedAgainstTheRequestedOriginNotTheRedirectTarget() = runTest {
        val recorded = Recorded()
        val client = crossOriginRedirectClient(recorded)

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.listPage()
        }

        assertTrue(error.message!!.contains("different origin"), error.message)
        client.close()
    }

    @Test
    fun theWalkChecksTheSameOriginAfterARedirect() = runTest {
        val recorded = Recorded()
        val client = crossOriginRedirectClient(recorded)

        assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.list()
        }

        assertTrue(recorded.urls.none { it.contains("page=2") }, recorded.urls.toString())
        client.close()
    }

    @Test
    fun theWalkResolvesNextAgainstASameOriginRedirectTarget() = runTest {
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            when {
                request.url.encodedPath == "/12345/projects.json" ->
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$origin/12345/moved/projects.json"))
                request.url.parameters["page"] == null ->
                    json("[${projectJson(1)}]", "Link" to """<projects.json?page=2>; rel="next"""")
                else -> json("[${projectJson(2)}]")
            }
        }

        val all = client.forAccount("12345").projects.list()

        assertEquals(listOf(1L, 2L), all.map { it.id })
        assertEquals(
            listOf(
                "$origin/12345/projects.json",
                "$origin/12345/moved/projects.json",
                "$origin/12345/moved/projects.json?page=2",
            ),
            recorded.urls,
        )
        client.close()
    }

    @Test
    fun theWalkResolvesALaterPagesNextAgainstThatPagesRedirectTarget() = runTest {
        // Page 2 is redirected on the origin; its relative next resolves
        // against where page 2 answered, not against page 1 or the base.
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            val page = request.url.parameters["page"]
            when {
                page == null -> json("[${projectJson(1)}]", "Link" to """<projects.json?page=2>; rel="next"""")
                request.url.encodedPath == "/12345/projects.json" ->
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$origin/12345/moved/projects.json?page=$page"))
                page == "2" -> json("[${projectJson(2)}]", "Link" to """<projects.json?page=3>; rel="next"""")
                else -> json("[${projectJson(3)}]")
            }
        }

        val all = client.forAccount("12345").projects.list()

        assertEquals(listOf(1L, 2L, 3L), all.map { it.id })
        assertEquals("$origin/12345/moved/projects.json?page=3", recorded.urls.last())
        client.close()
    }

    @Test
    fun theWalkRefusesALaterPageRedirectedOffTheOriginWhoseLinkPointsThere() = runTest {
        // Page 2 is requested on the origin and redirected to another one, whose
        // relative Link resolves on that other origin: the check is against the
        // URL requested for page 2, so the walk stops before page 3.
        val recorded = Recorded()
        val client = mockClient(recorded) { request ->
            when {
                request.url.host != "3.basecampapi.com" ->
                    json("[${projectJson(2)}]", "Link" to """</12345/projects.json?page=3>; rel="next"""")
                request.url.parameters["page"] == null ->
                    json("[${projectJson(1)}]", "Link" to """</12345/projects.json?page=2>; rel="next"""")
                else ->
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://other.example/12345/projects.json?page=2"))
            }
        }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.list()
        }

        assertTrue(error.message!!.contains("different origin"), error.message)
        assertTrue(recorded.urls.none { it.contains("page=3") }, recorded.urls.toString())
        client.close()
    }

    @Test
    fun theWrappedWalkResolvesAgainstASameOriginRedirectAndRefusesOneOffTheOrigin() = runTest {
        val path = "/12345/reports/users/progress/456.json"
        val sameOrigin = Recorded()
        val sameClient = mockClient(sameOrigin) { request ->
            when {
                request.url.encodedPath == path ->
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "$origin/12345/moved/456.json"))
                request.url.parameters["page"] == null ->
                    json(progressJson(1), "Link" to """<456.json?page=2>; rel="next"""")
                else -> json(progressJson(2))
            }
        }

        val result = sameClient.forAccount("12345").reports.personProgress(456)

        assertEquals(listOf(1L, 2L), result.events.map { it.id })
        assertEquals("$origin/12345/moved/456.json?page=2", sameOrigin.urls.last())
        sameClient.close()

        val crossOrigin = Recorded()
        val crossClient = mockClient(crossOrigin) { request ->
            when (request.url.host) {
                "3.basecampapi.com" ->
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://other.example$path"))
                else -> when (request.url.parameters["page"]) {
                    null -> json(progressJson(1), "Link" to """<$path?page=2>; rel="next"""")
                    else -> json(progressJson(2))
                }
            }
        }

        assertFailsWith<BasecampException.Api> {
            crossClient.forAccount("12345").reports.personProgress(456)
        }

        assertTrue(crossOrigin.urls.none { it.contains("page=2") }, crossOrigin.urls.toString())
        crossClient.close()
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
        assertEquals(3L, result.events.totalCount)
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
        assertTrue(Page(emptyList<Int>(), "https://x.example/p?page=2", null).hasNext, "an empty page with a next is still a page")
    }

    @Test
    fun pageTotalCountIsANonNegativeDecimalIntegerOrNull() {
        assertEquals(75L, parsePageTotalCount("75"))
        assertEquals(0L, parsePageTotalCount("0"))
        assertEquals(12L, parsePageTotalCount(" 12\t"))
        // Past Int.MAX_VALUE, as ListMeta.totalCount reads it.
        assertEquals(99999999999L, parsePageTotalCount("99999999999"))
        assertEquals(Long.MAX_VALUE, parsePageTotalCount(Long.MAX_VALUE.toString()))
        assertNull(parsePageTotalCount(null), "absent")
        for (bad in listOf("-1", "+3", "1_000", "1,000", "abc", "1.5", "", "  ", "9223372036854775808")) {
            assertNull(parsePageTotalCount(bad), "'$bad'")
        }
    }

    @Test
    fun aNegativeOrNonNumericTotalCountReadsAsNull() = runTest {
        for (header in listOf("-5", "abc")) {
            val client = mockClient(Recorded()) { json("[]", "X-Total-Count" to header) }
            assertNull(client.forAccount("12345").projects.listPage().totalCount, header)
            client.close()
        }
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
