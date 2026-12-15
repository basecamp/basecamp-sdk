package com.basecamp.sdk

import com.basecamp.sdk.generated.reports
import io.ktor.client.engine.mock.*
import io.ktor.client.request.HttpRequestData
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

/**
 * The read-only `upcomingMerged` / `myUpcomingScheduleMerged` composites
 * (SPEC.md §18, "Merged Upcoming Schedule"): one generated read, its two entry
 * arrays merged in bc3's `Recording::Scheduled#upcoming_first_key` order.
 *
 * The bodies are inline because KMP `commonTest` has no filesystem; the data
 * is `conformance/tests/upcoming_schedule_merged.json`'s, which every SDK runs.
 */
class ReportsMergedUpcomingTest {

    private class Capture {
        val requests = mutableListOf<HttpRequestData>()
    }

    private fun mockClient(
        capture: Capture,
        body: String,
        status: HttpStatusCode = HttpStatusCode.OK,
    ): BasecampClient = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine { request ->
            capture.requests.add(request)
            respond(
                content = body,
                status = status,
                headers = headersOf(HttpHeaders.ContentType, "application/json"),
            )
        }
    }

    private fun entry(id: Long, startsAt: String, commentsCount: Int, recurring: Boolean = false) = """{
        "id": $id, "status": "active", "visible_to_clients": false,
        "url": "https://3.basecampapi.com/999/buckets/2085958499/schedule_entries/$id.json",
        "app_url": "https://3.basecamp.com/999/buckets/2085958499/schedule_entries/$id",
        "type": "ScheduleEntry", "summary": "Entry $id",
        "all_day": ${startsAt.length == 10}, "recurring": $recurring,
        "starts_at": "$startsAt", "ends_at": "$startsAt",
        "creator": {"id": 1049715914, "name": "Victor Cooper", "avatar_url": "https://3.basecampapi.com/999/people/1049715914/avatar"},
        "participants": [],
        "bucket": {"id": 2085958499, "name": "The Leto Laptop"},
        "parent": {"id": 1069479338, "title": "Schedule"},
        "comments_count": $commentsCount
    }"""

    private fun assignable(id: Long) = """{
        "id": $id, "status": "active", "visible_to_clients": false,
        "url": "https://3.basecampapi.com/999/buckets/2085958499/todos/$id.json",
        "app_url": "https://3.basecamp.com/999/buckets/2085958499/todos/$id",
        "starts_on": "2026-06-02", "due_on": "2026-06-05", "type": "todo",
        "content": "Ship the hardware",
        "assignees": [{"id": 1049715915, "name": "Steve Marsh", "avatar_url": "https://3.basecampapi.com/999/people/1049715915/avatar"}],
        "bucket": {"id": 2085958499, "name": "The Leto Laptop"},
        "parent": {"id": 1069479520, "title": "Launch: Hardware"},
        "completion_url": "https://3.basecampapi.com/999/buckets/2085958499/todos/1069479525/completion.json",
        "completed": false, "repeating": false,
        "comments_count": 1
    }"""

    private fun envelope(entries: List<String>, occurrences: List<String>, assignables: List<String>) = """{
        "schedule_entries": [${entries.joinToString(",")}],
        "recurring_schedule_entry_occurrences": [${occurrences.joinToString(",")}],
        "assignables": [${assignables.joinToString(",")}]
    }"""

    /**
     * 60 is all-day on the window's first day; 700's -02:00 start is 01:00Z on
     * the first day; 250's +02:00 start is 09:00Z, before 300's 10:00Z though its
     * text sorts after; occurrence 150 at 00:00Z ties all-day 200's midnight and
     * wins on id; the two occurrences of 500 share an id; 100 and 50 started
     * before the window and go last, in start order.
     */
    private val mixedWindow = envelope(
        entries = listOf(
            entry(100, "2026-05-30T09:00:00.000Z", 1),
            entry(50, "2026-05-31", 2),
            entry(60, "2026-06-01", 3),
            entry(300, "2026-06-03T10:00:00.000Z", 4),
            entry(200, "2026-06-10", 5),
        ),
        occurrences = listOf(
            entry(700, "2026-05-31T23:00:00.000-02:00", 10, recurring = true),
            entry(500, "2026-06-02T15:00:00.000Z", 6, recurring = true),
            entry(250, "2026-06-03T11:00:00.000+02:00", 7, recurring = true),
            entry(500, "2026-06-09T15:00:00.000Z", 8, recurring = true),
            entry(150, "2026-06-10T00:00:00.000Z", 9, recurring = true),
        ),
        assignables = listOf(assignable(9002), assignable(9001)),
    )

    private fun assertOneWindowRead(capture: Capture, path: String) {
        assertEquals(1, capture.requests.size)
        val request = capture.requests.single()
        assertEquals(HttpMethod.Get, request.method)
        assertEquals(path, request.url.encodedPath)
        assertEquals("2026-06-01", request.url.parameters["window_starts_on"])
        assertEquals("2026-06-30", request.url.parameters["window_ends_on"])
    }

    @Test
    fun upcomingMergedOrdersUpcomingFirstThenByInstantIdAndPosition() = runTest {
        val capture = Capture()
        val client = mockClient(capture, mixedWindow)

        val merged = client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30")

        assertEquals(
            "60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2",
            merged.scheduleEntries.joinToString(",") { "${it.id}/${it.commentsCount}" },
        )
        // Elements as decoded: the starts_at spelling is the wire's, not a re-rendering.
        assertEquals("2026-05-31T23:00:00.000-02:00", merged.scheduleEntries[1].startsAt.wireValue)
        assertEquals(listOf(9002L, 9001L), merged.assignables.map { it.id })
        assertOneWindowRead(capture, "/999/reports/schedules/upcoming.json")
        client.close()
    }

    @Test
    fun myUpcomingScheduleMergedKeepsOccurrencesThatShareAnId() = runTest {
        val capture = Capture()
        val body = envelope(
            entries = emptyList(),
            occurrences = listOf(
                entry(800, "2026-06-04T08:00:00.000Z", 1, recurring = true),
                entry(800, "2026-06-11T08:00:00.000Z", 2, recurring = true),
            ),
            assignables = emptyList(),
        )
        val client = mockClient(capture, body)

        val merged = client.forAccount("999").reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30")

        assertEquals("800/1,800/2", merged.scheduleEntries.joinToString(",") { "${it.id}/${it.commentsCount}" })
        assertTrue(merged.assignables.isEmpty())
        assertOneWindowRead(capture, "/999/my/schedules/upcoming.json")
        client.close()
    }

    @Test
    fun positionBreaksATieOnStartAndIdInWireOrder() = runTest {
        // Same id, same instant spelled two ways: only the fourth key orders them,
        // entries before occurrences, each in wire order.
        val capture = Capture()
        val body = envelope(
            entries = listOf(entry(7, "2026-06-05T12:00:00.000+02:00", 1)),
            occurrences = listOf(
                entry(7, "2026-06-05T10:00:00.000Z", 2, recurring = true),
                entry(7, "2026-06-05T10:00:00Z", 3, recurring = true),
            ),
            assignables = emptyList(),
        )
        val client = mockClient(capture, body)

        val merged = client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30")

        assertEquals(listOf(1, 2, 3), merged.scheduleEntries.map { it.commentsCount })
        client.close()
    }

    @Test
    fun aLeapDayAllDayStartSitsAtItsMidnightUtcAcrossAYearBoundaryWindow() = runTest {
        // Window opens 2024-01-01: 31 Dec started before it (UTC date), 1 Jan did
        // not, even when its local spelling reads 31 Dec. The all-day leap day is
        // its midnight UTC, between the last second of 28 Feb and 00:00:01 on 29 Feb.
        val capture = Capture()
        val body = envelope(
            entries = listOf(
                entry(1, "2024-02-29", 1),
                entry(2, "2023-12-31T23:59:59Z", 2),
                entry(3, "2024-02-29T00:00:01Z", 3),
            ),
            occurrences = listOf(
                entry(4, "2024-02-28T23:59:59Z", 4, recurring = true),
                entry(5, "2023-12-31T23:30:00.000-01:00", 5, recurring = true),
                entry(6, "2023-12-31", 6, recurring = true),
            ),
            assignables = emptyList(),
        )
        val client = mockClient(capture, body)

        val merged = client.forAccount("999").reports.upcomingMerged("2024-01-01", "2024-03-31")

        assertEquals(listOf(5L, 4L, 1L, 3L, 6L, 2L), merged.scheduleEntries.map { it.id })
        client.close()
    }

    @Test
    fun aWindowStartThatIsNotACalendarDateIsRefusedBeforeAnyRequest() = runTest {
        for (bad in listOf("June 1, 2026", "2026-6-1", "2026-02-30", "2026-06-01T00:00:00Z", "")) {
            val capture = Capture()
            val client = mockClient(capture, envelope(emptyList(), emptyList(), emptyList()))
            val account = client.forAccount("999")

            val upcoming = assertFailsWith<BasecampException.Usage>(bad) {
                account.reports.upcomingMerged(bad, "2026-06-30")
            }
            assertEquals(BasecampException.CODE_USAGE, upcoming.code)
            assertFailsWith<BasecampException.Usage>(bad) {
                account.reports.myUpcomingScheduleMerged(bad, "2026-06-30")
            }
            assertEquals(0, capture.requests.size, "no request for \"$bad\"")
            client.close()
        }
    }

    /** 9999-12-31T23:30Z is 1 January 10000 in Tokyo: past CalendarDate's years, never before the window. */
    @Test
    fun aZonedDatePastYear9999StillSorts() = runTest {
        val capture = Capture()
        val body = envelope(
            entries = listOf(entry(1, "9999-12-31T23:30:00.000Z", 1), entry(2, "9999-12-31", 2)),
            occurrences = emptyList(),
            assignables = emptyList(),
        )
        val client = mockClient(capture, body)

        val merged = client.forAccount("999").reports.upcomingMerged("9999-12-01", "9999-12-31", timeZone = "Asia/Tokyo")

        assertEquals(listOf(2L, 1L), merged.scheduleEntries.map { it.id })
        client.close()
    }

    /**
     * conformance case upcoming-merged-time-zone: under America/Los_Angeles
     * (UTC-7 in June) 12 at 03:00Z and 13 at 06:59Z fall on May 31 local, so
     * they started before the window; all-day 10 starts at local midnight
     * (07:00Z), before 11 at 07:30Z; all-day 5 ties 4's 07:00Z on 2 June, and
     * id breaks the tie.
     */
    private val losAngelesWindow = envelope(
        entries = listOf(
            entry(10, "2026-06-01", 1),
            entry(11, "2026-06-01T07:30:00.000Z", 2),
            entry(12, "2026-06-01T03:00:00.000Z", 3),
            entry(4, "2026-06-02T07:00:00.000Z", 4),
            entry(5, "2026-06-02", 5),
        ),
        occurrences = listOf(entry(13, "2026-06-01T06:59:00.000Z", 6, recurring = true)),
        assignables = emptyList(),
    )

    @Test
    fun aTimeZoneKeysStartedBeforeAndAllDayMidnightInThatZone() = runTest {
        val capture = Capture()
        val client = mockClient(capture, losAngelesWindow)
        val reports = client.forAccount("999").reports
        val order = { merged: com.basecamp.sdk.services.MergedUpcomingSchedule ->
            merged.scheduleEntries.joinToString(",") { "${it.id}/${it.commentsCount}" }
        }

        assertEquals(
            "10/1,11/2,4/4,5/5,12/3,13/6",
            order(reports.upcomingMerged("2026-06-01", "2026-06-30", timeZone = "America/Los_Angeles")),
        )
        assertEquals(
            "10/1,11/2,4/4,5/5,12/3,13/6",
            order(reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", "America/Los_Angeles")),
        )
        // The same body with no zone, or UTC named, orders in UTC: every start is
        // in the window and 10, 12 and 13 come first by instant.
        val utc = "10/1,12/3,13/6,11/2,5/5,4/4"
        assertEquals(utc, order(reports.upcomingMerged("2026-06-01", "2026-06-30")))
        assertEquals(utc, order(reports.upcomingMerged("2026-06-01", "2026-06-30", timeZone = "UTC")))
        client.close()
    }

    @Test
    fun theTimeZoneIsSentOnTheRead() = runTest {
        val capture = Capture()
        val client = mockClient(capture, losAngelesWindow)

        client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30", timeZone = "America/Los_Angeles")
        client.forAccount("999").reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", timeZone = "America/Los_Angeles")
        client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30")

        // The zone goes on the read as time_zone, so bc3 bounds the window at
        // its midnights; with none the read carries the window alone.
        assertEquals(3, capture.requests.size)
        for (request in capture.requests) {
            assertEquals("2026-06-01", request.url.parameters["window_starts_on"])
            assertEquals("2026-06-30", request.url.parameters["window_ends_on"])
        }
        assertEquals(
            listOf("America/Los_Angeles", "America/Los_Angeles", null),
            capture.requests.map { it.url.parameters["time_zone"] },
        )
        assertEquals(setOf("window_starts_on", "window_ends_on"), capture.requests.last().url.parameters.names())
        client.close()
    }

    @Test
    fun aTimeZoneThatIsNotAnIanaNameIsRefusedBeforeAnyRequest() = runTest {
        for (bad in listOf("Mars/Olympus_Mons", "", "+02:00", "UTC+01:00", "america/los_angeles")) {
            val capture = Capture()
            val client = mockClient(capture, envelope(emptyList(), emptyList(), emptyList()))
            val account = client.forAccount("999")

            val upcoming = assertFailsWith<BasecampException.Usage>(bad) {
                account.reports.upcomingMerged("2026-06-01", "2026-06-30", timeZone = bad)
            }
            assertEquals(BasecampException.CODE_USAGE, upcoming.code)
            assertFailsWith<BasecampException.Usage>(bad) {
                account.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", timeZone = bad)
            }
            assertEquals(0, capture.requests.size, "no request for \"$bad\"")
            client.close()
        }
    }

    @Test
    fun anAllDayStartOnADayThatSkipsMidnightIsTheEndOfTheGap() = runTest {
        // America/Santiago skips 2026-09-06 00:00 local (UTC-4 to UTC-3 at
        // 04:00Z), so all-day 2026-09-06 starts at 01:00 local, 04:00Z. 1 at
        // 03:30Z is 23:30 on 5 Sep local, inside a window opening 5 Sep, and
        // sorts before it; 3 at 04:30Z after it.
        val capture = Capture()
        val body = envelope(
            entries = listOf(
                entry(3, "2026-09-06T04:30:00Z", 3),
                entry(2, "2026-09-06", 2),
                entry(1, "2026-09-06T03:30:00Z", 1),
            ),
            occurrences = emptyList(),
            assignables = emptyList(),
        )
        val client = mockClient(capture, body)

        val merged = client.forAccount("999").reports.upcomingMerged(
            "2026-09-05", "2026-09-30", timeZone = "America/Santiago")

        assertEquals(listOf(1L, 2L, 3L), merged.scheduleEntries.map { it.id })
        client.close()
    }

    @Test
    fun theReadsErrorIsTheCompositesError() = runTest {
        val capture = Capture()
        val client = mockClient(capture, """{"error": "Not found"}""", HttpStatusCode.NotFound)

        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30")
        }
        assertEquals(1, capture.requests.size)
        client.close()
    }

    @Test
    fun aStartThatIsNeitherDateNorTimestampFailsTheDecode() = runTest {
        val capture = Capture()
        val client = mockClient(capture, envelope(listOf(entry(1, "soon", 1)), emptyList(), emptyList()))

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30")
        }
        assertTrue(error.decodeFailure != null, "expected a decode failure, got ${error.message}")
        assertEquals(1, capture.requests.size)
        client.close()
    }

    @Test
    fun requestOptionsReachTheGeneratedRead() = runTest {
        val capture = Capture()
        val client = mockClient(capture, envelope(emptyList(), emptyList(), emptyList()))
        val options = RequestOptions(headers = mapOf("X-Trace" to "merged"))

        client.forAccount("999").reports.upcomingMerged("2026-06-01", "2026-06-30", requestOptions = options)
        client.forAccount("999").reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", requestOptions = options)

        assertEquals(listOf("merged", "merged"), capture.requests.map { it.headers["X-Trace"] })
        client.close()
    }
}
