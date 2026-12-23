package com.basecamp.sdk.generator

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/** The spec's descriptions reach the generated types as KDoc. */
class SpecDocCommentTest {

    private val spec =
        Json { ignoreUnknownKeys = true }.parseToJsonElement(File("../../openapi.json").readText()) as JsonObject

    private fun emit(schema: String): String =
        ModelEmitter(OpenApiParser(spec)).generateModel(schema, schema)!!

    @Test
    fun aDescribedPropertyCarriesItsDescription() {
        assertTrue("The first 100 subtasks, embedded read-only" in emit("Todo"))
    }

    @Test
    fun systemLabelSaysWhatAWordIdBecomes() {
        val beforeIt = emit("Person").substringBefore("val systemLabel").substringAfterLast("/**").replace(Regex("""[\s*]+"""), " ")
        assertTrue("[id] is 0 and this holds the word." in beforeIt, beforeIt)
    }

    @Test
    fun aDeprecatedPropertyKeepsOnlyItsAnnotation() {
        val lines = specDocLines(buildJsonObject {
            put("description", "Use the other one")
            put("deprecated", true)
        })
        assertEquals(emptyList(), lines)
    }

    @Test
    fun aDescriptionCannotEndOrNestTheComment() {
        val doc = kdoc(specDocLines("ends */ here, opens /* there\n@param is prose"))
        assertEquals(1, Regex("""/\*""").findAll(doc).count(), doc)
        assertEquals(1, Regex("""\*/""").findAll(doc).count(), doc)
        assertTrue(doc.lines().none { it.trim().startsWith("* @") }, doc)
    }

    @Test
    fun aSummaryIsTheFirstLineOrTheSentenceThatWrapsPastIt() {
        assertEquals("Get a door by id", summaryLine("Get a door by id\nA hidden one is a 404."))
        assertEquals("Get it (returns 204). Once.", summaryLine("Get it (returns 204). Once.\nmore"))
        assertEquals("Bookmark a readable, by its sgid.", summaryLine("Bookmark a readable, by\nits sgid. Idempotent."))
        assertEquals("The same report as GetUpcomingSchedule", summaryLine("The same report as\nGetUpcomingSchedule\n\nMore."))
    }
}
