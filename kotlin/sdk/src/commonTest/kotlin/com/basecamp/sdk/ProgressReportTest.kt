package com.basecamp.sdk

import com.basecamp.sdk.generated.reports
import com.basecamp.sdk.generated.services.GetProgressReportOptions
import com.basecamp.sdk.generated.services.GetProgressReportPageOptions
import com.basecamp.sdk.services.ReportsService
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ProgressReportTest {

    private suspend fun capture(options: GetProgressReportOptions): HttpRequestData = capture { it.progress(options) }

    private suspend fun capture(read: suspend (ReportsService) -> Unit): HttpRequestData {
        var captured: HttpRequestData? = null
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                captured = request
                respond(
                    content = "[]",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        read(client.forAccount("12345").reports)
        client.close()
        return captured!!
    }

    @Test
    fun progressSendsDateAndFiltersAsBc3ReadsThem() = runTest {
        val params = capture(
            GetProgressReportOptions(
                date = "2026-08-30",
                projectIds = listOf(27L, 45144734L),
                peopleIds = listOf(49285301L),
                filter = "everything",
                page = 2L,
            ),
        ).url.parameters

        assertEquals("2026-08-30", params["date"])
        assertEquals(listOf("27", "45144734"), params.getAll("project_ids[]"))
        assertEquals(listOf("49285301"), params.getAll("people_ids[]"))
        assertEquals("everything", params["filter"])
        assertEquals("2", params["page"])
        assertNull(params.getAll("project_ids"))
        assertNull(params.getAll("people_ids"))
    }

    @Test
    fun progressSendsARangeOfDays() = runTest {
        assertEquals(
            "since=2026-08-01&until=2026-08-30",
            capture(GetProgressReportOptions(since = "2026-08-01", until = "2026-08-30")).url.encodedQuery,
        )
        assertEquals(
            "since=2026-08-01&until=2026-08-30",
            capture { it.progressPage(GetProgressReportPageOptions(since = "2026-08-01", until = "2026-08-30")) }.url.encodedQuery,
        )
        assertEquals("since=2026-08-01", capture(GetProgressReportOptions(since = "2026-08-01")).url.encodedQuery)
    }

    @Test
    fun progressSendsNoQueryWhenUnfiltered() = runTest {
        assertEquals("", capture(GetProgressReportOptions()).url.encodedQuery)
    }
}
