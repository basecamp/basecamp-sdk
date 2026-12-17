package com.basecamp.sdk

import com.basecamp.sdk.generated.models.AdmissionsPolicy
import com.basecamp.sdk.generated.models.DevicePlatform
import com.basecamp.sdk.generated.models.EmbedStatus
import com.basecamp.sdk.generated.models.FilingStatus
import com.basecamp.sdk.generated.models.FirstWeekDay
import com.basecamp.sdk.generated.models.GoogleDocumentType
import com.basecamp.sdk.generated.models.NotificationSettingsState
import com.basecamp.sdk.generated.models.ProjectConstructionStatus
import com.basecamp.sdk.generated.models.ProjectPurpose
import com.basecamp.sdk.generated.models.ProjectStatus
import com.basecamp.sdk.generated.models.RecordingStatus
import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.models.RecurrenceFrequency
import com.basecamp.sdk.generated.models.TemplateAnchorKind
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * The open enums against the spec itself, so a value the generator dropped or
 * mis-mapped fails here rather than passing a loop over the generated list.
 * Every enum value in openapi.json, all 65 RecordingType values included, must
 * be a known constant whose value is that exact string.
 */
class OpenEnumSpecCoverageTest {

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from " + File(".").absolutePath }
    }

    /** Known values per enum, as the generated code lists them. */
    private val generated: Map<String, Pair<List<String>, (String) -> Boolean>> = mapOf(
        "AdmissionsPolicy" to (AdmissionsPolicy.entries.map { it.value } to { v: String -> AdmissionsPolicy(v).isKnown }),
        "DevicePlatform" to (DevicePlatform.entries.map { it.value } to { v: String -> DevicePlatform(v).isKnown }),
        "EmbedStatus" to (EmbedStatus.entries.map { it.value } to { v: String -> EmbedStatus(v).isKnown }),
        "FilingStatus" to (FilingStatus.entries.map { it.value } to { v: String -> FilingStatus(v).isKnown }),
        "FirstWeekDay" to (FirstWeekDay.entries.map { it.value } to { v: String -> FirstWeekDay(v).isKnown }),
        "GoogleDocumentType" to (GoogleDocumentType.entries.map { it.value } to { v: String -> GoogleDocumentType(v).isKnown }),
        "NotificationSettingsState" to (NotificationSettingsState.entries.map { it.value } to { v: String -> NotificationSettingsState(v).isKnown }),
        "ProjectConstructionStatus" to (ProjectConstructionStatus.entries.map { it.value } to { v: String -> ProjectConstructionStatus(v).isKnown }),
        "ProjectPurpose" to (ProjectPurpose.entries.map { it.value } to { v: String -> ProjectPurpose(v).isKnown }),
        "ProjectStatus" to (ProjectStatus.entries.map { it.value } to { v: String -> ProjectStatus(v).isKnown }),
        "RecordingStatus" to (RecordingStatus.entries.map { it.value } to { v: String -> RecordingStatus(v).isKnown }),
        "RecordingType" to (RecordingType.entries.map { it.value } to { v: String -> RecordingType(v).isKnown }),
        "RecurrenceFrequency" to (RecurrenceFrequency.entries.map { it.value } to { v: String -> RecurrenceFrequency(v).isKnown }),
        "TemplateAnchorKind" to (TemplateAnchorKind.entries.map { it.value } to { v: String -> TemplateAnchorKind(v).isKnown }),
    )

    @Test
    fun everySpecEnumValueIsAKnownConstant() {
        val schemas = Json.parseToJsonElement(File(repoRoot(), "openapi.json").readText())
            .jsonObject["components"]!!.jsonObject["schemas"]!!.jsonObject
        // openapi.json writes each open enum as anyOf [{type, enum: known}, {type}]
        // so generators outside this repo admit a new value; the known values are
        // the first branch's.
        val specEnums = schemas.filterValues { (it as? JsonObject)?.containsKey("x-basecamp-open-enum") == true }
            .mapValues { (name, s) ->
                val anyOf = s.jsonObject["anyOf"]!!.jsonArray
                assertEquals(2, anyOf.size, "$name: open-enum wrapper is not two branches")
                assertEquals(JsonObject(mapOf("type" to JsonPrimitive("string"))), anyOf[1], "$name: second branch must admit any string")
                JsonObject(s.jsonObject + ("enum" to anyOf[0].jsonObject.getValue("enum")))
            }

        assertEquals(specEnums.keys.sorted(), generated.keys.sorted(), "open enums in the spec vs. in this test")
        var total = 0
        for ((name, schema) in specEnums) {
            assertTrue(schema["x-basecamp-open-enum"]!!.jsonPrimitive.boolean, "$name is not marked open")
            val specValues = schema["enum"]!!.jsonArray.map { (it as JsonPrimitive).content }
            val (known, isKnown) = generated.getValue(name)
            assertEquals(specValues, known, "$name: generated constants differ from the spec's enum list")
            for (v in specValues) {
                assertTrue(isKnown(v), "$name: \"$v\" does not decode as known")
                total++
            }
        }
        assertEquals(65, specEnums.getValue("RecordingType")["enum"]!!.jsonArray.size)
        assertTrue(total >= 100, "only $total enum values checked")
    }
}
