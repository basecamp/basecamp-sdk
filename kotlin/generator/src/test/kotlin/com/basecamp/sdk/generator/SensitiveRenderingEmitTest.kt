package com.basecamp.sdk.generator

import java.io.File
import kotlin.test.Test
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/**
 * SPEC.md §9 "Bearer Members Render Redacted": every model in openapi.json
 * with a member whose x-basecamp-sensitive says bearer gets a toString that
 * renders each such member as [REDACTED]. Read from the real spec, so a member
 * marked tomorrow is held to it too.
 */
class SensitiveRenderingEmitTest {

    private val spec =
        Json { ignoreUnknownKeys = true }.parseToJsonElement(File("../../openapi.json").readText()) as JsonObject
    private val api = OpenApiParser(spec)

    @Test
    fun everyModelWithARedactedMemberRendersItRedacted() {
        val schemas = spec["components"]!!.jsonObject["schemas"]!!.jsonObject
        val redacted = schemas.mapValues { (_, schema) ->
            schema.jsonObject["properties"]?.jsonObject.orEmpty()
                // Read the flag here, not through the generator's isRedactedMember,
                // so a regression in that reader cannot remove its own expectation.
                .filterValues { it.jsonObject["x-basecamp-sensitive"]?.jsonObject?.get("bearer")?.toString() == "true" }.keys
        }.filterValues { it.isNotEmpty() }
        assertTrue("Device" in redacted, "openapi.json marks no Device member bearer; the reader is broken")

        var models = 0
        for ((name, members) in redacted) {
            if (name.endsWith("RequestContent")) continue // a request body; TypeEmitter, held by SensitiveRenderingTest
            val src = ModelEmitter(api).generateModel(name, name) ?: error("$name: no model emitted")
            assertTrue("override fun toString()" in src, "$name: no redacting toString")
            for (member in members) {
                val camel = member.snakeToCamelCase()
                assertTrue(
                    Regex("""\b$camel=\$\{if \($camel\.is(NullOr)?Empty\(\)\) $camel else "\[REDACTED]"}""").containsMatchIn(src),
                    "$name.$member does not render redacted:\n$src",
                )
            }
            models++
        }
        assertTrue(models >= 2, "only $models models checked")
    }

    @Test
    fun aModelWithOnlyNonBearerSensitiveMembersKeepsTheDataClassToString() {
        // Person's name and email are sensitive pii with redact, not bearer.
        val src = ModelEmitter(api).generateModel("Person", "Person")!!
        assertTrue("toString" !in src)
    }
}
