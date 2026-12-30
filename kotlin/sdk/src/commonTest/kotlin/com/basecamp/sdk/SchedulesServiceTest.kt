package com.basecamp.sdk

import com.basecamp.sdk.generated.schedules
import com.basecamp.sdk.generated.services.ReplaceScheduleEntryBody
import com.basecamp.sdk.generated.services.ReplaceScheduleEntryOccurrenceBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/**
 * The `updateEntry` / `editEntry` composites and the raw `replaceEntry` beside
 * them.
 *
 * Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113):
 * `updateEntry` reads the entry only to refuse a recurring one, then sends
 * exactly the members it was given, `editEntry` only the
 * members its block assigned, and `replaceEntry` sends an unset clearable
 * member as cleared. `""`, `[]` and `false` are values, not absences, so each
 * is sent when given.
 */
class SchedulesServiceTest {

    private val json = Json { ignoreUnknownKeys = true }

    private fun mockClient(handler: MockRequestHandler): BasecampClient {
        val engine = MockEngine(handler)
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
        }
    }

    /**
     * A populated read-back: a join link, a highlight and two participants are
     * all present, so any test that asserts they stay off the wire is asserting
     * against something the composite could have echoed.
     */
    private fun fullEntryJson(id: Long = 1069479523) = """{
        "id": $id, "status": "active", "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
        "title": "Team Meeting", "inherits_status": true, "type": "Schedule::Entry",
        "url": "https://3.basecampapi.com/999/buckets/1/schedule_entries/$id.json",
        "app_url": "https://3.basecamp.com/999/buckets/1/schedule_entries/$id",
        "parent": {"id": 1069479521, "title": "Schedule", "type": "Schedule", "url": "https://3.basecampapi.com/999/buckets/1/schedules/1069479521.json", "app_url": "https://3.basecamp.com/999/buckets/1/schedules/1069479521"},
        "bucket": {"id": 1, "name": "The Leto Laptop", "type": "Project"},
        "creator": {"id": 1049715914, "name": "Victor Cooper", "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z"},
        "summary": "Team Meeting",
        "description": "<div>Agenda in the doc.</div>",
        "description_attachments": [],
        "all_day": false,
        "starts_at": "2026-06-05T06:00:00Z",
        "ends_at": "2026-06-05T08:30:00Z",
        "join_url": "https://meet.example.com/team",
        "highlighted": true,
        "participants": [
            {"id": 1049715914, "name": "Victor Cooper"},
            {"id": 1049715915, "name": "Annie Bryan"}
        ]
    }"""

    private class WriteCapture {
        val methods = mutableListOf<String>()
        var putBody: kotlinx.serialization.json.JsonObject? = null
    }

    private fun captureClient(
        capture: WriteCapture,
        body: String = fullEntryJson(),
    ): BasecampClient = mockClient { request ->
        capture.methods.add(request.method.value)
        if (request.method == HttpMethod.Put) {
            capture.putBody = json.parseToJsonElement(
                (request.body as io.ktor.http.content.TextContent).text
            ).jsonObject
        }
        respond(
            content = body,
            status = HttpStatusCode.OK,
            headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
        )
    }

    // -- one occurrence --

    @Test
    fun replaceEntryOccurrenceSendsTheMembersGiven() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture, fullEntryJson(1069479600))

        val entry = client.forAccount("999").schedules.replaceEntryOccurrence(
            1069479523,
            "2026-06-12",
            ReplaceScheduleEntryOccurrenceBody(
                startsAt = "2026-06-13T06:00:00Z",
                endsAt = "2026-06-13T08:30:00Z",
                applyEditsToFuture = true,
            ),
        )

        assertEquals(1069479600L, entry.id)
        assertEquals(listOf("PUT"), capture.methods)
        assertEquals(
            json.parseToJsonElement(
                """{"starts_at": "2026-06-13T06:00:00Z", "ends_at": "2026-06-13T08:30:00Z", "apply_edits_to_future": true}""",
            ).jsonObject,
            capture.putBody,
        )
        client.close()
    }

    // A saved change has already split the series, so it is never sent again.
    @Test
    fun replaceEntryOccurrenceIsSentOnce() = runTest {
        for (status in listOf(HttpStatusCode.NotFound, HttpStatusCode.TooManyRequests, HttpStatusCode.ServiceUnavailable)) {
            var requests = 0
            val client = mockClient { _ ->
                requests += 1
                respond(content = "", status = status)
            }

            assertFailsWith<BasecampException> {
                client.forAccount("999").schedules.replaceEntryOccurrence(
                    1069479523,
                    "2026-06-12",
                    ReplaceScheduleEntryOccurrenceBody(startsAt = "2026-06-13", endsAt = "2026-06-13"),
                )
            }

            assertEquals(1, requests, "$status")
            client.close()
        }
    }

    // -- update --

    @Test
    fun updateReadsThenPutsTheMembersGivenAlone() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val entry = client.forAccount("999").schedules
            .updateEntry(1069479523, summary = "Team Meeting & Kickoff")

        assertEquals(1069479523L, entry.id)
        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(
            json.parseToJsonElement("""{"summary":"Team Meeting & Kickoff"}""").jsonObject,
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun updateSendsAnEmptyDescriptionAndAFalseAllDayAsGiven() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.updateEntry(1069479523, description = "", allDay = false)

        assertEquals(json.parseToJsonElement("""{"description":"","all_day":false}""").jsonObject, capture.putBody)

        client.close()
    }

    // Basecamp acts on notify's presence, not its value: a sent false would
    // recompute a drafted entry's subscribers just as true does.
    @Test
    fun updateSendsNotifyOnlyWhenTrue() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val schedules = client.forAccount("999").schedules

        schedules.updateEntry(1069479523, summary = "s", notify = true)
        assertEquals(JsonPrimitive(true), capture.putBody!!["notify"])
        schedules.updateEntry(1069479523, summary = "s", notify = false)
        assertEquals(json.parseToJsonElement("""{"summary":"s"}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun updateThatGivesNothingSendsAnEmptyBody() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.updateEntry(1069479523)

        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("{}").jsonObject, capture.putBody)

        client.close()
    }

    // The read only refuses: it revalidates like editEntry's, keeping the
    // caller's other options.
    @Test
    fun updateRevalidatesItsRead() = runTest {
        val gets = mutableListOf<io.ktor.client.request.HttpRequestData>()
        val client = mockClient { request ->
            if (request.method == HttpMethod.Get) gets += request
            respond(
                content = fullEntryJson(),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }

        client.forAccount("999").schedules.updateEntry(
            1069479523,
            summary = "s",
            requestOptions = RequestOptions.Default.withHeader("X-Request-Tag", "t"),
        )

        assertEquals("no-cache", gets.single().headers[HttpHeaders.CacheControl])
        assertEquals("t", gets.single().headers["X-Request-Tag"])

        client.close()
    }

    // Nothing from update's read is written: what the entry holds (a join
    // link, a highlight, two participants) never reaches the PUT unless the
    // caller gave it.
    @Test
    fun updateNeverEchoesTheCarveOutsFromTheReadBack() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.updateEntry(1069479523, summary = "Team Sync")

        val body = capture.putBody!!
        assertTrue("participant_ids" !in body, "an unaddressed participant list must stay off the wire")
        assertTrue("url" !in body, "an unaddressed join link must stay off the wire")
        assertTrue("highlighted" !in body, "an unaddressed highlight must stay off the wire")
        assertTrue("notify" !in body, "an unaddressed notify directive must stay off the wire")

        client.close()
    }

    // The falsey-value trap. "", [] and false are addresses, not absences, and
    // must survive body compaction: BC3 preserves what the request does not
    // address, so an omitted clear is not a clear at all.
    @Test
    fun updateExplicitEmptyCarveOutsReachTheWire() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.updateEntry(
            1069479523,
            url = "",
            highlighted = false,
            participantIds = emptyList(),
        )

        val body = capture.putBody!!
        assertTrue("url" in body, "an explicit clear must be sent, not omitted")
        assertEquals("", body["url"]?.jsonPrimitive?.content)
        assertTrue("highlighted" in body, "an explicit false must be sent, not omitted")
        assertEquals("false", body["highlighted"]?.jsonPrimitive?.content)
        assertTrue("participant_ids" in body, "an explicit empty list must be sent, not omitted")
        assertEquals(JsonArray(emptyList()), body["participant_ids"])

        client.close()
    }

    @Test
    fun updateAddressedCarveOutsAreIndependent() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.updateEntry(
            1069479523,
            url = "https://meet.example.com/new-room",
            highlighted = true,
        )

        val body = capture.putBody!!
        // The caller's join link goes on the wire under `url` — the request
        // spelling — even though the response returns it as `join_url`.
        assertEquals("https://meet.example.com/new-room", body["url"]?.jsonPrimitive?.content)
        assertEquals("true", body["highlighted"]?.jsonPrimitive?.content)
        // ...and participants stay off it, so the carve-outs are independent
        // rather than all-or-nothing.
        assertTrue("participant_ids" !in body, "an unaddressed participant list must stay off the wire")

        client.close()
    }

    @Test
    fun updateAndEditHooksObserveTheWireOperations() = runTest {
        val operations = mutableListOf<String>()
        val hooks = object : BasecampHooks {
            override fun onOperationStart(info: OperationInfo) {
                operations.add(info.operation)
            }
        }
        val engine = MockEngine { _ ->
            respond(
                content = fullEntryJson(),
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            this.hooks = hooks
        }

        client.forAccount("999").schedules.updateEntry(1069479523, summary = "observed")
        client.forAccount("999").schedules.editEntry(1069479523) { summary = "edited" }

        assertEquals(
            listOf("GetScheduleEntry", "ReplaceScheduleEntry", "GetScheduleEntry", "ReplaceScheduleEntry"),
            operations,
        )

        client.close()
    }

    // -- edit --

    @Test
    fun editSeesTheReadAndSendsOnlyWhatItAssigned() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val entry = client.forAccount("999").schedules.editEntry(1069479523) {
            assertEquals("Team Meeting", summary)
            assertEquals("2026-06-05T06:00:00Z", startsAt)
            assertEquals("<div>Agenda in the doc.</div>", description)
            assertEquals(false, allDay)
            // Seeded for reading: `url` from join_url, and participant_ids from
            // the participants' ids.
            assertEquals("https://meet.example.com/team", url)
            assertEquals(true, highlighted)
            assertEquals(listOf(1049715914L, 1049715915L), participantIds)
            description = ""
        }

        assertEquals(1069479523L, entry.id)
        assertEquals(listOf("GET", "PUT"), capture.methods)
        assertEquals(json.parseToJsonElement("""{"description":""}""").jsonObject, capture.putBody)

        client.close()
    }

    @Test
    fun editThatAssignsNothingSendsNoPutAndReturnsTheRead() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val entry = client.forAccount("999").schedules.editEntry(1069479523) {
            assertEquals("Team Meeting", summary)
        }

        assertEquals(listOf("GET"), capture.methods)
        assertEquals("Team Meeting", entry.summary)

        client.close()
    }

    // Reading a field is not assigning it: the block inspects all three and
    // assigns none, so edit cannot simply send what it was seeded with.
    @Test
    fun editUntouchedCarveOutsStayOffTheWire() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.editEntry(1069479523) {
            assertEquals("https://meet.example.com/team", url)
            assertEquals(true, highlighted)
            assertEquals(listOf(1049715914L, 1049715915L), participantIds)
            summary = "Team Sync"
        }

        val body = capture.putBody!!
        assertEquals("Team Sync", body["summary"]?.jsonPrimitive?.content)
        assertTrue("participant_ids" !in body, "an untouched participant list must stay off the wire")
        assertTrue("url" !in body, "an untouched join link must stay off the wire")
        assertTrue("highlighted" !in body, "an untouched highlight must stay off the wire")

        client.close()
    }

    // Why edit tracks assignment by setter rather than diffing values: the
    // block assigns exactly what the GET returned, so a diff would conclude
    // nothing changed and send nothing. Intent is not recoverable from the value.
    @Test
    fun editAssigningTheReadBacksOwnValueStillSendsIt() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.editEntry(1069479523) {
            url = url
            highlighted = highlighted
            participantIds = participantIds
        }

        val body = capture.putBody!!
        assertEquals("https://meet.example.com/team", body["url"]?.jsonPrimitive?.content)
        assertEquals("true", body["highlighted"]?.jsonPrimitive?.content)
        assertEquals(
            listOf(1049715914L, 1049715915L),
            body["participant_ids"]?.jsonArray?.map { it.jsonPrimitive.long },
        )

        client.close()
    }

    // A participant list changed in place, through a cast, is found against a
    // copy of its seed and sent (SPEC §18 "assigned or changed").
    @Test
    fun editSendsParticipantsChangedInPlace() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.editEntry(1069479523) {
            @Suppress("UNCHECKED_CAST")
            (participantIds as MutableList<Long>).add(7L)
        }

        val sent = capture.putBody!!
        assertEquals(setOf("participant_ids"), sent.keys)
        assertEquals(7L, sent["participant_ids"]!!.jsonArray.last().jsonPrimitive.content.toLong())

        client.close()
    }

    // notify is a directive, not state: nothing in the read-back seeds it, it
    // rides the wire only when assigned true, and only beside a stored field,
    // never deciding by itself that the edit writes.
    @Test
    fun editSendsNotifyOnlyBesideAStoredField() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)
        val schedules = client.forAccount("999").schedules

        schedules.editEntry(1069479523) {
            assertEquals(null, notify)
            notify = true
        }
        schedules.editEntry(1069479523) { notify = false }
        assertEquals(listOf("GET", "GET"), capture.methods)

        schedules.editEntry(1069479523) {
            summary = "Team Sync"
            notify = false
        }
        assertEquals(json.parseToJsonElement("""{"summary":"Team Sync"}""").jsonObject, capture.putBody)

        schedules.editEntry(1069479523) {
            summary = "Team Sync"
            notify = null
        }
        assertEquals(json.parseToJsonElement("""{"summary":"Team Sync"}""").jsonObject, capture.putBody)

        schedules.editEntry(1069479523) {
            summary = "Team Sync"
            notify = true
        }
        assertEquals(
            json.parseToJsonElement("""{"summary":"Team Sync","notify":true}""").jsonObject,
            capture.putBody,
        )

        client.close()
    }

    // A null assigned to a boolean has no empty spelling: body compaction would
    // drop it, so the assignment would silently send nothing. Refuse it instead.
    @Test
    fun editRefusesANullBooleanCarveOut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        assertFailsWith<BasecampException.Usage> {
            client.forAccount("999").schedules.editEntry(1069479523) {
                highlighted = null
            }
        }

        assertEquals(listOf("GET"), capture.methods)

        client.close()
    }

    @Test
    fun editBlockErrorAbortsWithoutPut() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        try {
            client.forAccount("999").schedules.editEntry(1069479523) {
                summary = "never written"
                error("abort")
            }
            kotlin.test.fail("expected the block error to propagate")
        } catch (e: IllegalStateException) {
            assertEquals("abort", e.message)
        }

        assertEquals(listOf("GET"), capture.methods)

        client.close()
    }

    // -- A read that is not this entry's own state --

    private suspend fun assertRefusesWithoutPut(body: String, block: suspend (AccountClient) -> Unit) {
        val capture = WriteCapture()
        val client = captureClient(capture, body)
        val e = assertFailsWith<BasecampException.Usage> { block(client.forAccount("999")) }
        assertEquals(BasecampException.CODE_USAGE, e.code)
        assertTrue(e.hint != null, "expected a hint naming the escape hatch")
        assertEquals(listOf("GET"), capture.methods)
        client.close()
    }

    private fun recurringEntryJson() = fullEntryJson().trimEnd().removeSuffix("}") +
        """, "recurrence_schedule": {"frequency": "every_week", "days": [5], "hour": 6, "minute": 0, "start_date": "2026-06-05"}}"""

    @Test
    fun updateRefusesARecurringEntryBeforeAnyPut() = runTest {
        assertRefusesWithoutPut(recurringEntryJson()) {
            it.schedules.updateEntry(1069479523, summary = "never written")
        }
    }

    @Test
    fun updateRefusesAReadForAnotherEntry() = runTest {
        assertRefusesWithoutPut(fullEntryJson(id = 1069479999)) {
            it.schedules.updateEntry(1069479523, summary = "never written")
        }
    }

    @Test
    fun editRefusesARecurringEntryBeforeTheBlockRuns() = runTest {
        var ran = false
        assertRefusesWithoutPut(recurringEntryJson()) {
            it.schedules.editEntry(1069479523) { ran = true }
        }
        assertFalse(ran, "the block ran on an occurrence's read")
    }

    @Test
    fun editRefusesAReadForAnotherEntry() = runTest {
        var ran = false
        assertRefusesWithoutPut(fullEntryJson(id = 1069479999)) {
            it.schedules.editEntry(1069479523) { ran = true; summary = "never written" }
        }
        assertFalse(ran, "the block ran on another entry's read")
    }

    // -- Raw replace --

    @Test
    fun replaceSendsEveryUnsetClearableFieldAsClearedWithNoGet() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        val entry = client.forAccount("999").schedules.replaceEntry(
            1069479523,
            ReplaceScheduleEntryBody(
                summary = "Team Meeting",
                startsAt = "2026-06-05T06:00:00Z",
                endsAt = "2026-06-05T08:30:00Z",
            ),
        )

        assertEquals(1069479523L, entry.id)
        assertEquals(listOf("PUT"), capture.methods)
        // The raw path is destructive by design for the rebuilt fields, which
        // go out cleared ("" / false) rather than omitted, and silent for the
        // carve-outs and the notify directive, which stay off the wire.
        assertEquals(
            kotlinx.serialization.json.JsonObject(
                mapOf(
                    "summary" to kotlinx.serialization.json.JsonPrimitive("Team Meeting"),
                    "starts_at" to kotlinx.serialization.json.JsonPrimitive("2026-06-05T06:00:00Z"),
                    "ends_at" to kotlinx.serialization.json.JsonPrimitive("2026-06-05T08:30:00Z"),
                    "description" to kotlinx.serialization.json.JsonPrimitive(""),
                    "all_day" to kotlinx.serialization.json.JsonPrimitive(false),
                ),
            ),
            capture.putBody,
        )

        client.close()
    }

    @Test
    fun replaceSendsAnUnsetSummaryAsEmpty() = runTest {
        val capture = WriteCapture()
        val client = captureClient(capture)

        client.forAccount("999").schedules.replaceEntry(
            1069479523,
            ReplaceScheduleEntryBody(
                startsAt = "2026-06-05T06:00:00Z",
                endsAt = "2026-06-05T08:30:00Z",
                description = "<p>agenda</p>",
                allDay = true,
            ),
        )

        val body = capture.putBody!!
        assertEquals(kotlinx.serialization.json.JsonPrimitive(""), body["summary"])
        assertEquals(kotlinx.serialization.json.JsonPrimitive("<p>agenda</p>"), body["description"])
        assertEquals(kotlinx.serialization.json.JsonPrimitive(true), body["all_day"])

        client.close()
    }

    // -- Create with a recurrence --

    @Test
    fun createEntrySendsTheRecurrenceAndRecursUntil() = runTest {
        var posted: kotlinx.serialization.json.JsonObject? = null
        val client = mockClient { request ->
            posted = json.parseToJsonElement((request.body as io.ktor.http.content.TextContent).text).jsonObject
            respond(
                content = fullEntryJson(),
                status = HttpStatusCode.Created,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
        val recurrence = kotlinx.serialization.json.buildJsonObject {
            put("frequency", kotlinx.serialization.json.JsonPrimitive("every_month"))
            put("week_instance", kotlinx.serialization.json.JsonPrimitive(-1))
        }

        client.forAccount("999").schedules.createEntry(
            42L,
            com.basecamp.sdk.generated.services.CreateScheduleEntryBody(
                summary = "Monthly review",
                startsAt = "2026-01-27T15:00:00Z",
                endsAt = "2026-01-27T16:00:00Z",
                recurrenceSchedule = recurrence,
                recursUntil = "2026-12-31",
            ),
        )

        val body = assertNotNull(posted)
        assertEquals(recurrence, body["recurrence_schedule"])
        assertEquals("2026-12-31", body["recurs_until"]?.jsonPrimitive?.content)
        client.close()
    }
}
