package com.basecamp.sdk.generator

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue
import kotlinx.serialization.json.*

/** The generator's open-enum collapse meets the shared contract (SPEC.md §10, Open Enums). */
class OpenEnumCollapseTest {

    private val contract: JsonObject = run {
        var dir: File? = File("").absoluteFile
        while (dir != null && !File(dir, "openapi-consumers/open-enum-collapse.json").exists()) dir = dir.parentFile
        requireNotNull(dir) { "openapi-consumers/open-enum-collapse.json not found above the working directory" }
        Json.parseToJsonElement(File(dir, "openapi-consumers/open-enum-collapse.json").readText()).jsonObject
    }

    @Test
    fun readsTheAnyOfWrapperBackAsOneEnumKeyOrderIncluded() {
        val out = collapseOpenEnums(contract.getValue("wrapped").jsonObject)
        assertEquals(contract.getValue("collapsed").toString(), out.toString())
    }

    @Test
    fun leavesTheCollapsedFormAsItIs() {
        val collapsed = contract.getValue("collapsed").jsonObject
        assertEquals(collapsed.toString(), collapseOpenEnums(collapsed).toString())
    }

    @Test
    fun refusesAMalformedWrapper() {
        val refused = contract.getValue("refused").jsonArray
        assertTrue(refused.isNotEmpty())
        for (entry in refused) {
            val e = assertFailsWith<IllegalArgumentException>(entry.jsonObject.getValue("why").jsonPrimitive.content) {
                collapseOpenEnum("Bad", entry.jsonObject.getValue("schema"))
            }
            assertTrue(e.message!!.contains("Bad"))
        }
    }
}
