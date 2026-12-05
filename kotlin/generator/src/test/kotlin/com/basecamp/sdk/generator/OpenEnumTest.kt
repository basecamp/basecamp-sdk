package com.basecamp.sdk.generator

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * Open enums (SPEC.md §10): the identifier mapping, the collision refusal, and
 * the refusal of an enum the spec did not mark open.
 */
class OpenEnumTest {

    private fun api(vararg enums: Pair<String, JsonObject>) = OpenApiParser(
        buildJsonObject {
            putJsonObject("components") {
                putJsonObject("schemas") { enums.forEach { (n, s) -> put(n, s) } }
            }
            putJsonObject("paths") {}
        }
    )

    private fun enumSchema(vararg values: String, open: Boolean = true) = buildJsonObject {
        put("type", "string")
        putJsonArray("enum") { values.forEach { add(it) } }
        if (open) put("x-basecamp-open-enum", true)
    }

    @Test
    fun constantNames() {
        assertEquals("ACTIVE", enumConstantName("active"))
        assertEquals("COMPANY_HQ", enumConstantName("company_hq"))
        assertEquals("NOT_FOUND", enumConstantName("not_found"))
        assertEquals("CHAT_LINES_TEXT", enumConstantName("Chat::Lines::Text"))
        assertEquals("CHAT_LINES_RICH_TEXT", enumConstantName("Chat::Lines::RichText"))
        assertEquals("KANBAN_CARD", enumConstantName("Kanban::Card"))
        assertEquals("CLIENT_APPROVAL_RESPONSE", enumConstantName("Client::Approval::Response"))
        assertEquals("AUTOLINKED_IMAGE", enumConstantName("AutolinkedImage"))
        assertEquals("SUNDAY", enumConstantName("Sunday"))
        assertEquals("_2FA", enumConstantName("2fa"))
    }

    @Test
    fun collidingIdentifiersAreRefused() {
        val a = api("Clash" to enumSchema("Kanban::Card", "kanban_card"))
        val (name, values) = a.openEnumSchemas().single()
        val e = assertFailsWith<IllegalArgumentException> { EnumEmitter(a).generateEnum(name, values) }
        assertTrue("KANBAN_CARD" in e.message!!)
    }

    @Test
    fun anEnumNotMarkedOpenIsRefused() {
        val a = api("Closed" to enumSchema("a", "b", open = false))
        assertFailsWith<IllegalArgumentException> { a.openEnumSchemas() }
    }

    @Test
    fun emitsAFinalClassWithEveryValueAndRawStringLiterals() {
        val a = api("RecordingType" to enumSchema("Chat::Lines::Text", "Kanban::Card", "Price\$"))
        val src = EnumEmitter(a).generateEnum("RecordingType", a.openEnumSchemas().single().second)
        assertTrue("class RecordingType private constructor(val value: String)" in src)
        // Not a value class: those mangle every JVM signature that touches them.
        assertTrue("value class" !in src && "@JvmInline" !in src)
        assertTrue("@Serializable(with = RecordingType.Serializer::class)" in src)
        assertTrue("@JvmStatic\n        fun of(value: String): RecordingType" in src)
        assertTrue("val CHAT_LINES_TEXT: RecordingType = RecordingType(\"Chat::Lines::Text\")" in src)
        assertTrue("val KANBAN_CARD: RecordingType = RecordingType(\"Kanban::Card\")" in src)
        // A '$' in a value is escaped, not read as a Kotlin template.
        assertTrue("RecordingType(\"Price\\\$\")" in src)
        assertTrue(Regex("entries: List<RecordingType> = listOf\\(\\s*CHAT_LINES_TEXT,\\s*KANBAN_CARD,\\s*PRICE\\s*\\)").containsMatchIn(src))
    }

    @Test
    fun stringFormatsMapToDateTypesAndEnumRefsToTheirClass() {
        val a = api("ProjectStatus" to enumSchema("active"))
        assertEquals("Instant", a.stringFormatType(buildJsonObject { put("type", "string"); put("format", "date-time") }))
        assertEquals("CalendarDate", a.stringFormatType(buildJsonObject { put("type", "string"); put("format", "date") }))
        assertEquals("FlexibleTime", a.stringFormatType(buildJsonObject { put("type", "string"); put("x-basecamp-date-or-date-time", true) }))
        assertEquals("ProjectStatus", a.schemaToKotlinType(buildJsonObject { put("\$ref", "#/components/schemas/ProjectStatus") }))
    }

    @Test
    fun aModelWithDatesImportsTheSdkCalendarDateAndTheStdlibInstant() {
        val a = api("Dated" to buildJsonObject {
            put("type", "object")
            putJsonArray("required") { add("on") }
            putJsonObject("properties") {
                putJsonObject("on") { put("type", "string"); put("format", "date") }
                putJsonObject("at") { put("type", "string"); put("format", "date-time") }
            }
        })
        val src = ModelEmitter(a).generateModel("Dated", "Dated")!!
        assertTrue("import com.basecamp.sdk.CalendarDate" in src, src)
        assertTrue("import kotlin.time.Instant" in src, src)
        // Instants decode through the SDK's serializer, which fails as a
        // SerializationException rather than the stdlib's IllegalArgumentException.
        assertTrue(src.startsWith("@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)\n"), src)
        assertTrue("val on: CalendarDate," in src, src)
        assertTrue("val at: Instant? = null" in src, src)
        // No date library beyond the stdlib (SPEC.md §10).
        assertTrue("kotlinx.datetime" !in src, src)
    }
}
