package com.basecamp.sdk

import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.services.RecordingSummary
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Instant

/**
 * A malformed `format: date-time` value is a decode failure like any other
 * (SPEC.md §6, §10): every Instant member fails as a [SerializationException],
 * never as the stdlib's InstantFormatException (an IllegalArgumentException),
 * which BaseService.decodeOrApiError deliberately does not map.
 */
class WireInstantTest {

    private val plain = Json { ignoreUnknownKeys = true }

    private fun projectJson(createdAt: String = "2022-10-28T08:23:58Z", startDate: String = "2024-02-29") = """{
        "id": 1, "status": "active", "created_at": "$createdAt", "updated_at": "2022-10-28T08:23:58Z",
        "name": "P", "url": "https://3.basecampapi.com/1/projects/1.json",
        "app_url": "https://3.basecamp.com/1/projects/1", "people": {"team": {"count": 0, "sample": []}}, "start_date": "$startDate"
    }"""

    private val badInstants = listOf("not-a-date", "2022-10-28", "2022-13-28T08:23:58Z", "2022-10-28T08:23:58", "2022-10-28T08:23:58Zjunk", "")

    @Test
    fun aMalformedInstantInAModelIsASerializationException() {
        // The same document with a good instant decodes, so the failure is the instant's.
        assertEquals(Instant.parse("2022-10-28T08:23:58Z"), plain.decodeFromString(Project.serializer(), projectJson()).createdAt)
        for (bad in badInstants) {
            val e = assertFailsWith<SerializationException>(bad) { plain.decodeFromString(Project.serializer(), projectJson(createdAt = bad)) }
            assertTrue("RFC 3339" in e.message.orEmpty(), "$bad: ${e.message}")
        }
    }

    @Test
    fun aMalformedInstantInRecordingSummaryIsASerializationException() {
        val json = """{"id": 7, "status": "active", "type": "CloudFile", "title": "t", "app_url": "a",
            "mentioned_person_ids": [], "content": "", "updated_at": "not-a-date"}"""
        assertFailsWith<SerializationException> { plain.decodeFromString(RecordingSummary.serializer(), json) }
    }

    @Test
    fun instantsStillEncodeAsTheStdlibSpellsThem() {
        val p = plain.decodeFromString(Project.serializer(), projectJson(createdAt = "2022-10-28T08:23:58.169+05:30"))
        assertTrue("\"created_at\":\"2022-10-28T02:53:58.169Z\"" in plain.encodeToString(Project.serializer(), p))
    }

    private val jsonHeaders = headersOf(HttpHeaders.ContentType, "application/json")

    private fun mockClient(body: String): BasecampClient = testBasecampClient {
        accessToken("test-token")
        baseUrl = "http://localhost:3000"
        engine = MockEngine { respond(body, HttpStatusCode.OK, jsonHeaders) }
        enableRetry = false
    }

    @Test
    fun aMalformedInstantInA200BodyIsAStatuslessApiError() = runTest {
        val client = mockClient(projectJson(createdAt = "not-a-date"))
        val error = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertNull(error.httpStatus)
        assertIs<SerializationException>(error.decodeFailure)
        client.close()
    }

    @Test
    fun aMalformedCalendarDateInA200BodyIsAStatuslessApiErrorToo() = runTest {
        val client = mockClient(projectJson(startDate = "2023-02-29"))
        val error = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertNull(error.httpStatus)
        assertIs<SerializationException>(error.decodeFailure)
        client.close()
    }
}
