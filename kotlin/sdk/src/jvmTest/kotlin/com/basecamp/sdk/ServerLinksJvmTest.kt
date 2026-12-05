package com.basecamp.sdk

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.jetbrains.kotlin.cli.common.ExitCode
import org.jetbrains.kotlin.cli.common.arguments.K2JVMCompilerArguments
import org.jetbrains.kotlin.cli.common.messages.CompilerMessageSeverity
import org.jetbrains.kotlin.cli.common.messages.CompilerMessageSourceLocation
import org.jetbrains.kotlin.cli.common.messages.MessageCollector
import org.jetbrains.kotlin.cli.jvm.K2JVMCompiler
import org.jetbrains.kotlin.config.Services
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * SPEC.md §24 on the JVM: the static half of the link contract.
 *
 * - A link of one kind does not compile where another is expected, and neither
 *   does a bare String: checked by compiling snippets with the embedded
 *   compiler against the built SDK (the DeprecationDiagnosticsTest harness),
 *   asserting the type-mismatch diagnostic itself, since warnings are errors too.
 * - Every `x-basecamp-link` member in openapi.json has its typed accessor on the
 *   compiled model, so the inventory cannot drift from the spec.
 */
class ServerLinksJvmTest {

    private companion object {
        /** Schemas whose Kotlin model has another name (Config.kt TYPE_ALIASES). */
        val MODEL_RENAMES = mapOf("QuestionAnswer" to "Answer")

        /** Schemas carrying links that the Kotlin SDK does not model at all (their operations return JsonElement). */
        val UNMODELED = setOf(
            "CloudFile", "Gauge", "GaugeNeedle", "GoogleDocument",
            "NavigationPingRecent", "NavigationPingUnread",
        )
    }

    private data class CompileResult(val exitCode: ExitCode, val messages: List<String>)

    private fun compile(source: String): CompileResult {
        val tmpDir = File.createTempFile("links-fixture", "").apply {
            delete()
            mkdirs()
        }
        try {
            val srcFile = File(tmpDir, "Fixture.kt").apply { writeText(source) }
            val outDir = File(tmpDir, "out").apply { mkdirs() }
            val messages = mutableListOf<String>()
            val collector = object : MessageCollector {
                private var errors = false
                override fun clear() { errors = false }
                override fun hasErrors() = errors
                override fun report(severity: CompilerMessageSeverity, message: String, location: CompilerMessageSourceLocation?) {
                    if (severity.isError) errors = true
                    messages += "$severity: $message"
                }
            }
            val args = K2JVMCompilerArguments().apply {
                freeArgs = listOf(srcFile.absolutePath)
                classpath = System.getProperty("java.class.path")
                destination = outDir.absolutePath
                allWarningsAsErrors = true
                noStdlib = true
                noReflect = true
            }
            return CompileResult(K2JVMCompiler().exec(collector, Services.EMPTY, args), messages)
        } finally {
            tmpDir.deleteRecursively()
        }
    }

    private fun probe(argument: String) = compile(
        """
        import com.basecamp.sdk.AccountClient
        import com.basecamp.sdk.generated.bookmarks
        import com.basecamp.sdk.generated.models.*
        suspend fun probe(account: AccountClient) {
            account.bookmarks.deleteBookmarkByLink($argument)
        }
        """.trimIndent(),
    )

    private fun assertTypeMismatch(result: CompileResult) {
        val text = result.messages.joinToString("\n")
        assertEquals(ExitCode.COMPILATION_ERROR, result.exitCode, text)
        assertTrue(
            result.messages.any { it.startsWith("ERROR") && it.contains("mismatch", ignoreCase = true) && it.contains("BookmarkLink") },
            "expected a type mismatch naming BookmarkLink, got:\n$text",
        )
    }

    @Test
    fun theRightKindCompiles() {
        val result = probe("BookmarkLink(\"https://3.basecampapi.com/999/my/bookmarks/x.json\")")
        assertEquals(ExitCode.OK, result.exitCode, result.messages.joinToString("\n"))
    }

    @Test
    fun anotherKindDoesNotCompile() = assertTypeMismatch(probe("UnreadLink(\"https://3.basecampapi.com/999/my/unreads/x.json\")"))

    @Test
    fun aBareStringDoesNotCompile() = assertTypeMismatch(probe("\"https://3.basecampapi.com/999/my/bookmarks/x.json\""))

    @Test
    fun anExplicitConversionCompiles() {
        val result = probe("BookmarkLink(UnreadLink(\"https://3.basecampapi.com/999/my/unreads/x.json\").url)")
        assertEquals(ExitCode.OK, result.exitCode, result.messages.joinToString("\n"))
    }

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    @Test
    fun everyLinkMemberHasItsTypedAccessor() {
        val schemas = Json.parseToJsonElement(File(repoRoot(), "openapi.json").readText())
            .jsonObject["components"]!!.jsonObject["schemas"]!!.jsonObject
        val members = schemas.flatMap { (schema, value) ->
            ((value as? JsonObject)?.get("properties") as? JsonObject).orEmpty().mapNotNull { (prop, p) ->
                val kind = ((p as? JsonObject)?.get("x-basecamp-link") as? JsonObject)?.get("kind")?.jsonPrimitive?.content
                kind?.let { Triple(schema, prop, it) }
            }
        }
        assertTrue(members.size > 50, "expected the link inventory, found ${members.size}")
        fun modelClass(schema: String) =
            runCatching { Class.forName("com.basecamp.sdk.generated.models.${MODEL_RENAMES[schema] ?: schema}") }.getOrNull()
        // The unmodeled list may only shrink: a schema on it that gains a model
        // fails here until it is taken off, and then its accessor is checked.
        assertEquals(emptyList(), UNMODELED.filter { modelClass(it) != null }, "now modeled; remove from UNMODELED")
        val missing = members.filter { it.first !in UNMODELED }.filterNot { (schema, _, kind) ->
            val cls = modelClass(schema)
            // A value-class-typed getter is name-mangled on the JVM (getBookmarkLink-<hash>).
            cls != null && cls.methods.any { it.name == "get${kind}Link" || it.name.startsWith("get${kind}Link-") }
        }
        assertEquals(emptyList(), missing.map { "${it.first}.${it.second} (${it.third})" })
    }
}
