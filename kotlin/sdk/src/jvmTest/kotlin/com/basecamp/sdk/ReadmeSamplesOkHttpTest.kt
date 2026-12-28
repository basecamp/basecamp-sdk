package com.basecamp.sdk

import com.basecamp.sdk.testing.ExecutorConformance
import okhttp3.Cache
import okhttp3.OkHttpClient
import org.jetbrains.kotlin.cli.common.arguments.K2JVMCompilerArguments
import org.jetbrains.kotlin.cli.common.messages.CompilerMessageSeverity
import org.jetbrains.kotlin.cli.common.messages.CompilerMessageSourceLocation
import org.jetbrains.kotlin.cli.common.messages.MessageCollector
import org.jetbrains.kotlin.cli.jvm.K2JVMCompiler
import org.jetbrains.kotlin.config.Services
import java.io.File
import java.net.URLClassLoader
import kotlin.io.path.createTempDirectory
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Compiles every `kotlin` sample in the root README and kotlin/README.md, so
 * one that stops compiling fails here and not in an app. What a sample does
 * when run is not checked, but for the OkHttp executor an app is likeliest to
 * copy: that one also runs through [ExecutorConformance].
 *
 * A sample with a `fun main` is a whole program and gets only its own imports.
 * Any other is taken as lines inside an app: it compiles in a suspend
 * function, with the imports below and the app's own names from
 * resources/readme/App.kt. A sample that can't compile alone says why in a
 * comment on the line above it: `<!-- not compiled: … -->`.
 *
 * Run by jvmTestOkHttp (sdk/build.gradle.kts): the samples use OkHttp.
 */
class ReadmeSamplesOkHttpTest {

    private val root = File("../..").canonicalFile

    @Test
    fun readmeSamplesCompile() {
        val samples = listOf("README.md", "kotlin/README.md").flatMap { path ->
            samples(path, File(root, path).readText()).also { assertTrue(it.isNotEmpty(), "no Kotlin samples in $path") }
        }
        val app = File(root, "kotlin/sdk/src/jvmTest/resources/readme/App.kt")
        assertEquals(emptyList(), compile(samples, app) { classes -> assertExecutorSamplePasses(classes) })
    }

    private fun assertExecutorSamplePasses(classes: File) {
        val name = classes.walk().single { it.name.endsWith("\$OkHttpExecutor.class") }
            .relativeTo(classes).path.removeSuffix(".class").replace(File.separatorChar, '.')
        URLClassLoader(arrayOf(classes.toURI().toURL()), javaClass.classLoader).use { loader ->
            val tokens = loader.loadClass("readme.AppKt").getMethod("getTokens").invoke(null)
            val newExecutor = loader.loadClass(name).constructors.single()
            val ok = OkHttpClient.Builder().cache(Cache(File(classes, "http-cache"), 10L * 1024 * 1024)).build()
            val report = ExecutorConformance.check { newExecutor.newInstance(ok, tokens) as RequestExecutor }
            assertTrue(report.passed, "kotlin/README.md's OkHttpExecutor:\n$report")
        }
    }

    @Test
    fun aBrokenSampleIsReportedAtItsLine() {
        val readme = """
            |<!-- not compiled: a fragment -->
            |```kotlin
            |nonsense(
            |```
            |```kotlin
            |val fine = 1
            |val broken: String = fine
            |```
            |```kotlin
            |import kotlinx.serialization.Serializable
            |@Serializable
            |class NotSerializable(val thread: Thread)
            |```
        """.trimMargin()
        val errors = compile(samples("X.md", readme), app = null)
        assertEquals(listOf("X.md:7", "X.md:12"), errors.map { it.substringBefore(": ") }, "$errors")
    }

    private class Sample(val path: String, val line: Int, val source: String)

    private fun samples(path: String, text: String): List<Sample> {
        val lines = text.lines()
        return lines.indices.filter { lines[it].trim() == "```kotlin" }
            .filterNot { it > 0 && lines[it - 1].trim().startsWith("<!-- not compiled:") }
            .map { fence ->
                val body = lines.drop(fence + 1).takeWhile { it.trim() != "```" }
                Sample(path, fence + 1, source("readme.${path.replace(Regex("\\W"), "_")}.line${fence + 1}", fence, body))
            }
    }

    /** The sample as a file whose line numbers are the README's. */
    private fun source(packageName: String, fence: Int, body: List<String>): String {
        val (ownImports, code) = body.partition { it.startsWith("import ") }
        val program = code.any { it.startsWith("suspend fun main") || it.startsWith("fun main") }
        // An `object` can't be declared inside a function.
        val topLevel = program || code.any { it.startsWith("object ") }
        val imports = if (program) ownImports else ownImports + DEFAULT_IMPORTS
        val header = (listOf("package $packageName") + imports).joinToString("; ")
        // An import's own line stays, blank, so the lines after it keep their numbers.
        val kept = body.map { if (it in ownImports) "" else it }
        return buildString {
            append(header)
            repeat(fence) { append('\n') }
            append(if (topLevel) "\n" else "suspend fun sample() {\n")
            kept.forEach { append(it).append('\n') }
            if (!topLevel) append("}\n")
        }
    }

    /** The errors, or, when there are none, what [use] makes of the compiled classes. */
    private fun compile(samples: List<Sample>, app: File?, use: (File) -> Unit = {}): List<String> {
        val dir = createTempDirectory("readme-samples").toFile()
        try {
            val files = samples.associateBy { sample ->
                File(dir, "${sample.path.replace('/', '_')}.${sample.line}.kt").apply { writeText(sample.source) }.path
            }
            val classes = File(dir, "classes")
            val errors = mutableListOf<String>()
            val collector = object : MessageCollector {
                override fun clear() = Unit
                override fun hasErrors() = errors.isNotEmpty()
                override fun report(severity: CompilerMessageSeverity, message: String, location: CompilerMessageSourceLocation?) {
                    if (severity.isError) errors += "${files[location?.path]?.path ?: location?.path}:${location?.line}: $message"
                }
            }
            val args = K2JVMCompilerArguments().apply {
                freeArgs = files.keys.toList() + listOfNotNull(app?.path)
                classpath = System.getProperty("java.class.path")
                pluginClasspaths = classpath!!.split(File.pathSeparator)
                    .filter { File(it).name.startsWith("kotlin-serialization-compiler-plugin") }.toTypedArray()
                destination = classes.path
                noStdlib = true
                noReflect = true
            }
            K2JVMCompiler().exec(collector, Services.EMPTY, args)
            if (errors.isEmpty()) use(classes)
            return errors
        } finally {
            dir.deleteRecursively()
        }
    }

    private companion object {
        val DEFAULT_IMPORTS = listOf(
            "com.basecamp.sdk.*", "com.basecamp.sdk.generated.*", "com.basecamp.sdk.generated.models.*",
            "com.basecamp.sdk.generated.services.*", "com.basecamp.sdk.oauth.*", "com.basecamp.sdk.testing.*",
            "com.basecamp.sdk.webhooks.*",
            "io.ktor.client.*", "io.ktor.client.engine.okhttp.*", "io.ktor.client.plugins.*",
            "io.ktor.client.plugins.api.*", "io.ktor.client.plugins.auth.*", "io.ktor.client.plugins.auth.providers.*",
            "io.ktor.client.plugins.cache.*", "io.ktor.client.plugins.cache.storage.*",
            "io.ktor.client.request.*", "io.ktor.client.statement.*", "io.ktor.http.*", "io.ktor.http.content.*",
            "io.ktor.util.*", "io.ktor.utils.io.*",
            "okhttp3.Cache", "okhttp3.CacheControl", "okhttp3.Interceptor", "okhttp3.OkHttpClient", "okhttp3.Request",
            "okhttp3.Response", "okhttp3.MediaType.Companion.toMediaType", "okio.BufferedSink",
            "kotlinx.coroutines.*", "java.io.IOException", "java.net.SocketTimeoutException", "kotlin.test.assertTrue",
            "kotlin.time.Duration.Companion.minutes",
            "readme.*",
        ).map { "import $it" }
    }
}
