package com.basecamp.sdk

import java.io.File
import kotlin.test.Test
import kotlin.test.assertTrue

/**
 * Every member of a generated `<Name>Api` interface has a throwing body, so a
 * generated service that omitted one would compile and throw
 * NotImplementedError in production instead of making the request.
 * `override` catches a drifted signature, not an omitted one; this holds the
 * roster: each interface member must be overridden on its service class.
 */
class ServiceApiCoverageTest {
    private val dir = File("src/commonMain/kotlin/com/basecamp/sdk/generated/services")
    private val member = Regex("""^    suspend fun (\w+)\((.*)\): (.+) =$""")

    @Test
    fun everyInterfaceMemberIsOverriddenOnItsService() {
        val files = dir.listFiles { f -> f.extension == "kt" && f.name != "Types.kt" }.orEmpty()
        assertTrue(files.size > 50, "expected the generated services under ${dir.absolutePath}")

        var checked = 0
        for (file in files) {
            val lines = file.readLines()
            val start = lines.indexOfFirst { Regex("""^interface \w+Api \{$""").matches(it) }
            assertTrue(start >= 0, "${file.name}: no generated Api interface")
            val end = (start until lines.size).first { lines[it] == "}" }
            val classText = lines.drop(end + 1).joinToString("\n")
            assertTrue(Regex("""class \w+Service\(client: AccountClient\) : BaseService\(client\), \w+Api \{""").containsMatchIn(classText),
                "${file.name}: service does not implement its Api")

            for (line in lines.subList(start, end)) {
                val m = member.matchEntire(line) ?: continue
                val (name, params, returnType) = m.destructured
                val expected = "override suspend fun $name(${params.replace(" = null", "")}): $returnType"
                assertTrue(classText.contains(expected), "${file.name}: missing \"$expected\"")
                checked++
            }
        }
        // 303 operations plus the PaginationOptions compatibility overloads.
        assertTrue(checked >= 303, "checked only $checked members")
    }
}
