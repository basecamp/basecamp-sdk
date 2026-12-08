package com.basecamp.sdk

import com.basecamp.sdk.generated.services.GetTimesheetReportOptions
import com.basecamp.sdk.generated.timesheets
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class TimesheetsServiceTest {

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    // bc3's Reports::TimesheetsController reads start_date/end_date and
    // permit(bucket_ids: [], people_ids: []); it never read from, to or person_id.
    @Test
    fun reportSendsTheNamesBc3Reads() = runTest {
        var capturedRequest: HttpRequestData? = null
        val client = mockClient { request ->
            capturedRequest = request
            respond(
                content = "[]",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        client.forAccount("12345").timesheets.report(
            GetTimesheetReportOptions(
                startDate = "2024-01-01",
                endDate = "2024-01-31",
                peopleIds = listOf(7L, 8L),
                bucketIds = listOf(100L, 101L),
            ),
        )

        val url = capturedRequest!!.url
        assertEquals("/12345/reports/timesheet.json", url.encodedPath)
        val params = url.parameters
        assertEquals(listOf("2024-01-01"), params.getAll("start_date"))
        assertEquals(listOf("2024-01-31"), params.getAll("end_date"))
        assertEquals(listOf("7", "8"), params.getAll("people_ids[]"))
        assertEquals(listOf("100", "101"), params.getAll("bucket_ids[]"))
        for (phantom in listOf("from", "to", "person_id", "people_ids", "bucket_ids")) {
            assertNull(params.getAll(phantom), "query carries $phantom, which bc3 does not read")
        }

        client.close()
    }

    @Test
    fun reportStartDateWithoutEndDateIsABadRequest() = runTest {
        var capturedRequest: HttpRequestData? = null
        val client = mockClient { request ->
            capturedRequest = request
            respond(content = "", status = HttpStatusCode.BadRequest)
        }

        val e = assertFailsWith<BasecampException> {
            client.forAccount("12345").timesheets.report(GetTimesheetReportOptions(startDate = "2024-01-01"))
        }
        assertEquals(400, e.httpStatus)
        val params = capturedRequest!!.url.parameters
        assertEquals(mapOf("start_date" to listOf("2024-01-01")), params.entries().associate { it.key to it.value })

        client.close()
    }
}
