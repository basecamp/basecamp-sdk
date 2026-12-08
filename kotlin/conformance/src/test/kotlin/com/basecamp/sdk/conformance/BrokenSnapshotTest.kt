package com.basecamp.sdk.conformance

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.io.File
import java.nio.file.Files
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * An absent or failed snapshot fails its own test; the rest still replay.
 *
 * A capture that never wrote some tests' snapshots (two live tests timed out
 * in a local-bc3 run) used to refuse the whole replay at the coverage gate, so
 * no runner decoded the snapshots it did have. The fixture here holds the live
 * tests whose synthetic snapshots replay-testdata carries, plus one broken
 * test: its snapshot absent, or its capture failed before any response
 * (pages: []). The same fixture without it passes, so the failure is its. Each
 * broken kind runs alone, so neither can hide behind the other.
 */
class BrokenSnapshotTest {
    // Gradle runs tests with workingDir = kotlin/ (see ReplayDecodersTest).
    private val testdata = File("../conformance/runner/replay-testdata/bc5/wire")
    private val liveFixture = File("../conformance/tests/live-my-surface.json")
    private val openapi = File("../openapi.json")

    @Test
    fun brokenSnapshotsFailOnlyTheirOwnTests() {
        for ((broken, want) in listOf("absent" to 1, "failed" to 1, "none" to 0)) {
            val dir = Files.createTempDirectory("replay-broken").toFile()
            try {
                val (fixture, present) = replayCase(dir, broken)
                val status = ReplayRunner(dir.toPath(), "bc5", fixture.toPath(), openapi.toPath()).run()
                assertEquals(want, status, "broken=$broken")

                val decode = File(dir, "bc5/decode/kotlin")
                assertEquals(present.sorted(), decode.list().orEmpty().sorted())
                for (name in present) {
                    val pages = Json.parseToJsonElement(File(decode, name).readText()).jsonObject["pages"]!!.jsonArray
                    assertTrue(pages.isNotEmpty(), "$name decoded no pages")
                    for (page in pages) {
                        val p = page.jsonObject
                        assertTrue(p["decoded"]!!.jsonPrimitive.boolean, "$name: ${p["decode_error"]}")
                        assertEquals(0, p["missing_required"]!!.jsonArray.size, name)
                    }
                }
            } finally {
                dir.deleteRecursively()
            }
        }
    }

    private fun replayCase(dir: File, broken: String): Pair<File, List<String>> {
        val wire = File(dir, "bc5/wire").apply { mkdirs() }
        val fixture = mutableListOf<JsonObject>()
        val present = mutableListOf<String>()
        var added = false
        for (el in Json.parseToJsonElement(liveFixture.readText()).jsonArray) {
            val tc = el.jsonObject
            if (tc["mode"]?.jsonPrimitive?.content != "live") continue
            val name = "${safeName(tc["name"]!!.jsonPrimitive.content)}.json"
            val src = File(testdata, name)
            when {
                src.exists() -> {
                    src.copyTo(File(wire, name))
                    present += name
                    fixture += tc
                }
                broken == "absent" && !added -> {
                    added = true // no snapshot written at all
                    fixture += tc
                }
                broken == "failed" && !added -> {
                    added = true
                    val failed = buildJsonObject {
                        put("operation", tc["operation"]!!.jsonPrimitive.content)
                        put("pages", JsonArray(emptyList()))
                        put("pages_count", 0)
                    }
                    File(wire, name).writeText(failed.toString())
                    fixture += tc
                }
            }
        }
        assertEquals(2, present.size)
        assertEquals(broken != "none", added)
        val path = File(dir, "fixture.json")
        path.writeText(JsonArray(fixture).toString())
        return path to present
    }
}
