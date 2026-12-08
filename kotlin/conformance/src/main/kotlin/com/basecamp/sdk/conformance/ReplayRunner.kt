package com.basecamp.sdk.conformance

import com.basecamp.sdk.generated.models.BucketCardsGroup
import com.basecamp.sdk.generated.models.BucketTodosGroup
import com.basecamp.sdk.generated.models.Calendar
import com.basecamp.sdk.generated.models.Card
import com.basecamp.sdk.generated.models.EverythingFile
import com.basecamp.sdk.generated.models.GetMyAssignmentsResponseContent
import com.basecamp.sdk.generated.models.GetMyNotificationsResponseContent
import com.basecamp.sdk.generated.models.MyAssignment
import com.basecamp.sdk.generated.models.Notification
import com.basecamp.sdk.generated.models.Person
import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.models.Recording
import com.basecamp.sdk.generated.models.SearchResult
import com.basecamp.sdk.generated.models.TimelineEvent
import com.basecamp.sdk.generated.models.Todo
import com.basecamp.sdk.generated.models.Todolist
import com.basecamp.sdk.generated.models.Todoset
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import java.io.IOException
import java.nio.file.Path
import java.nio.file.Paths
import kotlin.system.exitProcess

/**
 * Wire-replay runner for the Kotlin SDK conformance suite.
 *
 * Reads canonical wire snapshots written by the TS live runner (see
 * `conformance/runner/typescript/live-runner.test.ts`), decodes each page
 * through the Kotlin SDK's deserialization boundary, walks the raw JSON for
 * required-field and extras detection, and persists per-test decode-result
 * snapshots at `<WIRE_REPLAY_DIR>/<BACKEND>/decode/kotlin/<safe>.json`.
 *
 * Mode-gate: invoked only when `WIRE_REPLAY_DIR` is set (Makefile target
 * `conformance-kotlin-replay`). The existing mock runner (`Main.kt`) handles
 * the unset case and is unaffected by anything in this file.
 *
 * Decode boundary
 * ---------------
 * Every decoder routes through the typed model the generated service method
 * decodes into at runtime (`Project`, `Person`, `Todo`, `MyAssignment`, the
 * `GetMyAssignmentsResponseContent` and `GetMyNotificationsResponseContent`
 * envelopes, and so on). No Kotlin operation returns a bare `JsonElement` any
 * more: the generator refuses one.
 *
 * The `Json` instance below intentionally mirrors mock-mode (`ignoreUnknownKeys
 * = true`, `coerceInputValues = false`) — additive BC5 fields must NOT decode
 * as errors here. This is a forward-compat canary, not a strictness audit.
 * Type mismatches and missing required (non-nullable) fields still throw and
 * surface as `decode_error`. Extras detection comes from the schema walker on
 * the parsed `JsonElement`, not from the decoder.
 */
private val replayJson = Json {
    ignoreUnknownKeys = true
    coerceInputValues = false
    isLenient = false
}

/** Walker uses an unconfigured Json — only parses the body for tree access. */
private val parserJson = Json

const val REPLAY_SCHEMA_VERSION = 1

/**
 * Decoders per operation. Each takes the raw bodyText for one page and
 * either completes normally (decode succeeded) or throws (decode failed).
 *
 * Every list-shaped entry mirrors the generated service exactly: those
 * methods end in `json.decodeFromString<List<T>>(body)` per page (see
 * `generated/services/everything.kt` and friends), so the replay decoder is
 * `ListSerializer(T.serializer())` — decoding a page as the bare element type
 * would test something the SDK never does.
 *
 * Must cover every live operation in conformance/tests/live-my-surface.json.
 * coverageGate() enforces that at replay time, but replay only runs during a
 * live canary — which skips whenever the canary secrets are unset, so this map
 * silently lost twenty operations for the length of #553. The static guard
 * scripts/check-replay-decoder-parity now compares it against the fixture on
 * every `make check` and CI run.
 */
internal val decoders: Map<String, (String) -> Unit> = mapOf(
    "ListProjects" to { bt -> replayJson.decodeFromString(ListSerializer(Project.serializer()), bt) },
    "ListRecentProjects" to { bt -> replayJson.decodeFromString(ListSerializer(Project.serializer()), bt) },
    "GetProject" to { bt -> replayJson.decodeFromString(Project.serializer(), bt) },
    "GetMyAssignments" to { bt -> replayJson.decodeFromString(GetMyAssignmentsResponseContent.serializer(), bt) },
    "GetMyCompletedAssignments" to { bt -> replayJson.decodeFromString(ListSerializer(MyAssignment.serializer()), bt) },
    "GetMyDueAssignments" to { bt -> replayJson.decodeFromString(ListSerializer(MyAssignment.serializer()), bt) },
    "GetMyNotifications" to { bt -> replayJson.decodeFromString(GetMyNotificationsResponseContent.serializer(), bt) },
    "GetMyProfile" to { bt -> replayJson.decodeFromString(Person.serializer(), bt) },
    "GetTodoset" to { bt -> replayJson.decodeFromString(Todoset.serializer(), bt) },
    "ListTodolists" to { bt -> replayJson.decodeFromString(ListSerializer(Todolist.serializer()), bt) },
    "ListTodos" to { bt -> replayJson.decodeFromString(ListSerializer(Todo.serializer()), bt) },
    "GetCalendar" to { bt -> replayJson.decodeFromString(Calendar.serializer(), bt) },
    "GetProgressReport" to { bt -> replayJson.decodeFromString(ListSerializer(TimelineEvent.serializer()), bt) },
    "GetBubbleUps" to { bt -> replayJson.decodeFromString(ListSerializer(Notification.serializer()), bt) },
    "ListRecordings" to { bt -> replayJson.decodeFromString(ListSerializer(Recording.serializer()), bt) },
    "Search" to { bt -> replayJson.decodeFromString(ListSerializer(SearchResult.serializer()), bt) },
    // The sixteen Everything aggregates.
    "GetEverythingMessages" to { bt -> replayJson.decodeFromString(ListSerializer(Recording.serializer()), bt) },
    "GetEverythingComments" to { bt -> replayJson.decodeFromString(ListSerializer(Recording.serializer()), bt) },
    "GetEverythingCheckins" to { bt -> replayJson.decodeFromString(ListSerializer(Recording.serializer()), bt) },
    "GetEverythingFiles" to { bt -> replayJson.decodeFromString(ListSerializer(EverythingFile.serializer()), bt) },
    "GetEverythingForwards" to { bt -> replayJson.decodeFromString(ListSerializer(Recording.serializer()), bt) },
    "GetEverythingOpenTodos" to { bt -> replayJson.decodeFromString(ListSerializer(BucketTodosGroup.serializer()), bt) },
    "GetEverythingCompletedTodos" to { bt -> replayJson.decodeFromString(ListSerializer(BucketTodosGroup.serializer()), bt) },
    "GetEverythingOverdueTodos" to { bt -> replayJson.decodeFromString(ListSerializer(Todo.serializer()), bt) },
    "GetEverythingUnassignedTodos" to { bt -> replayJson.decodeFromString(ListSerializer(BucketTodosGroup.serializer()), bt) },
    "GetEverythingNoDueDateTodos" to { bt -> replayJson.decodeFromString(ListSerializer(BucketTodosGroup.serializer()), bt) },
    "GetEverythingOpenCards" to { bt -> replayJson.decodeFromString(ListSerializer(BucketCardsGroup.serializer()), bt) },
    "GetEverythingCompletedCards" to { bt -> replayJson.decodeFromString(ListSerializer(BucketCardsGroup.serializer()), bt) },
    "GetEverythingOverdueCards" to { bt -> replayJson.decodeFromString(ListSerializer(Card.serializer()), bt) },
    "GetEverythingUnassignedCards" to { bt -> replayJson.decodeFromString(ListSerializer(BucketCardsGroup.serializer()), bt) },
    "GetEverythingNoDueDateCards" to { bt -> replayJson.decodeFromString(ListSerializer(BucketCardsGroup.serializer()), bt) },
    "GetEverythingNotNowCards" to { bt -> replayJson.decodeFromString(ListSerializer(BucketCardsGroup.serializer()), bt) },
)

private val safeNameRegex = Regex("[^a-z0-9_-]+", RegexOption.IGNORE_CASE)
internal fun safeName(s: String): String = safeNameRegex.replace(s, "_")

@Serializable
data class ReplayPageResult(
    val decoded: Boolean,
    val decode_error: String?,
    val missing_required: List<String>,
    val extras_seen: List<String>,
)

@Serializable
data class ReplayResult(
    val schema_version: Int,
    val operation: String,
    val pages: List<ReplayPageResult>,
    // Skip marker passthrough (live test skipped before wire capture).
    // Defaults are omitted on encode (encodeDefaults=false), so decoded
    // results stay byte-identical to the pre-skip-marker output schema.
    val skipped: Boolean = false,
    val skip_reason: String? = null,
)

class ReplayRunner(
    private val replayDir: Path,
    private val backend: String,
    fixturePath: Path,
    openapiPath: Path,
) {
    private val walker = SchemaWalker(openapiPath.toString())
    private val fixture: List<JsonObject> = run {
        val all = parserJson.parseToJsonElement(File(fixturePath.toString()).readText()).jsonArray
        all.mapNotNull { el ->
            val obj = el as? JsonObject ?: return@mapNotNull null
            obj.takeIf { it["mode"]?.jsonPrimitive?.contentOrNull == "live" }
        }
    }

    /**
     * Names a live test whose wire snapshot the capture never wrote, or null
     * when the file is there. A deliberately skipped test still leaves a skip
     * marker, so a missing file always means the capture didn't finish it.
     */
    fun missingSnapshot(t: JsonObject): String? {
        val name = t["name"]?.jsonPrimitive?.contentOrNull ?: return null
        val op = t["operation"]?.jsonPrimitive?.contentOrNull ?: return null
        val f = File(replayDir.resolve(backend).resolve("wire").toFile(), "${safeName(name)}.json")
        return if (f.exists()) {
            null
        } else {
            "Snapshot missing for operation $op (test \"$name\"); expected at " +
                "${f.path}. Re-run TS live capture or check skip status."
        }
    }

    fun coverageGate(): List<String> {
        val msgs = mutableListOf<String>()
        val fixtureOps = fixture.mapNotNull { it["operation"]?.jsonPrimitive?.contentOrNull }
            .distinct().sorted()

        // 1. Decoder coverage — every fixture operation must have a decoder.
        val missing = fixtureOps.filterNot { decoders.containsKey(it) }
        if (missing.isNotEmpty()) {
            msgs += "Kotlin replay runner missing decoders for: ${missing.joinToString(", ")}. " +
                "Add to decoders in ReplayRunner.kt."
        }

        // 2. Snapshot completeness is not a gate: a missing snapshot fails its
        //    own test in run(), and the rest still replay (missingSnapshot).
        val wireDir = replayDir.resolve(backend).resolve("wire").toFile()

        // 3. Snapshot recognition — every captured snapshot's operation must
        //    be in the shared fixture (catches TS-side dispatch drift).
        //
        // Sort by name so gate diagnostics are deterministic across
        // filesystems (matches Python/Ruby/Go runners).
        if (wireDir.exists()) {
            wireDir.listFiles { f -> f.extension == "json" }?.sortedBy { it.name }?.forEach { f ->
                val text = try {
                    f.readText()
                } catch (e: IOException) {
                    msgs += "Snapshot ${f.name} could not be read: ${e::class.simpleName}: ${e.message}."
                    return@forEach
                }
                val parsed = try {
                    parserJson.parseToJsonElement(text)
                } catch (e: SerializationException) {
                    msgs += "Snapshot ${f.name} is not valid JSON: ${e.message}."
                    return@forEach
                }
                val snap = parsed as? JsonObject
                if (snap == null) {
                    msgs += "Snapshot ${f.name} top-level JSON is not an object; expected the wire-snapshot envelope."
                    return@forEach
                }
                // Defensive: `.jsonPrimitive` on JsonNull/JsonObject/JsonArray
                // throws, which would crash the gate. Cast first so a malformed
                // `operation` value emits the gate message instead.
                val op = (snap["operation"] as? JsonPrimitive)?.contentOrNull
                if (op == null) {
                    msgs += "Snapshot ${f.name} is missing the top-level `operation` field. " +
                        "Re-run the TS live canary; pre-PR3 snapshots are no longer supported."
                    return@forEach
                }
                if (op !in fixtureOps) {
                    msgs += "Unknown operation \"$op\" in snapshot ${f.name}; TS dispatch " +
                        "table appears to have drifted from live-my-surface.json."
                }
                // A snapshot's envelope (pages, pages_count, the skip marker's
                // shape) is checked per test in run(), by envelopeProblem: a
                // capture that failed before any response persists pages: [],
                // and that fails its own test rather than refusing every other
                // snapshot's replay.
            }
        }
        return msgs
    }

    fun run(): Int {
        val msgs = coverageGate()
        if (msgs.isNotEmpty()) {
            msgs.forEach { System.err.println(it) }
            return 1
        }

        val outDir = replayDir.resolve(backend).resolve("decode").resolve("kotlin").toFile()
        outDir.mkdirs()

        val pretty = Json { prettyPrint = true }
        var failures = 0
        for (t in fixture) {
            val name = t["name"]!!.jsonPrimitive.content
            // A capture that never wrote this test's snapshot (a live test
            // that timed out, say) fails this test only. Refusing the whole
            // replay over it would hide every other snapshot's decode result.
            val missing = missingSnapshot(t)
            if (missing != null) {
                System.err.println(missing)
                failures++
                continue
            }
            val snap = readSnapshot(name)
            val problem = envelopeProblem(snap, "${safeName(name)}.json")
            if (problem != null) {
                System.err.println(problem)
                failures++
                continue
            }
            val result = if (isSkipMarker(snap)) {
                // Nothing to decode; record the skip explicitly so downstream
                // consumers see a marker rather than a missing decode result.
                val reason = (snap["skip_reason"] as? JsonPrimitive)?.contentOrNull ?: ""
                println("skip ${snap["operation"]!!.jsonPrimitive.content}: $reason")
                ReplayResult(
                    schema_version = REPLAY_SCHEMA_VERSION,
                    operation = snap["operation"]!!.jsonPrimitive.content,
                    pages = emptyList(),
                    skipped = true,
                    skip_reason = reason,
                )
            } else {
                decodeSnapshot(snap)
            }
            File(outDir, "${safeName(name)}.json").writeText(
                pretty.encodeToString(ReplayResult.serializer(), result)
            )
            if (result.pages.any { !it.decoded || it.missing_required.isNotEmpty() }) failures++
        }
        return if (failures == 0) 0 else 1
    }

    /**
     * Why a snapshot can't be decoded as captured, or null. Skip markers
     * (written by the TS runner when a live test skips before wire capture)
     * legitimately carry zero pages, but ONLY zero pages. Anything else needs
     * a non-empty `pages` array and a matching `pages_count`, mirroring the
     * Go runner's read-time checks, so decodeSnapshot() never meets a missing
     * `pages` with an opaque NPE.
     */
    private fun envelopeProblem(snap: JsonObject, filename: String): String? {
        val pagesEl = snap["pages"]
        val pagesCount = (snap["pages_count"] as? JsonPrimitive)?.contentOrNull?.toIntOrNull()
        val pages = pagesEl as? JsonArray
        return when {
            isSkipMarker(snap) ->
                if ((pagesEl == null || pages?.isEmpty() == true) && pagesCount == 0) null
                else "Snapshot $filename is marked skipped but carries pages; a skip marker must be empty."
            pages == null || pages.isEmpty() ->
                "Snapshot $filename has no pages; expected at least one wire response."
            pagesCount != pages.size ->
                "Snapshot $filename pages_count (${pagesCount ?: "missing"}) does not match len(pages) (${pages.size})."
            else -> null
        }
    }

    /**
     * True only for a JSON boolean `"skipped": true`. A string `"true"`
     * (or any other type) is NOT a skip marker — the marker is written by
     * our own TS runner, so a wrong-typed field means contract drift and
     * must fall through to the strict non-skipped checks.
     */
    private fun isSkipMarker(snap: JsonObject): Boolean {
        val prim = snap["skipped"] as? JsonPrimitive ?: return false
        return !prim.isString && prim.contentOrNull == "true"
    }

    private fun readSnapshot(testName: String): JsonObject {
        val path = replayDir.resolve(backend).resolve("wire")
            .resolve("${safeName(testName)}.json").toFile()
        return parserJson.parseToJsonElement(path.readText()).jsonObject
    }

    private fun decodeSnapshot(snap: JsonObject): ReplayResult {
        val operation = snap["operation"]!!.jsonPrimitive.content
        val decoder = decoders[operation]!!
        val schema = walker.findResponseSchema(operation)

        val pages = snap["pages"]!!.jsonArray.map { p ->
            val page = p.jsonObject
            // Prefer bodyText (raw); fall back to serializing `body` if
            // absent. Defensive cast mirrors the operation-field handling
            // in coverageGate(): `.jsonPrimitive` throws if the element is
            // JsonNull/JsonObject/JsonArray, which would crash the runner
            // before it can record `decode_error`.
            val bodyText = (page["bodyText"] as? JsonPrimitive)?.contentOrNull
                ?: page["body"]?.let { parserJson.encodeToString(JsonElement.serializer(), it) }
                ?: ""

            var decoded = false
            var decodeError: String? = null
            try {
                decoder(bodyText)
                decoded = true
            } catch (e: Exception) {
                // Catch Exception, not Throwable: fatal JVM errors (OOM,
                // StackOverflow, LinkageError) shouldn't be silently demoted
                // to a decode-failure record.
                decodeError = "${e::class.simpleName}: ${e.message}"
            }

            var missing: List<String> = emptyList()
            var extras: List<String> = emptyList()
            if (schema != null && bodyText.isNotEmpty()) {
                try {
                    val body = parserJson.parseToJsonElement(bodyText)
                    missing = walker.missingRequired(body, schema)
                    extras = walker.extrasSeen(body, schema)
                } catch (_: Exception) {
                    // Body is not parseable JSON; decode_error above already
                    // records the failure. Leave walker output empty.
                }
            }

            ReplayPageResult(decoded, decodeError, missing, extras)
        }
        return ReplayResult(REPLAY_SCHEMA_VERSION, operation, pages)
    }
}

fun main() {
    // Treat empty/blank as missing — Gradle and shells can pass empty strings
    // through, and those would otherwise slip past a `?: null` guard and let
    // the runner read/write relative to CWD or `<dir>/<empty>/...`.
    val replayDir = System.getenv("WIRE_REPLAY_DIR")?.takeUnless { it.isBlank() }
        ?: run { System.err.println("WIRE_REPLAY_DIR is required"); exitProcess(1) }
    val backend = System.getenv("BASECAMP_BACKEND")?.takeUnless { it.isBlank() }
        ?: run { System.err.println("BASECAMP_BACKEND is required"); exitProcess(1) }

    // Resolve repo paths relative to the kotlin/ root. The Gradle `runReplay`
    // task sets workingDir = rootProject.projectDir (i.e. the repo's `kotlin/`
    // directory), so repoRoot is the parent.
    val kotlinRoot = Paths.get("").toAbsolutePath()
    val repoRoot = kotlinRoot.parent
        ?: error("Cannot resolve repo root from CWD=$kotlinRoot")
    val fixturePath = repoRoot.resolve("conformance/tests/live-my-surface.json")
    val openapiPath = repoRoot.resolve("openapi.json")

    val runner = ReplayRunner(Paths.get(replayDir), backend, fixturePath, openapiPath)
    exitProcess(runner.run())
}
