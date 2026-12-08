package com.basecamp.sdk.conformance

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import java.nio.file.Files
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * A missing snapshot fails its own test; the rest still replay.
 *
 * A capture that never wrote some tests' snapshots (two live tests timed out
 * in a local-bc3 run) used to refuse the whole replay at the coverage gate, so
 * no runner decoded the snapshots it did have. replay-testdata holds synthetic
 * snapshots for only those two operations, so every other live test here is
 * missing: both halves at once.
 */
class MissingSnapshotTest {
    // Gradle runs tests with workingDir = kotlin/ (see ReplayDecodersTest).
    private val testdata = File("../conformance/runner/replay-testdata/bc5/wire")
    private val liveFixture = File("../conformance/tests/live-my-surface.json")
    private val openapi = File("../openapi.json")

    @Test
    fun missingSnapshotsFailOnlyTheirOwnTests() {
        val snapshots = testdata.listFiles { f -> f.extension == "json" }?.sortedBy { it.name }.orEmpty()
        assertTrue(snapshots.isNotEmpty(), "replay-testdata holds no snapshots")

        val dir = Files.createTempDirectory("replay-missing").toFile()
        try {
            val wire = File(dir, "bc5/wire").apply { mkdirs() }
            snapshots.forEach { it.copyTo(File(wire, it.name)) }

            val runner = ReplayRunner(dir.toPath(), "bc5", liveFixture.toPath(), openapi.toPath())
            assertEquals(1, runner.run())

            for (f in snapshots) {
                val out = File(dir, "bc5/decode/kotlin/${f.name}")
                assertTrue(out.exists(), "no decode result for ${f.name}")
                val pages = Json.parseToJsonElement(out.readText()).jsonObject["pages"]!!.jsonArray
                assertTrue(pages.isNotEmpty(), "${f.name} decoded no pages")
                for (page in pages) {
                    val p = page.jsonObject
                    assertTrue(p["decoded"]!!.jsonPrimitive.boolean, "${f.name}: ${p["decode_error"]}")
                    assertEquals(0, p["missing_required"]!!.jsonArray.size, f.name)
                }
            }
        } finally {
            dir.deleteRecursively()
        }
    }
}
