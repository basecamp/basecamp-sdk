package com.basecamp.sdk

import com.basecamp.sdk.generated.gauges
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.services.ListGaugeNeedlesOptions
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/**
 * People inside a response the SDK returns untyped (`JsonElement`).
 *
 * A typed response labels a sentinel person id in `Person`'s own serializer.
 * An untyped one has no serializer to do it, so the generated service rewrites
 * the tree it parsed (`normalizePersonIds(JsonElement)`), as `BaseService`
 * used to for every body. These go through the public generated methods,
 * because that is the path the tree rewrite is on: a sentinel becomes the
 * NUMBER 0 plus `system_label`, and a numeric string becomes a number.
 */
class UntypedPersonIdsTest {

    private val accountId = "999999999"
    private val projectId = 2085958500L

    private fun client(body: String) = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine { _ ->
            respond(
                content = body,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
    }

    private fun assertNumber(expected: Long, value: JsonElement?) {
        val primitive = value as JsonPrimitive
        assertFalse(primitive.isString, "expected a JSON number, got the string ${primitive.content}")
        assertEquals(expected, primitive.content.toLong())
    }

    @Test
    fun aPaginatedUntypedListLabelsASentinelCreator() = runTest {
        val body = """[{"id": 1, "type": "Gauge::Needle", "position": 72,
            "creator": {"id": "basecamp", "name": "Basecamp", "personable_type": "LocalPerson", "system_label": "spoofed"}}]"""

        val needles = client(body).forAccount(accountId).gauges.listGaugeNeedles(projectId, ListGaugeNeedlesOptions())

        val creator = needles[0].jsonObject["creator"]!!.jsonObject
        assertNumber(0, creator["id"])
        assertEquals(JsonPrimitive("basecamp"), creator["system_label"])
    }

    @Test
    fun anUntypedPageReadLabelsASentinelCreatorLikeItsWalk() = runTest {
        // The page sibling decodes through the same item decoder as the walk
        // above, so a one-page read of untyped items gets the tree rewrite too.
        val body = """[{"id": 1, "type": "Gauge::Needle", "position": 72,
            "creator": {"id": "basecamp", "name": "Basecamp", "personable_type": "LocalPerson", "system_label": "spoofed"}},
            {"id": 2, "type": "Gauge::Needle", "position": 80,
            "creator": {"id": "007", "name": "Bond", "personable_type": "User"}}]"""

        val page = client(body).forAccount(accountId).gauges.listGaugeNeedlesPage(projectId)

        val sentinel = page.items[0].jsonObject["creator"]!!.jsonObject
        assertNumber(0, sentinel["id"])
        assertEquals(JsonPrimitive("basecamp"), sentinel["system_label"])
        val person = page.items[1].jsonObject["creator"]!!.jsonObject
        assertNumber(7, person["id"])
        assertFalse("system_label" in person)
    }

    @Test
    fun aSingleUntypedResponseRewritesNestedPeople() = runTest {
        val body = """{"unreads": [{"id": 5, "creator": {"id": "campfire", "name": "Campfire", "personable_type": "LocalPerson"},
            "participants": [{"id": "007", "name": "Bond", "personable_type": "User"}]}], "reads": [], "memories": []}"""

        val readings = client(body).forAccount(accountId).myNotifications.myNotifications() as JsonObject

        val unread = readings["unreads"]!!.jsonArray[0].jsonObject
        val creator = unread["creator"]!!.jsonObject
        assertNumber(0, creator["id"])
        assertEquals(JsonPrimitive("campfire"), creator["system_label"])
        val participant = unread["participants"]!!.jsonArray[0].jsonObject
        assertNumber(7, participant["id"])
        assertFalse("system_label" in participant)
    }
}
