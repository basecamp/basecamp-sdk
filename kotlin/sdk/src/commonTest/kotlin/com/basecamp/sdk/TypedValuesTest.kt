package com.basecamp.sdk

import com.basecamp.sdk.generated.models.AdmissionsPolicy
import com.basecamp.sdk.generated.models.DevicePlatform
import com.basecamp.sdk.generated.models.EmbedStatus
import com.basecamp.sdk.generated.models.FilingStatus
import com.basecamp.sdk.generated.models.FirstWeekDay
import com.basecamp.sdk.generated.models.GoogleDocumentType
import com.basecamp.sdk.generated.models.NotificationSettingsState
import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.models.ProjectConstructionStatus
import com.basecamp.sdk.generated.models.ProjectPurpose
import com.basecamp.sdk.generated.models.ProjectStatus
import com.basecamp.sdk.generated.models.Recording
import com.basecamp.sdk.generated.models.RecordingStatus
import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.models.RecurrenceFrequency
import com.basecamp.sdk.generated.models.TemplateAnchorKind
import com.basecamp.sdk.generated.models.RecurrenceSchedule
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateProjectBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Instant

/**
 * SPEC.md §10, Date/Time Fields and Open Enums.
 *
 * Every decode here goes through a bare [Json] the test builds itself, not the
 * SDK's configured instance: the SPEC requires decoding to be the type's job,
 * so a consumer re-decoding cached models with its own decoder gets the same
 * values.
 */
class TypedValuesTest {

    // A consumer's own decoder: nothing the SDK configures.
    private val plain = Json { ignoreUnknownKeys = true }

    private fun projectJson(status: String, purpose: String, createdAt: String, updatedAt: String, startDate: String) = """{
        "id": 1, "status": "$status", "purpose": "$purpose",
        "created_at": "$createdAt", "updated_at": "$updatedAt",
        "start_date": "$startDate", "end_date": "2024-12-31",
        "name": "P", "url": "https://3.basecampapi.com/1/projects/1.json",
        "app_url": "https://3.basecamp.com/1/projects/1"
    }"""

    private fun project(createdAt: String = "2022-10-28T08:23:58Z", startDate: String = "2024-02-29", status: String = "active", purpose: String = "topic", updatedAt: String = createdAt) =
        plain.decodeFromString<Project>(projectJson(status, purpose, createdAt, updatedAt, startDate))

    private fun reencoded(p: Project) = plain.parseToJsonElement(plain.encodeToString(Project.serializer(), p)).jsonObject

    // -- Open enums --

    @Test
    fun unknownEnumValueDecodesAndReencodesRaw() {
        val p = project(status = "incinerated", purpose = "skunkworks")
        assertEquals("incinerated", p.status.value)
        assertFalse(p.status.isKnown)
        assertTrue(p.status !in ProjectStatus.entries)
        assertEquals("skunkworks", p.purpose!!.value)
        assertFalse(p.purpose!!.isKnown)

        val out = reencoded(p)
        assertEquals("incinerated", out["status"]!!.jsonPrimitive.content)
        assertEquals("skunkworks", out["purpose"]!!.jsonPrimitive.content)
    }

    @Test
    fun knownEnumValueDecodesAsItsConstant() {
        val p = project(status = "archived", purpose = "company_hq")
        assertEquals(ProjectStatus.ARCHIVED, p.status)
        assertTrue(p.status.isKnown)
        assertEquals(ProjectPurpose.COMPANY_HQ, p.purpose)
        val matched = when (p.status) {
            ProjectStatus.ARCHIVED -> "archived"
            else -> "other"
        }
        assertEquals("archived", matched)
        assertEquals("archived", reencoded(p)["status"]!!.jsonPrimitive.content)
    }

    @Test
    fun namespacedRecordingTypeDecodesAsKnownAndUnknownKeepsRaw() {
        val json = """{
            "id": 7, "status": "copying", "type": "TYPE", "title": "t",
            "visible_to_clients": false, "inherits_status": true,
            "created_at": "2022-10-28T15:21:46+00:00", "updated_at": "2022-10-28T15:21:46.169Z",
            "url": "https://3.basecampapi.com/1/r/7.json", "app_url": "https://3.basecamp.com/1/r/7",
            "bucket": {"id": 2, "name": "B", "type": "Project"},
            "creator": {"id": 3, "name": "C"},
            "parent": {"id": 8, "title": "p", "type": "Chat::Lines::Text",
                       "url": "https://3.basecampapi.com/1/r/8.json", "app_url": "https://3.basecamp.com/1/r/8"}
        }"""
        val unknown = plain.decodeFromString<Recording>(json.replace("TYPE", "Kanban::Future"))
        assertEquals("Kanban::Future", unknown.type.value)
        assertFalse(unknown.type.isKnown)
        assertEquals(RecordingStatus.COPYING, unknown.status)
        assertEquals(RecordingType.CHAT_LINES_TEXT, unknown.parent!!.type)
        val out = plain.parseToJsonElement(plain.encodeToString(Recording.serializer(), unknown)).jsonObject
        assertEquals("Kanban::Future", out["type"]!!.jsonPrimitive.content)
        assertEquals("copying", out["status"]!!.jsonPrimitive.content)
        assertEquals("Chat::Lines::Text", out["parent"]!!.jsonObject["type"]!!.jsonPrimitive.content)

        val known = plain.decodeFromString<Recording>(json.replace("TYPE", "Kanban::Card"))
        assertEquals(RecordingType.KANBAN_CARD, known.type)
        assertTrue(known.type.isKnown)
    }

    @Test
    fun unknownRecurrenceFrequencyKeepsRaw() {
        val json = """{"frequency": "FREQ", "hour": 9, "minute": 30, "start_date": "2026-01-05", "days": null}"""
        val unknown = plain.decodeFromString<RecurrenceSchedule>(json.replace("FREQ", "every_fortnight"))
        assertEquals("every_fortnight", unknown.frequency.value)
        assertFalse(unknown.frequency.isKnown)
        val out = plain.parseToJsonElement(plain.encodeToString(RecurrenceSchedule.serializer(), unknown)).jsonObject
        assertEquals("every_fortnight", out["frequency"]!!.jsonPrimitive.content)

        val known = plain.decodeFromString<RecurrenceSchedule>(json.replace("FREQ", "every_weekday"))
        assertEquals(RecurrenceFrequency.EVERY_WEEKDAY, known.frequency)
        assertTrue(known.frequency.isKnown)
    }

    /** Every known value of every open enum: decodes to its own constant, re-encodes unchanged. */
    @Test
    fun everyKnownValueRoundTrips() {
        fun <T> check(name: String, serializer: KSerializer<T>, entries: List<T>, raw: (T) -> String) {
            assertTrue(entries.isNotEmpty(), "$name has no entries")
            assertEquals(entries.size, entries.toSet().size, "$name: two constants share a value")
            for (entry in entries) {
                val wire = "\"" + raw(entry) + "\""
                val decoded = plain.decodeFromString(serializer, wire)
                assertEquals(entry, decoded, "$name " + raw(entry))
                assertEquals(wire, plain.encodeToString(serializer, decoded), "$name " + raw(entry) + " re-encode")
            }
        }
        check("RecordingStatus", RecordingStatus.serializer(), RecordingStatus.entries) { it.value }
        check("ProjectStatus", ProjectStatus.serializer(), ProjectStatus.entries) { it.value }
        check("ProjectPurpose", ProjectPurpose.serializer(), ProjectPurpose.entries) { it.value }
        check("AdmissionsPolicy", AdmissionsPolicy.serializer(), AdmissionsPolicy.entries) { it.value }
        check("RecordingType", RecordingType.serializer(), RecordingType.entries) { it.value }
        check("GoogleDocumentType", GoogleDocumentType.serializer(), GoogleDocumentType.entries) { it.value }
        check("FilingStatus", FilingStatus.serializer(), FilingStatus.entries) { it.value }
        check("ProjectConstructionStatus", ProjectConstructionStatus.serializer(), ProjectConstructionStatus.entries) { it.value }
        check("EmbedStatus", EmbedStatus.serializer(), EmbedStatus.entries) { it.value }
        check("NotificationSettingsState", NotificationSettingsState.serializer(), NotificationSettingsState.entries) { it.value }
        check("DevicePlatform", DevicePlatform.serializer(), DevicePlatform.entries) { it.value }
        check("FirstWeekDay", FirstWeekDay.serializer(), FirstWeekDay.entries) { it.value }
        check("RecurrenceFrequency", RecurrenceFrequency.serializer(), RecurrenceFrequency.entries) { it.value }
        check("TemplateAnchorKind", TemplateAnchorKind.serializer(), TemplateAnchorKind.entries) { it.value }
        assertEquals(65, RecordingType.entries.size)
        assertTrue(RecordingType.entries.all { it.isKnown })
    }

    @Test
    fun constantNamesMapToTheirWireValues() {
        assertEquals("Chat::Lines::Text", RecordingType.CHAT_LINES_TEXT.value)
        assertEquals("Chat::Lines::RichText", RecordingType.CHAT_LINES_RICH_TEXT.value)
        assertEquals("Client::Approval::Response", RecordingType.CLIENT_APPROVAL_RESPONSE.value)
        assertEquals("AutolinkedImage", RecordingType.AUTOLINKED_IMAGE.value)
        assertEquals("company_hq", ProjectPurpose.COMPANY_HQ.value)
        assertEquals("not_found", EmbedStatus.NOT_FOUND.value)
        assertEquals("Sunday", FirstWeekDay.SUNDAY.value)
    }

    @Test
    fun enumIsAStringOnTheWireNotAnObject() {
        assertEquals("\"active\"", plain.encodeToString(RecordingStatus.serializer(), RecordingStatus.ACTIVE))
        assertFailsWith<Exception> { plain.decodeFromString(RecordingStatus.serializer(), """{"value":"active"}""") }
    }

    @Test
    fun requestBodySendsTheRawEnumStringKnownOrNot() = runTest {
        var captured: String? = null
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                captured = request.body.toByteArray().decodeToString()
                respond(
                    content = projectJson("active", "topic", "2022-10-28T08:23:58Z", "2022-10-28T08:23:58Z", "2024-02-29"),
                    status = HttpStatusCode.Created,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        client.forAccount("12345").projects.create(
            CreateProjectBody(name = "N", purpose = ProjectPurpose("skunkworks"), admissions = AdmissionsPolicy.TEAM),
        )
        val body = plain.parseToJsonElement(captured!!).jsonObject
        assertTrue(body["purpose"]!!.jsonPrimitive.isString)
        assertEquals("skunkworks", body["purpose"]!!.jsonPrimitive.content)
        assertEquals("team", body["admissions"]!!.jsonPrimitive.content)
        client.close()
    }

    // -- Dates --

    @Test
    fun instantDecodesWithAndWithoutFractionAndWithZOrOffset() {
        val withMillis = Instant.fromEpochMilliseconds(1666925638169L) // 2022-10-28T02:53:58.169Z
        val wholeSecond = Instant.fromEpochSeconds(1666925638L)
        val cases = mapOf(
            "2022-10-28T02:53:58.169Z" to withMillis,
            "2022-10-28T08:23:58.169+05:30" to withMillis,
            "2022-10-27T21:53:58.169-05:00" to withMillis,
            "2022-10-28T02:53:58Z" to wholeSecond,
            "2022-10-28T02:53:58+00:00" to wholeSecond,
        )
        for ((wire, expected) in cases) {
            val p = project(createdAt = wire)
            assertEquals(expected, p.createdAt, wire)
            assertEquals(expected, p.updatedAt, wire)
        }
    }

    @Test
    fun instantReencodesAsTheSameMomentInUtc() {
        val out = reencoded(project(createdAt = "2022-10-28T08:23:58.169+05:30"))
        // Same instant, spelled in UTC: equal, though not byte-identical (SPEC §10
        // asserts only that timestamps decode).
        assertEquals("2022-10-28T02:53:58.169Z", out["created_at"]!!.jsonPrimitive.content)
    }

    @Test
    fun dateDecodesToADateAndReencodesIdentically() {
        for (wire in listOf("2024-02-29", "2024-12-31", "2024-01-01", "0999-01-01")) {
            val p = project(startDate = wire)
            assertEquals(CalendarDate.parse(wire), p.startDate)
            assertEquals(wire, p.startDate.toString())
            assertEquals(wire, reencoded(p)["start_date"]!!.jsonPrimitive.content, "re-encode of $wire")
        }
        // A calendar date, not a midnight instant: no time, no zone to shift it.
        assertEquals(CalendarDate(2024, 2, 29), project(startDate = "2024-02-29").startDate)
    }

    @Test
    fun dateRefusesATimestamp() {
        assertFailsWith<Exception> { project(startDate = "2024-02-29T00:00:00Z") }
    }
}
