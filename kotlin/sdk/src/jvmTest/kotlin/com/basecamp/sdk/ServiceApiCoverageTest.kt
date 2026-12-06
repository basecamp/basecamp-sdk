package com.basecamp.sdk

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.test.fail

/**
 * Every member of a generated `<Name>Api` interface has a throwing body, so a
 * generated service that omitted one would compile and throw
 * NotImplementedError in production instead of making the request.
 * `override` catches a drifted signature, not an omitted one; this holds the
 * roster: each interface member must be overridden on its service class.
 *
 * The other direction holds too: every public method on a service class is
 * an override of an interface member, so a caller holding the interface type
 * reaches all of it and a fake can answer all of it. A sibling the class gains
 * (a page or link sibling, an upload overload) that the interface emitter does
 * not learn about fails here by name.
 *
 * The scan reads the emitter's one member shape. Any declaration in the
 * interface outside that shape fails the test rather than being skipped, so a
 * change to the emitter's output has to come back here.
 */
class ServiceApiCoverageTest {
    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    private val member = Regex("""^    suspend fun (\w+)\((.*)\): (.+) =$""")
    private val declaration = Regex("""^\s*(?:[a-z]+\s+)*(?:fun|val|var)\s""")
    private val classFunction = Regex("""^    ((?:[a-z]+ )*)fun (\w+)\(.*""")
    private val preparedSibling = Regex("""prepare[A-Z]\w*""")

    @Test
    fun everyInterfaceMemberIsOverriddenOnItsService() {
        val dir = File(repoRoot(), "kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/generated/services")
        val files = dir.listFiles { f -> f.extension == "kt" && f.name != "Types.kt" }.orEmpty()
        assertTrue(files.size > 50, "expected the generated services under ${dir.absolutePath}")

        var checked = 0
        var classMethods = 0
        var byLink = 0
        for (file in files) {
            val lines = file.readLines()
            val start = lines.indexOfFirst { Regex("""^interface \w+Api \{$""").matches(it) }
            assertTrue(start >= 0, "${file.name}: no generated Api interface")
            val api = Regex("""^interface (\w+Api) \{$""").find(lines[start])!!.groupValues[1]
            val end = (start until lines.size).first { lines[it] == "}" }
            val classText = lines.drop(end + 1).joinToString("\n")
            val header = Regex("""^(open )?class \w+Service\(client: AccountClient\) : BaseService\(client\), (\w+Api) \{$""", RegexOption.MULTILINE)
                .find(classText) ?: fail("${file.name}: service does not implement an Api")
            assertEquals(api, header.groupValues[2], "${file.name}: service implements the wrong Api")
            val modifier = if (header.groupValues[1].isNotEmpty()) "final override" else "override"

            for (line in lines.subList(start + 1, end)) {
                if (!declaration.containsMatchIn(line)) continue
                val m = member.matchEntire(line)
                    ?: fail("${file.name}: interface declaration outside the generated shape: $line")
                val (name, params, returnType) = m.destructured
                // The interface declares the defaults; an override restates none.
                val stripped = params.replace(" = null", "").replace(" = RequestOptions.Default", "")
                val expected = "\n    $modifier suspend fun $name($stripped): $returnType"
                assertTrue(classText.contains(expected), "${file.name}: missing \"${expected.trim()}\"")
                checked++
            }

            // Class -> interface: a public method that is not an override is
            // not on the interface. `override` itself makes the compiler hold
            // the signature to a member, so the modifier is the whole check.
            val classBody = classText.substring(header.range.last + 1).substringBefore("\n}\n")
            for (line in classBody.lines()) {
                val fn = classFunction.matchEntire(line) ?: continue
                val (modifiers, name) = fn.destructured
                if (Regex("""\b(private|internal|protected)\b""").containsMatchIn(modifiers)) continue
                // A generated prepare<Method> sibling (SPEC §13 "Prepared Requests") is
                // deliberately off the interface: it sends nothing, so there is no wire
                // call to fake, and only the SDK builds the PreparedRequest it returns.
                if (preparedSibling.matches(name)) continue
                assertEquals(
                    "$modifier ", modifiers.substringBefore("suspend ").substringBefore("fun "),
                    "${file.name}: public method $name is not an override of $api",
                )
                classMethods++
                if (name.endsWith("ByLink")) byLink++
            }
        }
        // 303 operations, their 63 page siblings, and the PaginationOptions
        // compatibility overloads.
        assertTrue(checked >= 366, "checked only $checked members")
        assertTrue(classMethods >= checked, "checked only $classMethods class methods against $checked members")
        assertTrue(byLink > 0, "no link sibling checked")
    }
}
