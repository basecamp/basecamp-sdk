package com.basecamp.sdk.conformance

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.generated.services.*
import com.basecamp.sdk.services.MergedUpcomingSchedule
import com.basecamp.sdk.services.RecordingRef
import com.basecamp.sdk.services.RecordingSummary
import com.basecamp.sdk.services.UploadedAttachment
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import io.ktor.http.content.*
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.MissingFieldException
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.*
import java.io.File
import java.io.IOException
import java.util.concurrent.atomic.AtomicInteger

/**
 * The SPEC §6 taxonomy an `errorType` or `errorCode` assertion can name. Closed:
 * a composite's own verdict is not a member and must not be able to satisfy one.
 */
private val CANONICAL_ERROR_TYPES = mapOf(
    "not_found" to BasecampException.CODE_NOT_FOUND,
    "auth_required" to BasecampException.CODE_AUTH,
    "forbidden" to BasecampException.CODE_FORBIDDEN,
    "rate_limit" to BasecampException.CODE_RATE_LIMIT,
    "validation" to BasecampException.CODE_VALIDATION,
    "api_error" to BasecampException.CODE_API,
    "usage" to BasecampException.CODE_USAGE,
    "network" to BasecampException.CODE_NETWORK,
    // All eleven of SPEC §6's codes, counted against that table rather than against
    // what the fixtures happen to name: `errorType` names only `forbidden` and
    // `network` from this vocabulary today, and a map sized to THAT would be
    // worse still. A set short of the table silently FORBIDS a real code rather
    // than catching a typo'd one — `limit_exceeded` is already asserted by
    // `uploads_write.json` through `errorCode`, and spelling that same case as
    // `errorType` would have failed as "unknown" while the map held eight.
    "ambiguous" to BasecampException.CODE_AMBIGUOUS,
    "limit_exceeded" to BasecampException.CODE_LIMIT_EXCEEDED,
    "cache_miss" to BasecampException.CODE_CACHE_MISS,
)

/**
 * The SPEC §18 recording-summary composite's own identities. They answer
 * `errorType` from `RecordingSummaryFailure.reason`, never from `code` — a
 * fixture pins that "unresolved" is neither a read that failed nor discovery
 * left unfinished, and that distinction lives in the reason.
 */
private val SEMANTIC_ERROR_TYPES = setOf(
    BasecampException.RECORDING_NO_TYPE,
    BasecampException.RECORDING_UNKNOWN_TYPE,
    BasecampException.RECORDING_UNRESOLVED,
    BasecampException.CAMPFIRE_DISCOVERY_INCOMPLETE,
    BasecampException.RECORDING_BUCKET_MISMATCH,
    BasecampException.FILING_REFUSED,
    BasecampException.FILING_MAY_HAVE_STARTED,
    BasecampException.FILING_FAILED,
    BasecampException.FILING_UNSETTLED,
)

/** Default account ID for conformance tests. */
private const val TEST_ACCOUNT_ID = "999"

/** The base URL the runner configures, and so the origin its mock server answers on. */
private const val DEFAULT_RUNNER_BASE_URL = "http://localhost:3000"

/** The mock server's origin, and so the client's base URL unless a case overrides it. */
private const val MOCK_ORIGIN = DEFAULT_RUNNER_BASE_URL

/**
 * The #555 stop-on-mismatch message for a decoder rejection, split the way the
 * fixture author has to act on it: an absent required field is a different
 * repair from a wrong-typed one. Shared by the three arms that can now see such
 * a rejection so the wording cannot drift between them.
 */
private fun decodeFailureMessage(e: SerializationException): String =
    if (e is MissingFieldException) {
        "Mock body lacks required Kotlin model fields: ${e.message}"
    } else {
        "Mock body does not decode into the Kotlin model: ${e.message}"
    }

/**
 * Tests the Kotlin runner does not execute, each with the reason. Historically
 * these were cases its operation dispatcher had no implementation for.
 *
 * The Go-first composite that once filled this emptied it when the port landed
 * (SPEC Appendix F, Recording Summaries and Mention Helpers), and the roster's
 * own rule is that a port deletes its entries. Two came back, and they are NOT
 * a missing dispatch: they are the one nested-decode case card 39 found this
 * runtime cannot answer.
 *
 * `kotlinx.serialization` accepts a QUOTED NUMBER wherever a model declares a
 * numeric primitive — the lexer consumes `"7"` into a `Long` with no regard for
 * `isLenient`, which is off here (#598) and does not reach this. The reference
 * refuses it: `RecordingParent.Id` and `RecordingBucket.Id` are plain `int64`
 * there, and only a `Person.Id` is a `FlexibleInt64` — which is why the flexible
 * case one member over passes in both. So the whole typed decode this port
 * relies on is a hair LOOSER than Go's at every integer field not already routed
 * through a flexible serializer — the same lexer serves `Int` — which is 178
 * fields (91 `Long`, 81 `Int`, 6 integer lists) across 83 of the 94 generated
 * models, and this composite is only where a fixture finally looked. Closing it is a generator change — a strict serializer emitted beside
 * [com.basecamp.sdk.serialization.FlexibleLongSerializer] and applied to every
 * plain integer field — held to its own sweep on card 43, not a repair to make inside a
 * change about two other ports.
 *
 * Declared in the ACCEPTING direction, which is the worse one: a body the
 * reference rejects is read here rather than refused. It is recorded in SPEC's
 * Kotlin row and rostered below rather than left to a green suite to hide.
 *
 * The constant stays whatever its contents, so the next gap has somewhere to go
 * and the named-roster branch below keeps a caller; the `link-header` skip this
 * runner reports comes from the tag branch, not from here. Every entry
 * added here must be rostered in `spec/zero-skip-roster.yml`.
 */
private val KOTLIN_SKIPS: Map<String, String> = mapOf(
    "RecordingsSummarize refuses a wrong-typed parent id, which is not a person's flexible one" to
        "kotlinx.serialization reads a quoted number into any numeric primitive, so a plain int64 " +
        "cannot be made strict without a generator-emitted serializer",
    "RecordingsSummarize refuses a wrong-typed id on a parent's bucket" to
        "kotlinx.serialization reads a quoted number into any numeric primitive, so a plain int64 " +
        "cannot be made strict without a generator-emitted serializer",
    "A fresh tokened read is stored and revalidated" to
        "no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.",
)


/**
 * The date window every GetUpcomingSchedule case is dispatched with. Fixed in
 * the runner rather than read from the case: the cases predate the
 * requestQueryParam assertion, which could now pin it.
 */
private const val UPCOMING_WINDOW_START = "2026-06-01"
private const val UPCOMING_WINDOW_END = "2026-06-30"

/**
 * The query every Search case is dispatched with, fixed for the same reason. It
 * is required, and the mock returns its queued body regardless of what is asked
 * for.
 */
private const val SEARCH_QUERY = "Leto"

/**
 * Flattens the upcoming-schedule envelope into top-level scalars.
 *
 * Go and TypeScript resolve a responseBody path as a top-level key only, so the
 * assertions read scalars rather than walk into the arrays. Every value here
 * comes off the decoded model, which is what makes the case a decode test.
 */
private fun summarizeUpcoming(envelope: GetUpcomingScheduleResponseContent): JsonElement = buildJsonObject {
    put("schedule_entries_count", envelope.scheduleEntries.size)
    put("recurring_occurrences_count", envelope.recurringScheduleEntryOccurrences.size)
    put("assignables_count", envelope.assignables.size)
    envelope.scheduleEntries.firstOrNull()?.let { entry ->
        put("entry_summary", entry.summary)
        put("entry_recurring", entry.recurring)
        put("entry_bucket_name", entry.bucket.name)
        put("entry_starts_at_form", if (entry.startsAt is FlexibleTime.Date) "date" else "date-time")
    }
    envelope.recurringScheduleEntryOccurrences.firstOrNull()?.let { occurrence ->
        put("occurrence_recurring", occurrence.recurring)
        put("occurrence_all_day", occurrence.allDay)
        put("occurrence_starts_at", occurrence.startsAt.wireValue)
        put("occurrence_starts_at_form", if (occurrence.startsAt is FlexibleTime.Date) "date" else "date-time")
    }
    envelope.assignables.firstOrNull()?.let { assignable ->
        put("assignable_content", assignable.content)
        put("assignable_type", assignable.type)
        put("assignable_parent_title", assignable.parent.title)
        put("assignable_completion_url", assignable.completionUrl)
    }
}

/**
 * Flattens a merged upcoming schedule into top-level scalars, for the same
 * reason as [summarizeUpcoming]. `order` is each merged entry as
 * `<id>/<comments_count>`: the fixtures keep comments_count unique per element,
 * so it tells apart two occurrences that share an id. Every value comes off the
 * SDK's own model.
 */
private fun summarizeMergedUpcoming(merged: MergedUpcomingSchedule): JsonElement = buildJsonObject {
    put("schedule_entries_count", merged.scheduleEntries.size)
    put("order", merged.scheduleEntries.joinToString(",") { "${it.id}/${it.commentsCount}" })
    put("assignables_count", merged.assignables.size)
    put("assignable_ids", merged.assignables.joinToString(",") { it.id.toString() })
}

/**
 * The window a merged-upcoming case names in its queryParams. Unlike the fixed
 * [UPCOMING_WINDOW_START] the raw read is dispatched with, these cases need the
 * case's own value: one of them sends a malformed start the composite must refuse.
 */
private fun TestCase.windowParam(name: String): String =
    queryParams?.get(name)?.asString()
        ?: throw IllegalArgumentException("case ${this.name} names no queryParams.$name")

/** The zone a merged-upcoming case hands the composite, or null (UTC) when it names none. */
private fun TestCase.timeZoneParam(): String? = queryParams?.get("time_zone")?.asString()

/** Exposes representative decoded template-library fields as portable scalars. */
private fun summarizeTemplateLibraryTodolists(library: TemplateLibraryTodolists): JsonElement = buildJsonObject {
    put("bucket_id", library.bucket.id)
    put("todoset_id", library.todoset.id)
    library.todolists.firstOrNull()?.let { put("first_todolist_id", it.id) }
}

/**
 * has_kanban_boardset is a boolean rather than a null id because the runners
 * disagree on how an absent versus null member surfaces.
 */
private fun summarizeTemplateLibraryCardTables(library: TemplateLibraryCardTables): JsonElement = buildJsonObject {
    put("bucket_id", library.bucket.id)
    put("has_kanban_boardset", library.kanbanBoardset != null)
    put("card_tables_count", library.cardTables.size)
    library.kanbanBoardset?.let { put("kanban_boardset_id", it.id) }
    library.cardTables.firstOrNull()?.let { put("first_card_table_id", it.id) }
}

private fun summarizeCardTable(cardTable: CardTable): JsonElement = buildJsonObject {
    put("id", cardTable.id)
    put("title", cardTable.title)
    put("lists_count", cardTable.lists?.size ?: 0)
    cardTable.parent?.let { put("parent_id", it.id) }
    cardTable.position?.let { put("position", it) }
}

private fun summarizeTemplateLibraryCopy(copy: TemplateLibraryCopy): JsonElement = buildJsonObject {
    put("id", copy.id)
    put("status", copy.status.value)
    copy.destinationTodolist?.let { put("destination_todolist_id", it.id) }
    copy.destinationCardTable?.let { put("destination_card_table_id", it.id) }
}

/**
 * A templatification carries no destination parent, unlike a copy: the
 * destination is always the library and the caller never names it.
 */
private fun summarizeTemplatification(templatification: Templatification): JsonElement = buildJsonObject {
    put("id", templatification.id)
    put("status", templatification.status.value)
    templatification.destinationTodolist?.let { put("destination_todolist_id", it.id) }
    templatification.destinationCardTable?.let { put("destination_card_table_id", it.id) }
}

private fun summarizeTodolist(todolist: Todolist): JsonElement = buildJsonObject {
    put("id", todolist.id)
    put("title", todolist.title)
}

/**
 * Flattens a poll page into top-level scalars; null and absence become boolean
 * predicates because a responseBody path is a top-level key only. Every value
 * comes off the decoded model but `details`, which the spec leaves a document.
 */
private fun summarizeEventFeedPage(page: PollEventsResponseContent): JsonElement = buildJsonObject {
    val events = page.events
    put("event_count", events.size)
    put("position", page.position)
    put("has_next", !page.next.isNullOrEmpty())
    val first = events.firstOrNull() ?: return@buildJsonObject
    put("first_event_id", first.id)
    put("first_event_type", first.eventType)
    put("first_recording_id", first.recordingId)
    put("first_performed_by_null", first.performedById == null)
    put("first_has_details", first.details != null && first.details !is JsonNull)
    for (event in events) {
        val details = event.details?.takeUnless { it is JsonNull }?.jsonObject ?: continue
        details["boost_id"]?.jsonPrimitive?.longOrNull?.let { boostId ->
            val boostedId = details["boosted_event_id"]
            val boostedType = details["boosted_event_type"]
            if (boostedId is JsonNull && boostedType is JsonNull) {
                // A boost on the recording itself: both boosted_* members are explicit nulls.
                put("recording_boost_id", boostId)
                put("recording_boost_nulls", true)
            } else {
                put("boost_id", boostId)
                event.performedById?.let { put("boost_performed_by_id", it) }
                boostedId?.jsonPrimitive?.longOrNull?.let { put("boosted_event_id", it) }
                boostedType?.jsonPrimitive?.contentOrNull?.let { put("boosted_event_type", it) }
            }
        }
        details["column_id"]?.jsonPrimitive?.longOrNull?.let { put("moved_column_id", it) }
        details["previous_column_id"]?.jsonPrimitive?.longOrNull?.let { put("moved_previous_column_id", it) }
    }
}

private fun summarizeInboxPage(page: PollInboxResponseContent): JsonElement = buildJsonObject {
    val items = page.items
    put("item_count", items.size)
    put("position", page.position)
    put("has_next", !page.next.isNullOrEmpty())
    val first = items.firstOrNull() ?: return@buildJsonObject
    val last = items.last()
    put("first_addressing_id", first.addressingId)
    put("first_reason", first.reason)
    put("first_event_id", first.event.id)
    put("first_event_type", first.event.eventType)
    put("last_addressing_id", last.addressingId)
    put("last_reason", last.reason)
}

/**
 * Flattens an accumulated project list into top-level scalars.
 *
 * Flat and scalar because that is the only path form every runner can resolve:
 * Go and TypeScript read a responseBody path as a top-level key with no dot
 * splitting, and this runner's navigator (like Swift's) descends through
 * JsonObjects only, so neither a dotted path nor an array index is portable.
 *
 * It exists so a fixture can prove the items of a followed page were
 * ACCUMULATED, not merely fetched. requestCount only sees that the second
 * request happened, and meta.totalCount is the X-Total-Count header rather than
 * the item count, so an SDK that fetched page 2 and discarded its body
 * satisfies both.
 */
private fun summarizeProjects(projects: List<Project>): JsonElement = buildJsonObject {
    put("project_count", projects.size)
    put("first_project_id", projects.firstOrNull()?.id ?: 0L)
    put("last_project_id", projects.lastOrNull()?.id ?: 0L)
}

/**
 * Flattens a Ping list into top-level scalars, for the reason summarizeProjects
 * gives. The ids and the first room_url show the array was decoded in the order
 * served, not merely received.
 */
private fun summarizePings(pings: List<Ping>): JsonElement = buildJsonObject {
    put("ping_count", pings.size)
    put("first_ping_id", pings.firstOrNull()?.id ?: 0L)
    put("last_ping_id", pings.lastOrNull()?.id ?: 0L)
    put("first_ping_room_url", pings.firstOrNull()?.roomUrl ?: "")
}

/**
 * Flattens the versions array into top-level scalars.
 *
 * GET /uploads/{id}/versions.json returns an ARRAY and a responseBody path
 * resolves as a top-level key only. Every value comes off the DECODED model, so
 * this is a decode test of the retype that closes #649 and not a transport test
 * — kotlinx.serialization rejects a body missing any non-nullable member.
 */
private fun summarizeUploadVersions(versions: List<UploadVersion>): JsonElement = buildJsonObject {
    put("versions_count", versions.size)
    put("current_count", versions.count { it.upload?.current == true })
    versions.firstOrNull()?.let { first ->
        put("first_action", first.action)
        first.upload?.let { file ->
            put("first_filename", file.filename)
            file.contentType?.let { put("first_content_type", it) }
            file.byteSize?.let { put("first_byte_size", it) }
            put("first_current", file.current)
        }
    }
    versions.lastOrNull()?.let { last ->
        put("last_action", last.action)
        // A version whose recordable no longer resolves omits the upload object
        // entirely — the optionality UploadVersion.upload declares.
        put("last_has_upload", last.upload != null)
    }
}


/**
 * Flattens a search result list into top-level scalars, one group per branch of
 * BC3's polymorphic search projection.
 *
 * Flat and scalar for the reason summarizeProjects gives. Boolean for a second
 * reason: the response is an ARRAY and no assertion type expresses absence
 * inside one — there is headerAbsent and requestBodyAbsent, but no
 * responseBodyAbsent — and the file-attachment branch is recognized precisely BY
 * the absence of the five envelope keys. Encoding that as a boolean is the
 * established idiom (last_has_upload).
 *
 * Each hit is selected by predicate rather than by index, so a fixture can
 * present one branch alone and still assert the others report honestly.
 *
 * Every value comes off the DECODED model, so this is a decode test of the
 * retype that closes #717 and not a transport test — before it, `search`
 * returned `ListResult<JsonElement>` and no search body could fail here.
 */
private fun summarizeSearch(results: List<SearchResult>): JsonElement = buildJsonObject {
    val generic = results.firstOrNull { it.type != null }
    val attachment = results.firstOrNull { it.type == null }
    val uploadLine = results.firstOrNull { it.type == "Chat::Lines::Upload" }
    val needle = results.firstOrNull { it.type == "Gauge::Needle" }
    val kanban = results.firstOrNull { it.type == "Kanban::Column" }
    val uploadAttachment = uploadLine?.attachments?.firstOrNull()
    val needleAttachment = needle?.attachments?.firstOrNull()

    put("result_count", results.size)
    put("bubble_up_url_count", results.count { it.bubbleUpUrl != null })

    // The generic recording envelope — the control group.
    put("generic_type", generic?.type ?: "")
    put("generic_has_id", generic?.id != null)
    put("generic_has_title", generic?.title != null)
    put("generic_has_type", generic?.type != null)
    put("generic_has_url", generic?.url != null)
    put("generic_has_app_url", generic?.appUrl != null)

    // The file-attachment branch: searches/_attachment.json.jbuilder writes its
    // own projection, so the absence of a type IS the discriminator.
    put("attachment_has_id", attachment?.id != null)
    put("attachment_has_title", attachment?.title != null)
    put("attachment_has_type", attachment?.type != null)
    put("attachment_has_url", attachment?.url != null)
    put("attachment_has_app_url", attachment?.appUrl != null)
    put("attachment_has_content", attachment?.content != null)
    put("attachment_has_description", attachment?.description != null)
    put("attachment_filename", attachment?.filename ?: "")
    put("attachment_content_type", attachment?.contentType ?: "")
    put("attachment_byte_size", attachment?.byteSize ?: 0L)
    put("attachment_previewable", attachment?.previewable ?: false)
    // Float-spelled on the wire (1920.0); FlexibleIntSerializer narrows it. A
    // plain Int property throws here.
    put("attachment_width", attachment?.width ?: 0)
    put("attachment_height", attachment?.height ?: 0)

    // The chat upload line: a bespoke six-key attachments aggregate carrying
    // title/url and NONE of the rich-text id/sgid/preview keys.
    put("upload_line_type", uploadLine?.type ?: "")
    put("upload_boosts_count", uploadLine?.boostsCount ?: 0)
    put("upload_attachment_filename", uploadAttachment?.filename ?: "")
    put("upload_attachment_has_title", uploadAttachment?.title != null)
    put("upload_attachment_has_id", uploadAttachment?.id != null)
    put("upload_attachment_has_sgid", uploadAttachment?.sgid != null)

    // The gauge needle: the same attachments key carrying the OTHER variant —
    // the rich-text one, with id and sgid populated.
    put("needle_type", needle?.type ?: "")
    put("needle_color", needle?.color ?: "")
    put("needle_position", needle?.position ?: 0)
    put("needle_comments_count", needle?.commentsCount ?: 0)
    put("needle_comment_count", needle?.commentCount ?: 0)
    put("needle_boosts_count", needle?.boostsCount ?: 0)
    put("needle_attachment_has_id", needleAttachment?.id != null)
    put("needle_attachment_has_sgid", needleAttachment?.sgid != null)
    put("needle_attachment_width", needleAttachment?.width ?: 0)

    // The kanban list: list-partial keys over the envelope, on_hold nested, and
    // a color emitted unconditionally with a null value.
    put("kanban_type", kanban?.type ?: "")
    put("kanban_position", kanban?.position ?: 0)
    put("kanban_cards_count", kanban?.cardsCount ?: 0)
    put("kanban_comment_count", kanban?.commentCount ?: 0)
    put("kanban_subscriber_count", kanban?.subscribers?.size ?: 0)
    put("kanban_has_color", kanban?.color != null)
    put("kanban_has_on_hold", kanban?.onHold != null)
    put("kanban_on_hold_cards_count", kanban?.onHold?.cardsCount ?: 0)
}


fun main() {
    val testsDir = File("../conformance/tests")

    // Case census (#602) — see CaseCensus. Taken up front, by its own walk, so a
    // fixture tree this runner's listFiles cannot see is reported before the run
    // rather than inferred from a short count afterwards.
    val expectedCases = try {
        CaseCensus.nonLiveCaseCount(testsDir)
    } catch (e: CaseCensus.CensusException) {
        System.err.println("Error taking fixture census: ${e.message}")
        System.exit(1)
        return
    }

    // No early return on an empty listing. The census walks recursively and
    // this listing does not, so "the census found fixtures but this runner
    // listed none" is exactly the nested-fixture under-count the census exists
    // to reject — and returning success here would step over the comparison
    // that rejects it. Falling through runs zero cases and lets the count check
    // fail, which is the correct answer.
    val testFiles = testsDir.listFiles { f -> f.extension == "json" }
        ?.sorted()
        .orEmpty()

    if (testFiles.isEmpty()) {
        println("No test files found in ${testsDir.absolutePath}")
    }

    val json = Json { ignoreUnknownKeys = true }
    var passed = 0
    var failed = 0
    var skipped = 0
    // Recorded from the same branches that increment `skipped`, so the manifest
    // cannot claim a different set than the run took. All THREE exclusion paths
    // record: the tag branch, the named roster, and a runtime skip.
    val excluded = mutableListOf<ExecutionManifest.Exclusion>()

    for (file in testFiles) {
        // Live tests are TS-only (canonical wire-capturer). Filter them out
        // here so the offline Kotlin runner doesn't see live entries with
        // unresolved ${PROJECT_ID} fixtures or unknown operations.
        val testCases = json.decodeFromString<List<TestCase>>(file.readText())
            .filter { CaseCensus.isMockMode(it.mode) }
        if (testCases.isEmpty()) continue
        println("\n=== ${file.name} ===")

        for (tc in testCases) {
            // The Kotlin SDK auto-paginates list operations (like the TS SDK),
            // so tests that assert requestCount=1 with Link headers are not applicable.
            // Page reads (SPEC §8) are the exception: their page siblings send
            // exactly one request, which is what those cases assert.
            if ("link-header" in tc.tags && "page-read" !in tc.tags) {
                skipped++
                excluded.add(ExecutionManifest.Exclusion(
                    file.name, tc.name,
                    "Kotlin SDK auto-paginates (follows Link headers by design)"))
                println("  SKIP: ${tc.name}")
                println("        Kotlin SDK auto-paginates (follows Link headers by design)")
                continue
            }
            val skipReason = KOTLIN_SKIPS[tc.name]
            if (skipReason != null) {
                skipped++
                excluded.add(ExecutionManifest.Exclusion(file.name, tc.name, skipReason))
                println("  SKIP: ${tc.name}")
                println("        $skipReason")
                continue
            }
            // Note: MissingFieldException from kotlinx.serialization (when mock
            // bodies lack required model fields) is caught at runtime in runTest()
            // and reported as FAIL: Kotlin is the strictest fixture consumer, so
            // an under-specified mock body is a fixture bug to fix, not a reason
            // to silently shed coverage.
            val result = runTest(tc)
            when {
                result.skipped -> {
                    skipped++
                    excluded.add(ExecutionManifest.Exclusion(file.name, tc.name, result.message))
                    println("  SKIP: ${tc.name}")
                    println("        ${result.message}")
                }
                result.passed -> {
                    passed++
                    println("  PASS: ${tc.name}")
                }
                else -> {
                    failed++
                    println("  FAIL: ${tc.name}")
                    println("        ${result.message}")
                }
            }
        }
    }

    println("\n=== Summary ===")
    println(
        "Passed: $passed, Failed: $failed, Skipped: $skipped, Total: ${passed + failed + skipped} " +
            "(fixtures declare $expectedCases non-live case(s))"
    )

    val countFailure = CaseCensus.countFailure(passed + failed + skipped, expectedCases)
    if (countFailure != null) {
        System.err.println("\nFAIL: $countFailure")
    }

    // Written even when the run failed: a failing runner still has a truthful
    // exclusion set, and a missing manifest reads to the gate as "this runner
    // did not report", turning one failure into two.
    var manifestFailure: String? = null
    try {
        ExecutionManifest.write("kotlin", expectedCases, passed + failed, excluded)
    } catch (e: ExecutionManifest.Error) {
        manifestFailure = e.message
        System.err.println("\nFAIL: could not write execution manifest: ${e.message}")
    }

    if (failed > 0 || countFailure != null || manifestFailure != null) {
        System.exit(1)
    }
}

@kotlinx.serialization.Serializable
data class TestCase(
    val name: String,
    val description: String = "",
    val operation: String,
    val method: String = "",
    val path: String = "",
    val pathParams: JsonObject? = null,
    val queryParams: JsonObject? = null,
    val requestBody: JsonObject? = null,
    val mockResponses: List<MockResponse> = emptyList(),
    val assertions: List<Assertion> = emptyList(),
    val tags: List<String> = emptyList(),
    val configOverrides: ConfigOverrides? = null,
    /** Per-call request options (SPEC §13) the runner attaches to this case's call. */
    val requestOptions: RequestOptionsFixture? = null,
    /** Page reads (SPEC §8): the continuation passed verbatim to the first call. */
    val continuation: String? = null,
    /**
     * Page reads: how many times to call the page sibling again with the
     * previous page's `next`, stopping early when it is null. Assertions read
     * the last page; requestCount counts every request across the chain.
     */
    val followNext: Int = 0,
    /**
     * Execution mode. Defaults to "mock". Live tests are owned by the TS
     * runner only (canonical wire-capturer); other-language runners filter
     * them out at load time.
     */
    val mode: String = "mock",
    /**
     * Link siblings only (SPEC §24): the link handed to the `…ByLink` method,
     * a leading `{origin}` standing for the mock server's origin.
     */
    val link: String? = null,
    /**
     * Calls made first, in order, on the same client (SPEC §19): what one call
     * leaves on the client for the next — the read-your-writes jar, the
     * operations confirmed to honour Idempotency-Key.
     */
    val priorCalls: List<PriorCall> = emptyList(),
)

@kotlinx.serialization.Serializable
data class PriorCall(
    val operation: String,
    val method: String = "",
    val path: String = "",
    val pathParams: JsonObject? = null,
    val queryParams: JsonObject? = null,
    val requestBody: JsonObject? = null,
    val requestOptions: RequestOptionsFixture? = null,
) {
    /** This call as a case of its own, for the case's dispatch arms. */
    fun asCase(of: TestCase): TestCase = TestCase(
        name = "${of.name} (prior $operation)",
        operation = operation,
        method = method,
        path = path,
        pathParams = pathParams,
        queryParams = queryParams,
        requestBody = requestBody,
        requestOptions = requestOptions,
    )
}

@kotlinx.serialization.Serializable
data class RequestOptionsFixture(
    val headers: Map<String, String> = emptyMap(),
    val probe: String? = null,
    /** The call's freshness mode (SPEC §13 "Read-Your-Writes Tokens"): automatic, require or omit. */
    val freshness: String? = null,
)

/**
 * The runner's own key for a fixture's `requestOptions.probe` value. The SDK
 * never reads it; the probe plugin below — standing in for an app's — does.
 */
private val PROBE_KEY = io.ktor.util.AttributeKey<String>("com.basecamp.sdk.conformance.Probe")

/**
 * A Ktor client plugin over the case's MockEngine, installed on an app-owned
 * HttpClient the way an app installs its own: it reads [PROBE_KEY] from each
 * request's attributes and reflects it into `X-Conformance-Probe`, which is
 * how a `headerInjected` assertion observes that the opaque value reached the
 * transport on that request.
 */
private val ProbePlugin = io.ktor.client.plugins.api.createClientPlugin("ConformanceProbe") {
    onRequest { request, _ ->
        request.attributes.getOrNull(PROBE_KEY)?.let { request.headers["X-Conformance-Probe"] = it }
    }
}

/**
 * Set when a dispatch arm forwards the case's request options. A case that
 * declares `requestOptions` but whose arm never forwarded them fails, rather
 * than passing with the options silently dropped. The runner is sequential.
 */
private var requestOptionsForwarded = false

/** The case's request options, as the SDK type, recording that the arm forwarded them. */
private fun requestOptionsOf(tc: TestCase): RequestOptions {
    requestOptionsForwarded = true
    val fixture = tc.requestOptions ?: return RequestOptions.Default
    val options = RequestOptions(headers = fixture.headers)
    val probed = fixture.probe?.let { options.with(PROBE_KEY, it) } ?: options
    return when (fixture.freshness) {
        null -> probed
        "automatic" -> probed.with(FreshnessMode.Key, FreshnessMode.Automatic)
        "require" -> probed.with(FreshnessMode.Key, FreshnessMode.Require)
        "omit" -> probed.with(FreshnessMode.Key, FreshnessMode.Omit)
        else -> throw IllegalArgumentException("unknown requestOptions.freshness \"${fixture.freshness}\"")
    }
}

@kotlinx.serialization.Serializable
data class ConfigOverrides(
    val baseUrl: String? = null,
    val maxPages: Int? = null,
    val maxItems: Int? = null,
    /** Pins the list operation to a single page (SPEC §8). */
    val page: Long? = null,
    /** Overrides the client-wide retry cap as a TOTAL attempt count (SPEC §2). */
    val maxRetries: Int? = null,
    /** Hosts the client lets use plain http (SPEC §9 "Development Hosts"). */
    val developmentHttpHosts: List<String>? = null,
    /** Web origins the client takes links on (SPEC §24 "Web Origins"). */
    val webOrigins: List<String>? = null,
    /**
     * Turns on an SDK ETag store (SPEC §17). Kotlin has none, so it is read and
     * ignored: a case using it holds for an SDK with no store.
     */
    val cacheEnabled: Boolean? = null,
)

@kotlinx.serialization.Serializable
data class MockResponse(
    val status: Int? = null,
    val networkError: Boolean = false,
    val headers: Map<String, String> = emptyMap(),
    val body: JsonElement? = null,
    val delay: Int = 0,
)

@kotlinx.serialization.Serializable
data class Assertion(
    val type: String,
    val expected: JsonElement? = null,
    val min: Double = 0.0,
    val max: Double = 0.0,
    val path: String = "",
    /** Request index for per-request assertions (0-based; negative = from end). */
    val index: Int? = null,
    /** requestBodyRaw: how `expected` spells the bytes, utf8 (default) or base64. */
    val encoding: String? = null,
    /** requestHeaderSame: the second request to compare, indexed as [index] is. */
    val otherIndex: Int? = null,
)

data class TestResult(
    val passed: Boolean,
    val message: String,
    val skipped: Boolean = false,
)

/** Captures SDK-observed values from a dispatched operation. */
data class DispatchResult(
    /** X-Total-Count as parsed by the SDK into ListResult.meta.totalCount */
    val totalCount: Long? = null,
    /** True when the SDK truncated results (maxPages/maxItems cap hit). */
    val truncated: Boolean? = null,
    /** The deserialized SDK response re-serialized to JSON (for responseBody assertions). */
    val resultJson: JsonElement? = null,
    /**
     * A page read's responseMeta fields (itemCount, hasNext, next, totalCount
     * and, for a wrapped read, personId), read from the last page of the chain.
     * Null for every other operation.
     */
    val pageMeta: Map<String, Any?>? = null,
)

private fun runTest(tc: TestCase): TestResult {
    // Defense-in-depth backstop for the operationally-harmful mockResponses
    // shapes: neither mode set (would be served as `status ?: 200`, a false
    // positive) or both active. The AUTHORITATIVE oneOf enforcement is
    // `make conformance-fixtures-check` (check-jsonschema against
    // conformance/schema.json), which runs before the runners and rejects
    // {status, networkError:false} / non-true networkError that this truthiness
    // backstop intentionally lets through for cross-runner parity.
    tc.mockResponses.forEachIndexed { i, mr ->
        if ((mr.status != null) == mr.networkError) {
            return TestResult(false, "mockResponses[$i] must set exactly one of status or networkError (got status=${mr.status}, networkError=${mr.networkError})")
        }
    }
    // Before dispatch, so an errorRaised case cannot take a resolver error for
    // the SDK's own (unresolvedHeaderToken).
    unresolvedHeaderToken(tc.mockResponses.map { it.headers })?.let {
        return TestResult(false, "fixture error: $it")
    }

    // Track requests
    val requestCounter = AtomicInteger(0)
    val requestTimes = mutableListOf<Long>()
    val requestPaths = mutableListOf<String>()
    val requestQueries = mutableListOf<Parameters>()
    val requestMethods = mutableListOf<String>()
    val requestBodies = mutableListOf<JsonObject?>()
    val requestHeadersList = mutableListOf<Headers>()
    val requestContentTypes = mutableListOf<String?>()
    val requestRawBodies = mutableListOf<ByteArray>()
    // Each request's raw query as the SDK sent it, for requestQueryAbsent.
    val requestRawQueries = mutableListOf<String>()
    val responseIndex = AtomicInteger(0)

    // The second origin, which {{foreignOrigin}} resolves to. MockEngine
    // answers every host, so a request there is served from the same queue,
    // in the same order, and recorded like any other; foreignCount adds only
    // that it reached that origin, for foreignRequestCount.
    val foreignOrigin = foreignOriginFor(tc.configOverrides?.baseUrl ?: DEFAULT_RUNNER_BASE_URL)
    val foreignOriginKey = originOf(foreignOrigin)
    var foreignCount = 0

    // Detect if test uses Link next headers (SDK will auto-paginate)
    val autoPaginates = tc.mockResponses.any { mr ->
        mr.headers.any { (k, v) -> k.equals("Link", ignoreCase = true) && "rel=\"next\"" in v }
    }

    val engine = MockEngine { request ->
        // Stamp the arrival first, then drain the body outside the lock (a
        // streamed body suspends while it drains; no body reads as zero bytes,
        // as requestBodyRaw specifies), then record everything in one block so
        // every per-request list shares one index.
        val arrivedAt = System.currentTimeMillis()
        val rawBody = request.body.toByteArray()
        synchronized(requestTimes) {
            requestCounter.incrementAndGet()
            requestTimes.add(arrivedAt)
            requestPaths.add(request.url.encodedPath)
            requestQueries.add(request.url.parameters)
            requestMethods.add(request.method.value.uppercase())
            requestBodies.add(parseRequestBody(request.body))
            requestHeadersList.add(request.headers)
            requestContentTypes.add(request.body.contentType?.toString())
            requestRawBodies.add(rawBody)
            requestRawQueries.add(request.url.encodedQuery)
            if (originOf(request.url) == foreignOriginKey) foreignCount++
        }

        val idx = responseIndex.getAndIncrement()
        if (idx >= tc.mockResponses.size) {
            if (autoPaginates) {
                respond(
                    content = "[]",
                    status = HttpStatusCode.OK,
                    headers = headersOf(HttpHeaders.ContentType, "application/json"),
                )
            } else {
                respond(
                    content = """{"error": "No more mock responses"}""",
                    status = HttpStatusCode.InternalServerError,
                    headers = headersOf(HttpHeaders.ContentType, "application/json"),
                )
            }
        } else {
            val mockResp = tc.mockResponses[idx]

            if (mockResp.delay > 0) {
                Thread.sleep(mockResp.delay.toLong())
            }

            // Genuine transport failure for this queued entry: throw from the
            // engine lambda, which the SDK observes as a network error and maps
            // to BasecampException.Network. The request is already counted above.
            if (mockResp.networkError) {
                throw IOException("simulated network error")
            }

            val responseHeaders = HeadersBuilder().apply {
                append(HttpHeaders.ContentType, ContentType.Application.Json.toString())
                // Resolved at serve time: a `{{httpdate+Ns}}` value is relative
                // to NOW, not to when the fixture was loaded.
                for ((key, value) in mockResp.headers) {
                    append(key, resolveHeaderValue(value, System.currentTimeMillis(), foreignOrigin))
                }
            }

            val bodyContent = if (mockResp.body != null) {
                Json.encodeToString(JsonElement.serializer(), normalizeBody(mockResp.body, mockResp.status, responseShapes.respondsWithArray(tc.operation)))
            } else {
                ""
            }

            respond(
                content = bodyContent,
                // networkError entries throw above; the schema guarantees a
                // status on every non-networkError entry.
                status = HttpStatusCode.fromValue(mockResp.status ?: 200),
                headers = responseHeaders.build(),
            )
        }
    }

    // Handle configOverrides.baseUrl for HTTPS enforcement tests
    var caughtException: BasecampException? = null
    // A require read the server did not confirm fresh (SPEC §13): a type of
    // its own, outside the sealed BasecampException, with the code not_confirmed.
    var notConfirmed: NotConfirmedException? = null
    // A keyed create the server refused with its outcome unknown (SPEC §13):
    // also outside the sealed BasecampException, with the code outcome_unknown.
    var outcomeUnknown: OutcomeUnknownException? = null
    // The requests the case's prior calls made: the case's own start from here.
    var priorRequests = 0
    var httpStatusCode: Int? = null
    var dispatchResult = DispatchResult()

    // Set when the dispatch failed by ANY mechanism, including a decoder
    // rejection that never becomes a BasecampException. Only `errorRaised`
    // reads it; errorType, errorCode and errorMessage still read
    // caughtException, so a fixture pinning a canonical code cannot be
    // satisfied by a raw kotlinx.serialization throw.
    var dispatchFailed = false
    // A fixture declaring errorRaised is asserting that the body is
    // DELIBERATELY malformed and that refusing it is the behaviour under test
    // (#576). That flips the usual reading of a decoder rejection here: it is
    // the point of the case, not an under-specified mock body to repair.
    val expectsFailure = tc.assertions.any { it.type == "errorRaised" }

    val overrideBaseUrl = tc.configOverrides?.baseUrl

    // A request-options case runs over an app-owned HttpClient carrying the
    // probe plugin, so the value is read where an app would read it.
    val probeClient = tc.requestOptions?.let {
        io.ktor.client.HttpClient(engine) { install(ProbePlugin) }
    }
    requestOptionsForwarded = false

    try {
        val client = BasecampClient {
            accessToken("conformance-test-token")
            baseUrl = overrideBaseUrl ?: DEFAULT_RUNNER_BASE_URL
            if (probeClient != null) httpClient = probeClient else this.engine = engine
            tc.configOverrides?.maxPages?.let { maxPages = it }
            // MockEngine answers every host, so a development host that does
            // not resolve (nip.io) is served by the mock like any other.
            tc.configOverrides?.developmentHttpHosts?.let { developmentHttpHosts = it.toSet() }
            tc.configOverrides?.webOrigins?.let { origins ->
                webOrigins = origins.map { it.replace("{{foreignOrigin}}", foreignOrigin) }.toSet()
            }
            // Kotlin's transport floors the cap at one attempt on every path
            // (computeMaxAttempts), so a 0 here is "no retries, exactly one
            // attempt" rather than "no request" — the contract SPEC §2
            // validation step 4 states. enableRetry stays true: the cap is what
            // the fixture is pinning, and routing 0 through the on/off knob
            // instead would test a different mechanism than the one named.
            tc.configOverrides?.maxRetries?.let { maxRetries = it }
        }

        val account = client.forAccount(TEST_ACCOUNT_ID)

        // Prior calls (SPEC §19): same client, in order, before the case's own
        // call. One that fails is a fixture error, not the case's verdict.
        for (prior in tc.priorCalls) {
            val priorCase = prior.asCase(tc)
            requestOptionsForwarded = false
            val failure = try {
                runBlocking { dispatchOperation(priorCase, account) }
                null
            } catch (e: Exception) {
                "${e::class.simpleName}: ${e.message}"
            }
            if (failure == null && prior.requestOptions != null && !requestOptionsForwarded) {
                client.close()
                return TestResult(false, "fixture error: prior ${prior.operation} declares requestOptions but its dispatch arm does not forward them")
            }
            if (failure != null) {
                client.close()
                return TestResult(false, "fixture error: prior ${prior.operation} failed: $failure")
            }
        }
        priorRequests = requestCounter.get()
        requestOptionsForwarded = false

        try {
            runBlocking {
                dispatchResult = dispatchOperation(tc, account)
            }
            val lastIdx = responseIndex.get() - 1
            if (lastIdx >= 0 && lastIdx < tc.mockResponses.size) {
                httpStatusCode = tc.mockResponses[lastIdx].status
            }
        } catch (e: BasecampException) {
            // Since #604 the SDK maps a body the model refuses into the SPEC §6
            // malformed-2xx-body shape — a statusless Api over the decoder's own
            // exception — rather than letting it out raw. That arrives here, not
            // in the two arms below, so the policy is re-applied at this seam:
            // routing it onward would both lose the loud "fix the fixture body"
            // failure and let a fixture pinning `errorCode: api_error` be
            // satisfied by a decoder rejection, which is exactly what
            // `caughtException` is withheld to prevent.
            //
            // The SDK is asked which shape this is rather than told: see
            // malformedBodyFailure (MalformedBody.kt) for why inspecting `cause`
            // is not the same question, and for why the branch lives there.
            val decodeFailure = malformedBodyFailure(e)
            if (decodeFailure != null) {
                if (!expectsFailure) {
                    client.close()
                    return TestResult(passed = false, message = decodeFailureMessage(decodeFailure))
                }
                dispatchFailed = true
            } else {
                caughtException = e
                dispatchFailed = true
                httpStatusCode = e.httpStatus
            }
        } catch (e: NotConfirmedException) {
            notConfirmed = e
            dispatchFailed = true
            httpStatusCode = e.httpStatus
        } catch (e: OutcomeUnknownException) {
            outcomeUnknown = e
            dispatchFailed = true
            httpStatusCode = e.httpStatus
        } catch (e: MissingFieldException) {
            // Reached only by a decode the SDK's primitives do not own — the
            // wrapper-field decode a generated wrapped-list method runs after
            // the primitive returns. Everything the primitives decode arrives
            // above, and both paths apply the same policy.
            //
            // A mock body that fails the model's required-field validation is a
            // fixture bug, not a runner limitation: fail loudly so it gets fixed
            // (canonical bodies live in spec/fixtures/) instead of silently
            // degrading coverage. Was SKIP until every rider was repaired.
            if (!expectsFailure) {
                client.close()
                return TestResult(passed = false, message = decodeFailureMessage(e))
            }
            dispatchFailed = true
        } catch (e: SerializationException) {
            // A wrong-TYPED field, as opposed to a missing one. Same policy:
            // normally a fixture bug, but the refusal itself when the fixture
            // declares errorRaised. This is how Kotlin satisfies the #576 kill
            // cases — kotlinx.serialization is its guard, where TypeScript,
            // Python and Ruby need a hand-written one.
            if (!expectsFailure) {
                client.close()
                return TestResult(passed = false, message = decodeFailureMessage(e))
            }
            dispatchFailed = true
        } catch (e: Exception) {
            client.close()
            return TestResult(false, "Unexpected exception: ${e::class.simpleName}: ${e.message}")
        }

        client.close()
    } catch (e: IllegalArgumentException) {
        // SDK's require() throws IllegalArgumentException for HTTPS enforcement.
        // Map to BasecampException.Usage for assertion compatibility.
        caughtException = BasecampException.Usage(e.message ?: "HTTPS required")
        dispatchFailed = true
    } finally {
        probeClient?.close()
    }

    if (tc.requestOptions != null && !requestOptionsForwarded) {
        return TestResult(false, "Case declares requestOptions but the ${tc.operation} dispatch arm does not forward them")
    }

    // Run assertions
    val requestCount = requestCounter.get()

    // Implicit method invariant: MockEngine answers any verb, so a
    // wrong-verb request (e.g. a PUT regressing to POST) would consume a
    // queued response silently. When the fixture declares a method and
    // carries no explicit requestMethod assertions, the first request must
    // use the fixture method.
    // The case's own first request, after any its prior calls made (SPEC §19).
    val fixtureMethod = tc.method.uppercase()
    if (fixtureMethod.isNotEmpty() && tc.assertions.none { it.type == "requestMethod" } &&
        requestMethods.size > priorRequests && requestMethods[priorRequests] != fixtureMethod
    ) {
        return TestResult(false, "Expected first request method $fixtureMethod, got ${requestMethods[priorRequests]}")
    }

    for (assertion in tc.assertions) {
        when (assertion.type) {
            "requestCount" -> {
                val expected = assertion.expected?.asInt()
                    ?: return TestResult(false, "requestCount assertion missing expected value")
                checkRequestCount(requestCount, expected)?.let { return TestResult(false, it) }
            }

            "statusCode" -> {
                val expected = assertion.expected?.asInt()
                    ?: return TestResult(false, "statusCode assertion missing expected value")
                val actual = httpStatusCode
                if (actual == null) {
                    return TestResult(false, "Expected status code $expected, but got no response")
                }
                if (actual != expected) {
                    return TestResult(false, "Expected status code $expected, got $actual")
                }
            }

            "responseStatus" -> {
                val expected = assertion.expected?.asInt()
                    ?: return TestResult(false, "responseStatus assertion missing expected value")
                val actual = httpStatusCode
                if (actual == null) {
                    return TestResult(false, "Expected response status $expected, but got no response")
                }
                if (actual != expected) {
                    return TestResult(false, "Expected response status $expected, got $actual")
                }
            }

            "responseBody" -> {
                val fieldPath = assertion.path
                val resultElement = dispatchResult.resultJson
                    ?: return TestResult(false, "responseBody.$fieldPath: no result captured from operation")
                val actual = navigateJsonPath(resultElement, fieldPath)
                    ?: return TestResult(false, "responseBody.$fieldPath: field not found in result")
                val result = compareJsonValues("responseBody.$fieldPath", assertion.expected, actual)
                if (result != null) return result
            }

            "noError" -> {
                if (notConfirmed != null) {
                    return TestResult(false, "Expected no error, got: ${notConfirmed.message}")
                }
                if (outcomeUnknown != null) {
                    return TestResult(false, "Expected no error, got: ${outcomeUnknown.message}")
                }
                if (caughtException != null) {
                    return TestResult(false, "Expected no error, got: ${caughtException.message}")
                }
            }

            // The inverse of noError, and deliberately code-agnostic. See
            // errorRaisedFailure (ErrorRaised.kt) for the contract and for why
            // the branch lives there rather than inline: no committed fixture
            // can reach its failing side, so it is unit-tested instead.
            //
            // Read from BOTH signals: every path that records caughtException
            // also sets dispatchFailed today, and the union keeps that true by
            // construction rather than by call-site discipline.
            "errorRaised" -> {
                errorRaisedFailure(dispatchFailed || caughtException != null)?.let {
                    return TestResult(false, it)
                }
            }

            "requestPath" -> {
                val requestIndex = assertion.index ?: 0
                val expected = assertion.expected?.asString()
                    ?: return TestResult(false, "requestPath assertion missing expected value")
                val idx = resolveRequestIndex(requestIndex, requestPaths.size)
                    ?: return TestResult(false, "requestPath[$requestIndex]: no request recorded at that index (${requestPaths.size} requests)")
                if (requestPaths[idx] != expected) {
                    return TestResult(false, "Expected request path \"$expected\" at index $requestIndex, got \"${requestPaths[idx]}\"")
                }
            }

            "requestQueryParam" -> {
                val requestIndex = assertion.index ?: 0
                val name = assertion.path
                val expected: Any = when (val e = assertion.expected) {
                    is JsonArray -> e.map { it.asString() ?: it.toString() }
                    null -> return TestResult(false, "requestQueryParam assertion missing expected value")
                    else -> e.asString() ?: e.toString()
                }
                val idx = resolveRequestIndex(requestIndex, requestQueries.size)
                    ?: return TestResult(false, "requestQueryParam[$requestIndex]: no request recorded at that index (${requestQueries.size} requests)")
                queryParamFailure(name, requestQueries[idx].getAll(name).orEmpty(), expected)?.let {
                    return TestResult(false, "$it at index $requestIndex")
                }
            }

            "requestMethod" -> {
                val requestIndex = assertion.index ?: 0
                val expected = assertion.expected?.asString()?.uppercase()
                    ?: return TestResult(false, "requestMethod assertion missing expected value")
                val idx = resolveRequestIndex(requestIndex, requestMethods.size)
                    ?: return TestResult(false, "requestMethod[$requestIndex]: no request recorded at that index (${requestMethods.size} requests)")
                if (requestMethods[idx] != expected) {
                    return TestResult(false, "Expected request method $expected at index $requestIndex, got ${requestMethods[idx]}")
                }
            }

            "requestBody" -> {
                // `path` names one key; empty, `expected` is the WHOLE body,
                // compared exactly, so a key the SDK added fails rather than
                // slipping past.
                val requestIndex = assertion.index ?: 0
                val key = assertion.path
                val label = if (key.isEmpty()) "requestBody[$requestIndex]" else "requestBody.$key[$requestIndex]"
                val idx = resolveRequestIndex(requestIndex, requestBodies.size)
                    ?: return TestResult(false, "$label: no request recorded at that index (${requestBodies.size} requests)")
                val body = requestBodies[idx]
                    ?: return TestResult(false, "$label: request has no JSON body")
                val actual = if (key.isEmpty()) {
                    body
                } else {
                    navigateJsonPath(body, key)
                        ?: return TestResult(false, "$label: key not present in request body")
                }
                val result = compareJsonValues(label, assertion.expected, actual)
                if (result != null) return result
            }

            "requestBodyRaw" -> {
                val requestIndex = assertion.index ?: 0
                val label = "requestBodyRaw[$requestIndex]"
                val expectedText = assertion.expected.stringOnly()
                    ?: return TestResult(false, "$label: expected must be a JSON string, got ${assertion.expected}")
                val expected = when (val encoding = assertion.encoding ?: "utf8") {
                    "utf8" -> expectedText.encodeToByteArray()
                    "base64" -> runCatching { java.util.Base64.getDecoder().decode(expectedText) }.getOrNull()
                        ?: return TestResult(false, "$label: expected is not valid base64")
                    else -> return TestResult(false, "$label: unknown encoding $encoding")
                }
                val idx = resolveRequestIndex(requestIndex, requestRawBodies.size)
                    ?: return TestResult(false, "$label: no request recorded at that index (${requestRawBodies.size} requests)")
                val actual = requestRawBodies[idx]
                if (!actual.contentEquals(expected)) {
                    return TestResult(false, "$label: expected ${expected.size} byte(s) \"${expected.decodeToString()}\", got ${actual.size} byte(s) \"${actual.decodeToString()}\"")
                }
            }

            "requestHeaderValue" -> {
                val requestIndex = assertion.index ?: 0
                val headerName = assertion.path
                val label = "requestHeaderValue $headerName[$requestIndex]"
                val expected = assertion.expected.stringOnly()
                    ?: return TestResult(false, "$label: expected must be a JSON string, got ${assertion.expected}")
                val idx = resolveRequestIndex(requestIndex, requestHeadersList.size)
                    ?: return TestResult(false, "$label: no request recorded at that index (${requestHeadersList.size} requests)")
                // Ktor headers match names case-insensitively. Content-Type
                // rides on the body, and the engine writes it as the header,
                // so the body's type is what the wire carried. The header must
                // appear exactly once (SPEC §19).
                val sent = requestHeadersList[idx].getAll(headerName).orEmpty()
                if (sent.size > 1) {
                    return TestResult(false, "$label: sent ${sent.size} times, but must appear once")
                }
                val actual = sent.firstOrNull()
                    ?: requestContentTypes[idx].takeIf { headerName.equals(HttpHeaders.ContentType, ignoreCase = true) }
                    ?: return TestResult(false, "$label: header not sent")
                if (actual != expected) {
                    return TestResult(false, "$label: expected \"$expected\", got \"$actual\"")
                }
            }

            "requestBodyAbsent" -> {
                val requestIndex = assertion.index ?: 0
                val key = assertion.path
                val idx = resolveRequestIndex(requestIndex, requestBodies.size)
                    ?: return TestResult(false, "requestBodyAbsent.$key[$requestIndex]: no request recorded at that index (${requestBodies.size} requests)")
                val body = requestBodies[idx]
                if (body != null && navigateJsonPath(body, key) != null) {
                    return TestResult(false, "requestBodyAbsent.$key[$requestIndex]: key unexpectedly present in request body")
                }
            }

            "delayBetweenRequests" -> {
                // Not all gaps are retry gaps — the download flow's final gap
                // is the redirect hop to the signed URL, which is deliberately
                // un-delayed — so those fixtures name a gap with an index. See
                // checkDelayGaps for the contract.
                checkDelayGaps(requestTimes, assertion.min.toLong(), assertion.index)
                    ?.let { return TestResult(false, it) }
            }

            "headerValue" -> {
                val headerName = assertion.path
                val expected = assertion.expected?.asString()
                    ?: return TestResult(false, "headerValue assertion missing expected value")
                when (headerName.lowercase()) {
                    "x-total-count" -> {
                        val actual = dispatchResult.totalCount?.toString()
                        if (actual != expected) {
                            return TestResult(false, "SDK meta.totalCount: expected $expected, got $actual")
                        }
                    }
                    else -> {
                        if (tc.mockResponses.isEmpty()) {
                            return TestResult(false, "Expected response header $headerName=$expected, but no mock responses defined")
                        }
                        val actual = tc.mockResponses[0].headers[headerName]
                        if (actual != expected) {
                            return TestResult(false, "Expected response header $headerName=$expected, got $actual")
                        }
                    }
                }
            }

            "errorType" -> {
                val expectedType = assertion.expected?.asString()
                    ?: return TestResult(false, "errorType assertion missing expected value")
                if (outcomeUnknown != null) {
                    return TestResult(false, "Expected error type \"$expectedType\", got the outcome-unknown error")
                }
                if (caughtException == null) {
                    return TestResult(false, "Expected error type \"$expectedType\", but got no error")
                }
                // A composite identity answers `errorType` only, and it answers
                // it from the typed `reason` rather than from `code`. `code` is
                // SPEC §6's CLOSED taxonomy, so letting a composite token
                // satisfy it would mean a fixture asserting a canonical
                // `errorCode` could be satisfied by a semantic one. The Swift
                // runner draws the same line; this is the Kotlin spelling of it.
                if (expectedType in SEMANTIC_ERROR_TYPES) {
                    val reason = (caughtException as? BasecampException.RecordingSummaryFailure)?.reason
                        ?: (caughtException as? BasecampException.FilingFailure)?.reason
                        ?: return TestResult(
                            false,
                            "Expected composite error type \"$expectedType\", got a " +
                                "${caughtException::class.simpleName} with code \"${caughtException.code}\"",
                        )
                    if (reason != expectedType) {
                        return TestResult(false, "Expected error type \"$expectedType\", got \"$reason\"")
                    }
                } else {
                    val expectedCode = CANONICAL_ERROR_TYPES[expectedType]
                        ?: return TestResult(
                            false,
                            "Unknown conformance error type \"$expectedType\" (add to CANONICAL_ERROR_TYPES)",
                        )
                    if (caughtException.code != expectedCode) {
                        return TestResult(
                            false,
                            "Expected error code \"$expectedCode\", got \"${caughtException.code}\"",
                        )
                    }
                }
            }

            "errorCode" -> {
                val expected = assertion.expected?.asString()
                    ?: return TestResult(false, "errorCode assertion missing expected value")
                // The boundary is enforced HERE as well as by the SDK. Without
                // this, the runner's half of the rule rests entirely on
                // `RecordingSummaryFailure` not putting a token in `code` — so
                // reverting that one constructor would quietly let a composite
                // identity satisfy a canonical code again.
                //
                // It is a denylist of the five, not a canonical-membership
                // check: a token in neither set still passes if it happens to
                // equal the thrown code. Stated rather than implied, because
                // the name above says "taxonomy" and this guard is narrower.
                if (expected in SEMANTIC_ERROR_TYPES) {
                    return TestResult(
                        false,
                        "\"$expected\" is a composite identity, not a SPEC §6 code: assert it as errorType",
                    )
                }
                if (notConfirmed != null) {
                    if (notConfirmed.code != expected) {
                        return TestResult(false, "Expected error code \"$expected\", got \"${notConfirmed.code}\"")
                    }
                } else if (outcomeUnknown != null) {
                    if (outcomeUnknown.code != expected) {
                        return TestResult(false, "Expected error code \"$expected\", got \"${outcomeUnknown.code}\"")
                    }
                } else if (caughtException == null) {
                    return TestResult(false, "Expected error code \"$expected\", but got no error")
                } else if (caughtException.code != expected) {
                    return TestResult(false, "Expected error code \"$expected\", got \"${caughtException.code}\"")
                }
            }

            "errorMessage" -> {
                val expected = assertion.expected?.asString()
                    ?: return TestResult(false, "errorMessage assertion missing expected value")
                if (caughtException == null) {
                    return TestResult(false, "Expected error message containing \"$expected\", but got no error")
                }
                if (expected !in (caughtException.message ?: "")) {
                    return TestResult(false, "Expected error message containing \"$expected\", got \"${caughtException.message}\"")
                }
            }

            "errorField" -> {
                val fieldPath = assertion.path
                if (outcomeUnknown != null) {
                    val actual: Any? = when (fieldPath) {
                        "idempotencyKey" -> outcomeUnknown.idempotencyKey
                        "httpStatus" -> outcomeUnknown.httpStatus
                        "retryable" -> outcomeUnknown.retryable
                        "code" -> outcomeUnknown.code
                        "message" -> outcomeUnknown.message
                        "requestId" -> outcomeUnknown.requestId
                        "hint" -> outcomeUnknown.hint
                        else -> return TestResult(false, "Unknown error field on the outcome-unknown error: $fieldPath")
                    }
                    val result = compareValues("error.$fieldPath", assertion.expected, actual)
                    if (result != null) return result
                    continue
                }
                if (caughtException == null) {
                    return TestResult(false, "Expected error field $fieldPath, but got no error")
                }
                val actual: Any? = when (fieldPath) {
                    "httpStatus" -> caughtException.httpStatus
                    "retryable" -> caughtException.retryable
                    "code" -> caughtException.code
                    "message" -> caughtException.message
                    "requestId" -> caughtException.requestId
                    "retryAfter" -> caughtException.retryAfterSeconds
                    "hint" -> caughtException.hint
                    "idempotencyKey" -> caughtException.idempotencyKey
                    "confirmationPeople.0.id" ->
                        (caughtException as? BasecampException.PeopleConfirmationRequired)?.people?.firstOrNull()?.id
                    "contentVersion" ->
                        (caughtException as? BasecampException.ContentVersionConflict)?.contentVersion
                    else -> return TestResult(false, "Unknown error field: $fieldPath")
                }
                val result = compareValues("error.$fieldPath", assertion.expected, actual)
                if (result != null) return result
            }

            "headerInjected" -> {
                val headerName = assertion.path
                val expected = assertion.expected?.asString()
                    ?: return TestResult(false, "headerInjected assertion missing expected value")
                if (requestHeadersList.isEmpty()) {
                    return TestResult(false, "Expected header $headerName=\"$expected\", but no requests were recorded")
                }
                val requestIndex = assertion.index ?: 0
                val idx = resolveRequestIndex(requestIndex, requestHeadersList.size)
                    ?: return TestResult(false, "headerInjected $headerName[$requestIndex]: no request recorded at that index (${requestHeadersList.size} requests)")
                var actual = requestHeadersList[idx][headerName]
                // Ktor stores Content-Type on the body OutgoingContent, not in headers
                if (actual == null && headerName.equals("Content-Type", ignoreCase = true)) {
                    actual = requestContentTypes[idx]
                }
                // Content-Type may include charset (e.g., "application/json; charset=UTF-8")
                val matches = if (headerName.equals("Content-Type", ignoreCase = true)) {
                    actual != null && actual.startsWith(expected, ignoreCase = true)
                } else {
                    actual == expected
                }
                if (!matches) {
                    return TestResult(false, "Expected header $headerName=\"$expected\", got \"$actual\"")
                }
            }

            "requestHeaderSame" -> {
                val label = "requestHeaderSame ${assertion.path}"
                val expected = (assertion.expected as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull
                    ?: return TestResult(false, "$label: expected must be a JSON boolean, got ${assertion.expected}")
                val otherIndex = assertion.otherIndex ?: return TestResult(false, "$label: missing otherIndex")
                checkRequestHeaderSame(
                    requestHeadersList.map { it.getAll(assertion.path).orEmpty() }, assertion.path, assertion.index, otherIndex, expected,
                )?.let { return TestResult(false, it) }
            }

            "headerPresent" -> {
                val requestIndex = assertion.index ?: 0
                val headerName = assertion.path
                val idx = resolveRequestIndex(requestIndex, requestHeadersList.size)
                    ?: return TestResult(false, "headerPresent $headerName[$requestIndex]: no request recorded at that index (${requestHeadersList.size} requests)")
                val actual = requestHeadersList[idx][headerName]
                if (actual.isNullOrEmpty()) {
                    return TestResult(false, "Expected header $headerName present on request index $idx, but it was empty or missing")
                }
            }

            "headerAbsent" -> {
                val requestIndex = assertion.index ?: 0
                val headerName = assertion.path
                val idx = resolveRequestIndex(requestIndex, requestHeadersList.size)
                    ?: return TestResult(false, "headerAbsent $headerName[$requestIndex]: no request recorded at that index (${requestHeadersList.size} requests)")
                // Use getAll (not indexed get): a present-but-empty header must
                // fail an absence assertion, same as the Go runner's Values check.
                val values = requestHeadersList[idx].getAll(headerName)
                if (!values.isNullOrEmpty()) {
                    return TestResult(false, "Expected header $headerName absent on request index $idx, got $values")
                }
            }

            "requestQueryAbsent" -> {
                checkRequestQueryAbsent(requestRawQueries, assertion.path, assertion.index ?: 0)
                    ?.let { return TestResult(false, it) }
            }

            "foreignRequestCount" -> {
                checkForeignRequestCount(synchronized(requestTimes) { foreignCount }, assertion.expected, assertion.max)
                    ?.let { return TestResult(false, it) }
            }

            "requestScheme" -> {
                val expected = assertion.expected?.asString()
                if (expected == "https" && caughtException == null) {
                    return TestResult(false, "Expected HTTPS enforcement error, but request succeeded over HTTP")
                }
            }

            // A page read must also raise on the cross-origin next link (SPEC §8
            // "Single-Page Reads", step 5). See urlOriginFailure (UrlOrigin.kt).
            // Raised reads the same union errorRaised reads.
            "urlOrigin" -> {
                urlOriginFailure(tc.tags, assertion.expected?.asString(), requestCount, dispatchFailed || caughtException != null)
                    ?.let { return TestResult(false, it) }
            }

            "responseMeta" -> {
                val fieldPath = assertion.path
                val pageMeta = dispatchResult.pageMeta
                if (pageMeta != null) {
                    if (fieldPath !in pageMeta) return TestResult(false, "Unknown page-read meta field: $fieldPath")
                    val actual = pageMeta[fieldPath]
                    // A JSON null `expected` decodes to Kotlin null, which
                    // compareValues reports as a malformed assertion, and a page
                    // read's null (no next page, no X-Total-Count) is the value
                    // under test, so it is compared here.
                    if (assertion.expected == null || assertion.expected is JsonNull) {
                        if (actual != null) return TestResult(false, "Expected meta.$fieldPath = null, got $actual")
                    } else {
                        compareValues("meta.$fieldPath", assertion.expected, actual)?.let { return it }
                    }
                    continue
                }
                val actual: Any? = when (fieldPath) {
                    "totalCount" -> dispatchResult.totalCount
                    "truncated" -> dispatchResult.truncated
                    else -> return TestResult(false, "Unknown response meta field: $fieldPath")
                }
                val result = compareValues("meta.$fieldPath", assertion.expected, actual)
                if (result != null) return result
            }

            else -> {
                return TestResult(false, "Unknown assertion type: ${assertion.type}")
            }
        }
    }

    return TestResult(true, "All assertions passed")
}

/** Compare an expected JSON value against an actual Kotlin value. */
private fun compareValues(label: String, expected: JsonElement?, actual: Any?): TestResult? {
    if (expected == null) return TestResult(false, "$label: expected value is null in assertion")
    when (expected) {
        is JsonPrimitive -> {
            if (expected.isString) {
                val exp = expected.content
                if (actual?.toString() != exp) {
                    return TestResult(false, "Expected $label = \"$exp\", got \"$actual\"")
                }
            } else if (expected.booleanOrNull != null) {
                val exp = expected.boolean
                if (actual != exp) {
                    return TestResult(false, "Expected $label = $exp, got $actual")
                }
            } else {
                val expInt = expected.intOrNull
                if (expInt != null) {
                    val actualInt = when (actual) {
                        is Int -> actual
                        is Long -> actual.toInt()
                        is Number -> actual.toInt()
                        else -> null
                    }
                    if (actualInt != expInt) {
                        return TestResult(false, "Expected $label = $expInt, got $actual")
                    }
                } else {
                    val expLong = expected.longOrNull
                    if (expLong != null) {
                        val actualLong = when (actual) {
                            is Long -> actual
                            is Int -> actual.toLong()
                            is Number -> actual.toLong()
                            else -> null
                        }
                        if (actualLong != expLong) {
                            return TestResult(false, "Expected $label = $expLong, got $actual")
                        }
                    }
                }
            }
        }
        else -> {
            if (actual?.toString() != expected.toString()) {
                return TestResult(false, "Expected $label = $expected, got $actual")
            }
        }
    }
    return null
}

/** The mock server's origin: what fixtures write as `{origin}`. */
private fun mockOrigin(tc: TestCase): String =
    Url(tc.configOverrides?.baseUrl ?: DEFAULT_RUNNER_BASE_URL).let { "${it.protocol.name}://${it.hostWithPort}" }

/** The case's literal continuation, its leading `{origin}` written as the mock server's origin. */
private fun firstContinuation(tc: TestCase): String? =
    tc.continuation?.let { if (it.startsWith("{origin}")) mockOrigin(tc) + it.removePrefix("{origin}") else it }

/**
 * A page read's responseMeta: `next` has the mock server's origin written as
 * the literal `{origin}`, so a fixture can pin the continuation without
 * knowing which origin the runner serves from.
 */
private fun pageReadMeta(tc: TestCase, page: Page<*>): Map<String, Any?> {
    val origin = mockOrigin(tc)
    val next = page.next?.let { if (it.startsWith(origin)) "{origin}" + it.removePrefix(origin) else it }
    return mapOf(
        "itemCount" to page.items.size,
        "hasNext" to page.hasNext,
        "next" to next,
        "totalCount" to page.totalCount,
    )
}

/**
 * A link case's link (SPEC §24), every `{origin}` replaced by the origin
 * the client was built with. A case without one is a fixture bug, not a skip.
 */
private fun caseLink(tc: TestCase): String {
    val link = tc.link ?: throw IllegalArgumentException("${tc.operation} needs a \"link\" field")
    val origin = (tc.configOverrides?.baseUrl ?: MOCK_ORIGIN).trimEnd('/')
    // Anywhere, not only at the start: " {origin}/…" (a leading space) must reach
    // the validator as the real origin, or its refusal would prove nothing.
    // {{foreignOrigin}} is the second mock origin, as in a mock's headers.
    return link.replace("{origin}", origin).replace("{{foreignOrigin}}", foreignOriginFor(origin))
}

/**
 * Dispatches the test operation against the SDK and returns observed metadata.
 */
private suspend fun dispatchOperation(tc: TestCase, account: AccountClient): DispatchResult {
    return when (tc.operation) {
        // Page siblings (SPEC §8, "Single-Page Reads"). The first call takes the
        // case's continuation verbatim; each follow passes the previous page's
        // next through its string form, as a caller persisting it would.
        // configOverrides.page (when positive) goes to the first call only;
        // follows carry the continuation alone.
        "ListProjectsPage" -> {
            val firstPage = tc.configOverrides?.page?.takeIf { it > 0 }
            val opts = firstPage?.let { ListProjectsPageOptions(page = it) }
            val ro = requestOptionsOf(tc)
            var result = account.projects.listPage(opts, firstContinuation(tc), ro)
            repeat(tc.followNext) {
                val next = result.next ?: return@repeat
                result = account.projects.listPage(continuation = next.toString(), requestOptions = ro)
            }
            DispatchResult(pageMeta = pageReadMeta(tc, result))
        }

        // q comes from the case's queryParams when it names one, else null: given
        // a continuation, a page read needs no q (the continuation carries it);
        // with neither, the SDK throws a usage error before any request.
        "SearchPage" -> {
            val q = tc.queryParams?.get("q")?.let { it.asString() ?: it.toString() }
            val firstPage = tc.configOverrides?.page?.takeIf { it > 0 }
            val opts = firstPage?.let { SearchPageOptions(page = it) }
            val ro = requestOptionsOf(tc)
            var result = account.search.searchPage(q, opts, firstContinuation(tc), ro)
            repeat(tc.followNext) {
                val next = result.next ?: return@repeat
                result = account.search.searchPage(continuation = next.toString(), requestOptions = ro)
            }
            DispatchResult(pageMeta = pageReadMeta(tc, result))
        }

        "GetPersonProgressPage" -> {
            val personId = tc.pathParams.longParam("personId")
            val firstPage = tc.configOverrides?.page?.takeIf { it > 0 }
            val opts = firstPage?.let { GetPersonProgressPageOptions(page = it) }
            val ro = requestOptionsOf(tc)
            var result = account.reports.personProgressPage(personId, opts, firstContinuation(tc), ro)
            repeat(tc.followNext) {
                val next = result.events.next ?: return@repeat
                result = account.reports.personProgressPage(personId, continuation = next.toString(), requestOptions = ro)
            }
            DispatchResult(pageMeta = pageReadMeta(tc, result.events) + ("personId" to result.person.id))
        }

        "ListProjects" -> {
            val maxItems = tc.configOverrides?.maxItems
            val page = tc.configOverrides?.page
            // A page of 0 or less is forwarded too: the SDK, not the runner,
            // must leave it off the walk's first request (SPEC §8).
            val opts = if ((maxItems != null && maxItems > 0) || page != null) {
                ListProjectsOptions(maxItems = maxItems, page = page)
            } else null
            val result = account.projects.list(opts, requestOptions = requestOptionsOf(tc))
            DispatchResult(
                totalCount = result.meta.totalCount,
                truncated = result.meta.truncated,
                resultJson = summarizeProjects(result),
            )
        }

        "Search" -> {
            val result = account.search.search(q = SEARCH_QUERY)
            DispatchResult(resultJson = summarizeSearch(result))
        }

        "GetProject" -> {
            val projectId = tc.pathParams.longParam("projectId")
            val project = account.projects.get(projectId, requestOptions = requestOptionsOf(tc))
            val resultJson = Json.encodeToJsonElement(Project.serializer(), project)
            DispatchResult(resultJson = resultJson)
        }

        "ListRecentProjects" -> {
            val recentProjects = account.projects.listRecentProjects()
            DispatchResult(resultJson = summarizeProjects(recentProjects))
        }

        "JoinProject" -> {
            account.projects.joinProject(tc.pathParams.longParam("projectId"))
            DispatchResult()
        }

        "RecordProjectVisit" -> {
            account.projects.recordProjectVisit(tc.pathParams.longParam("projectId"))
            DispatchResult()
        }

        "ListPings" -> {
            DispatchResult(resultJson = summarizePings(account.pings.list()))
        }

        "CreatePing" -> {
            val rb = tc.requestBody
            val ping = account.pings.create(
                CreatePingBody(
                    userIds = rb?.get("user_ids")?.jsonArray?.map { it.jsonPrimitive.long } ?: emptyList(),
                    newGroup = rb?.get("new_group")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(Ping.serializer(), ping))
        }

        "AttachmentsUpload" -> {
            val rb = tc.requestBody
            val uploaded = account.attachments.upload(
                rb.stringParam("data").encodeToByteArray(),
                rb.stringParam("filename"),
                contentType = rb?.get("contentType")?.jsonPrimitive?.contentOrNull,
                requestOptions = requestOptionsOf(tc),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(UploadedAttachment.serializer(), uploaded))
        }

        "UploadDirectUpload" -> {
            val rb = tc.requestBody
            account.attachments.uploadDirectUpload(
                tc.pathParams.stringParam("attachableSgid"),
                rb.stringParam("data").encodeToByteArray(),
                rb.stringParam("contentType"),
                requestOptions = requestOptionsOf(tc),
            )
            DispatchResult()
        }

        "CreateDirectUpload" -> {
            val blob = tc.requestBody?.get("blob")?.jsonObject ?: JsonObject(emptyMap())
            val created = account.attachments.createDirectUpload(CreateDirectUploadBody(blob = blob), requestOptions = requestOptionsOf(tc))
            DispatchResult(resultJson = Json.encodeToJsonElement(CreateDirectUploadResponseContent.serializer(), created))
        }

        "CreateEmbed" -> {
            val embed = account.embeds.create(CreateEmbedBody(url = tc.requestBody.stringParam("url")))
            DispatchResult(resultJson = Json.encodeToJsonElement(Embed.serializer(), embed))
        }

        "ListHillChartVersions" -> {
            val result = account.hillCharts.listVersions(tc.pathParams.longParam("todosetId"))
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        // A key the fixture omits stays null and `?.let` keeps it off the wire,
        // so an empty fixture body posts {}.
        "CreateHillChartVersion" -> {
            val rb = tc.requestBody
            val version = account.hillCharts.createVersion(
                tc.pathParams.longParam("todosetId"),
                CreateHillChartVersionBody(
                    description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                    dots = rb?.get("dots")?.jsonArray?.map { element -> element.jsonObject },
                    subscriptions = rb?.get("subscriptions")?.jsonArray
                        ?.map { element -> element.jsonPrimitive.long },
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(HillChartVersion.serializer(), version))
        }

        "GetHillChartVersion" -> {
            val version = account.hillCharts.getVersion(
                tc.pathParams.longParam("todosetId"),
                tc.pathParams.longParam("versionId"),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(HillChartVersion.serializer(), version))
        }

        "ListDoors" -> {
            val doors = account.doors.list(tc.pathParams.longParam("bucketId"))
            DispatchResult(resultJson = JsonArray(doors.map { Json.encodeToJsonElement(Door.serializer(), it) }))
        }

        "GetDoor" -> {
            val door = account.doors.get(tc.pathParams.longParam("doorId"))
            DispatchResult(resultJson = Json.encodeToJsonElement(Door.serializer(), door))
        }

        // The fixture's door object is the payload as written; a key it omits
        // never reaches the wire.
        "CreateDoor" -> {
            val rb = tc.requestBody
            val door = account.doors.create(
                tc.pathParams.longParam("bucketId"),
                CreateDoorBody(
                    door = rb?.get("door")?.jsonObject ?: error("CreateDoor fixture needs a door"),
                    visibleToClients = rb?.get("visible_to_clients")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(Door.serializer(), door))
        }

        "UpdateDoor" -> {
            val rb = tc.requestBody
            val door = account.doors.update(
                tc.pathParams.longParam("doorId"),
                UpdateDoorBody(
                    door = rb?.get("door")?.jsonObject,
                    visibleToClients = rb?.get("visible_to_clients")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(Door.serializer(), door))
        }

        "DeleteDoor" -> {
            account.doors.delete(tc.pathParams.longParam("doorId"))
            DispatchResult()
        }

        "GetRecording" -> {
            val recording = account.recordings.get(tc.pathParams.longParam("recordingId"))
            DispatchResult(resultJson = Json.encodeToJsonElement(Recording.serializer(), recording))
        }

        "GetEmbed" -> {
            val embed = account.embeds.get(tc.pathParams.stringParam("sgid"))
            DispatchResult(resultJson = Json.encodeToJsonElement(Embed.serializer(), embed))
        }

        "GetTemplateLibraryTodolists" -> {
            DispatchResult(resultJson = summarizeTemplateLibraryTodolists(account.templates.getLibraryTodolists()))
        }

        "GetTemplateLibraryCardTables" -> {
            DispatchResult(resultJson = summarizeTemplateLibraryCardTables(account.templates.getLibraryCardTables()))
        }

        "CreateTemplateLibraryCardTable" -> {
            val rb = tc.requestBody
            val cardTable = account.templates.createLibraryCardTable(
                CreateTemplateLibraryCardTableBody(name = rb.stringParam("name")),
            )
            DispatchResult(resultJson = summarizeCardTable(cardTable))
        }

        "CreateTemplateLibraryTodolist" -> {
            val rb = tc.requestBody
            val todolist = account.templates.createLibraryTodolist(
                CreateTemplateLibraryTodolistBody(
                    name = rb.stringParam("name"),
                    description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                ),
            )
            DispatchResult(resultJson = summarizeTodolist(todolist))
        }

        "CreateTemplatification" -> {
            val rb = tc.requestBody
            val templatification = account.templates.createTemplatification(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("recordingId"),
                CreateTemplatificationBody(
                    templateName = rb?.get("template_name")?.jsonPrimitive?.contentOrNull,
                    copyComments = rb?.get("copy_comments")?.jsonPrimitive?.booleanOrNull,
                    copyAssignments = rb?.get("copy_assignments")?.jsonPrimitive?.booleanOrNull,
                    moveCardsToTriage = rb?.get("move_cards_to_triage")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult(resultJson = summarizeTemplatification(templatification))
        }

        "GetTemplatification" -> {
            val templatification = account.templates.getTemplatification(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("recordingId"),
                tc.pathParams.longParam("templatificationId"),
            )
            DispatchResult(resultJson = summarizeTemplatification(templatification))
        }

        "CreateTemplateLibraryCopy" -> {
            val rb = tc.requestBody
            val libraryCopy = account.templates.createLibraryCopy(
                CreateTemplateLibraryCopyBody(
                    templateRecordingId = rb.longParam("template_recording_id"),
                    destinationParentId = rb?.get("destination_parent_id")?.jsonPrimitive?.longOrNull,
                    destinationProjectId = rb?.get("destination_project_id")?.jsonPrimitive?.longOrNull,
                    addingPeopleConfirmed = rb?.get("adding_people_confirmed")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult(resultJson = summarizeTemplateLibraryCopy(libraryCopy))
        }

        "CreateProjectFromTemplate" -> {
            val rb = tc.requestBody
            val construction = account.templates.createProject(
                tc.pathParams.longParam("templateId"),
                CreateProjectFromTemplateBody(
                    project = buildJsonObject {
                        put("name", rb.stringParam("name"))
                        rb?.get("description")?.let { put("description", it) }
                        rb?.get("start_date")?.let { put("start_date", it) }
                    },
                ),
            )
            DispatchResult(
                resultJson = buildJsonObject {
                    put("id", construction.id)
                    put("status", construction.status.value)
                },
            )
        }

        "GetTemplateLibraryCopy" -> {
            val libraryCopy = account.templates.getLibraryCopy(tc.pathParams.longParam("copyId"))
            DispatchResult(resultJson = summarizeTemplateLibraryCopy(libraryCopy))
        }

        "PollEvents" -> {
            val page = account.eventFeed.pollEvents(PollEventsOptions(since = "now"))
            DispatchResult(resultJson = summarizeEventFeedPage(page))
        }

        "PollInbox" -> {
            val page = account.eventFeed.pollInbox(PollInboxOptions(since = "now"))
            DispatchResult(resultJson = summarizeInboxPage(page))
        }

        "CreateStreamTicket" -> {
            val ticket = account.eventFeed.createStreamTicket()
            DispatchResult(resultJson = buildJsonObject {
                put("ticket", ticket.ticket)
                put("expires_in", ticket.expiresIn)
                put("url", ticket.url)
            })
        }

        "CreateProject" -> {
            val name = tc.requestBody.stringParam("name")
            account.projects.create(CreateProjectBody(name = name), requestOptions = requestOptionsOf(tc))
            DispatchResult()
        }

        "UpdateProject" -> {
            val projectId = tc.pathParams.longParam("projectId")
            val name = tc.requestBody.stringParam("name")
            account.projects.update(projectId, UpdateProjectBody(name = name), requestOptions = requestOptionsOf(tc))
            DispatchResult()
        }

        "TrashProject" -> {
            val projectId = tc.pathParams.longParam("projectId")
            account.projects.trash(projectId, requestOptions = requestOptionsOf(tc))
            DispatchResult()
        }

        "ListTodos" -> {
            val todolistId = tc.pathParams.longParam("todolistId")
            val result = account.todos.list(todolistId)
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        "UpdateTodo" -> {
            val todoId = tc.pathParams.longParam("todoId")
            val rb = tc.requestBody
            account.todos.update(todoId, UpdateTodoBody(
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                assigneeIds = rb?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                completionSubscriberIds = rb?.get("completion_subscriber_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
                dueOn = rb?.get("due_on")?.jsonPrimitive?.contentOrNull,
                startsOn = rb?.get("starts_on")?.jsonPrimitive?.contentOrNull,
                repetitionScheduleAttributes = rb?.get("repetition_schedule_attributes")?.jsonObject,
            ), requestOptionsOf(tc))
            DispatchResult()
        }

        // Raw single POST, no read-before-write. Presence-bearing: only the keys
        // the fixture carries may reach the wire, so an absent participant_ids,
        // url or highlighted must not become [] / "" / false on the wire, while
        // an explicit empty must be sent.
        // `url`, `highlighted` and `status` are the three #641 members. The
        // write spelling is `url`; `join_url` is read-only and BC3 drops it from
        // a write body without complaining.
        "CreateScheduleEntry" -> {
            val scheduleId = tc.pathParams.longParam("scheduleId")
            val rb = tc.requestBody
            account.schedules.createEntry(scheduleId, CreateScheduleEntryBody(
                summary = tc.requestBody.stringParam("summary"),
                startsAt = tc.requestBody.stringParam("starts_at"),
                endsAt = tc.requestBody.stringParam("ends_at"),
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                participantIds = rb?.get("participant_ids")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long },
                allDay = rb?.get("all_day")?.jsonPrimitive?.booleanOrNull,
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
                url = rb?.get("url")?.jsonPrimitive?.contentOrNull,
                highlighted = rb?.get("highlighted")?.jsonPrimitive?.booleanOrNull,
                status = rb?.get("status")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "ReplaceScheduleEntry" -> {
            val entryId = tc.pathParams.longParam("entryId")
            val rb = tc.requestBody
            account.schedules.replaceEntry(entryId, ReplaceScheduleEntryBody(
                summary = rb?.get("summary")?.jsonPrimitive?.contentOrNull,
                startsAt = tc.requestBody.stringParam("starts_at"),
                endsAt = tc.requestBody.stringParam("ends_at"),
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                participantIds = rb?.get("participant_ids")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long },
                allDay = rb?.get("all_day")?.jsonPrimitive?.booleanOrNull,
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
                url = rb?.get("url")?.jsonPrimitive?.contentOrNull,
                highlighted = rb?.get("highlighted")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): the updateEntry
        // composite, a read that only refuses a recurring entry, then one PUT
        // of the fields the caller set. A null argument is not sent; an
        // explicit "", emptyList() or false is.
        "UpdateScheduleEntry" -> {
            val entryId = tc.pathParams.longParam("entryId")
            val rb = tc.requestBody
            account.schedules.updateEntry(
                entryId,
                summary = rb?.get("summary")?.jsonPrimitive?.contentOrNull,
                startsAt = rb?.get("starts_at")?.jsonPrimitive?.contentOrNull,
                endsAt = rb?.get("ends_at")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                allDay = rb?.get("all_day")?.jsonPrimitive?.booleanOrNull,
                participantIds = rb?.get("participant_ids")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long },
                url = rb?.get("url")?.jsonPrimitive?.contentOrNull,
                highlighted = rb?.get("highlighted")?.jsonPrimitive?.booleanOrNull,
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
            )
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): exercises the edit
        // block by assigning each fixture key onto the same-named
        // ScheduleEntryFields member, so a key the fixture omits is never
        // assigned and stays off the wire.
        "EditScheduleEntry" -> {
            val entryId = tc.pathParams.longParam("entryId")
            val rb = tc.requestBody
            val entry = account.schedules.editEntry(entryId, requestOptionsOf(tc)) {
                rb?.get("summary")?.jsonPrimitive?.contentOrNull?.let { summary = it }
                rb?.get("starts_at")?.jsonPrimitive?.contentOrNull?.let { startsAt = it }
                rb?.get("ends_at")?.jsonPrimitive?.contentOrNull?.let { endsAt = it }
                rb?.get("description")?.jsonPrimitive?.contentOrNull?.let { description = it }
                rb?.get("all_day")?.jsonPrimitive?.booleanOrNull?.let { allDay = it }
                rb?.get("participant_ids")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long }
                    ?.let { participantIds = it }
                rb?.get("notify")?.jsonPrimitive?.booleanOrNull?.let { notify = it }
                rb?.get("url")?.jsonPrimitive?.contentOrNull?.let { url = it }
                rb?.get("highlighted")?.jsonPrimitive?.booleanOrNull?.let { highlighted = it }
            }
            DispatchResult(resultJson = Json.encodeToJsonElement(ScheduleEntry.serializer(), entry))
        }

        // One PUT of the fields the caller set.
        "UpdateCard" -> {
            val cardId = tc.pathParams.longParam("cardId")
            val rb = tc.requestBody
            account.cards.update(
                cardId,
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                dueOn = rb?.get("due_on")?.jsonPrimitive?.contentOrNull,
                assigneeIds = rb?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull ?: false,
            )
            DispatchResult()
        }

        // Raw single PUT, no read-before-write.
        "UpdateCardVerbatim" -> {
            val cardId = tc.pathParams.longParam("cardId")
            val rb = tc.requestBody
            account.cards.updateVerbatim(cardId, UpdateCardBody(
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                dueOn = rb?.get("due_on")?.jsonPrimitive?.contentOrNull,
                assigneeIds = rb?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult()
        }

        "CreateCard" -> {
            val columnId = tc.pathParams.longParam("columnId")
            val rb = tc.requestBody
            account.cards.create(columnId, CreateCardBody(
                title = rb.stringParam("title"),
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                dueOn = rb?.get("due_on")?.jsonPrimitive?.contentOrNull,
                assigneeIds = rb?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): exercises the edit
        // block by assigning each fixture key onto the corresponding
        // TodoFields member. The result is what edit returned: the PUT's
        // answer, or the read when the block assigned nothing.
        "EditTodo" -> {
            val todoId = tc.pathParams.longParam("todoId")
            val rb = tc.requestBody
            val todo = account.todos.edit(todoId, requestOptionsOf(tc)) {
                rb?.get("content")?.jsonPrimitive?.content?.let { content = it }
                rb?.get("description")?.jsonPrimitive?.content?.let { description = it }
                rb?.get("assignee_ids")?.jsonArray?.let { arr -> assigneeIds = arr.map { it.jsonPrimitive.long } }
                rb?.get("completion_subscriber_ids")?.jsonArray?.let { arr -> completionSubscriberIds = arr.map { it.jsonPrimitive.long } }
                rb?.get("due_on")?.jsonPrimitive?.content?.let { dueOn = it }
                rb?.get("starts_on")?.jsonPrimitive?.content?.let { startsOn = it }
                rb?.get("notify")?.jsonPrimitive?.booleanOrNull?.let { notify = it }
                rb?.get("repetition_schedule_attributes")?.jsonObject?.let { repetitionScheduleAttributes = it }
            }
            DispatchResult(resultJson = Json.encodeToJsonElement(Todo.serializer(), todo))
        }

        // Synthetic scenario key: the block changes the seeded assignee list in
        // place, through a cast, appending each fixture id, and never assigns
        // it. edit finds the change against a copy of the seed.
        "EditTodoInPlace" -> {
            val todoId = tc.pathParams.longParam("todoId")
            val appended = tc.requestBody?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long }.orEmpty()
            val todo = account.todos.edit(todoId, requestOptionsOf(tc)) {
                @Suppress("UNCHECKED_CAST")
                (assigneeIds as MutableList<Long>).addAll(appended)
            }
            DispatchResult(resultJson = Json.encodeToJsonElement(Todo.serializer(), todo))
        }

        "ReplaceTodo" -> {
            val todoId = tc.pathParams.longParam("todoId")
            val rb = tc.requestBody
            account.todos.replace(todoId, ReplaceTodoBody(
                content = tc.requestBody.stringParam("content"),
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                assigneeIds = rb?.get("assignee_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                completionSubscriberIds = rb?.get("completion_subscriber_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                notify = rb?.get("notify")?.jsonPrimitive?.booleanOrNull,
                dueOn = rb?.get("due_on")?.jsonPrimitive?.contentOrNull,
                startsOn = rb?.get("starts_on")?.jsonPrimitive?.contentOrNull,
                repetitionScheduleAttributes = rb?.get("repetition_schedule_attributes")?.jsonObject,
            ))
            DispatchResult()
        }

        // Decode-only read of the polymorphic route. The result is the decoded
        // Todolist re-serialized, so the fixture's responseBody assertions
        // (name, description, type, groups_url / group_position_url) read the
        // SDK's own model rather than the raw body: a decoder that yields
        // nothing fails here instead of silently returning it.
        //
        // One arm, both variants. BC3 renders a group through
        // todolists/_todolist.json.jbuilder, so a group IS a Todolist —
        // discriminated by group_position_url standing in for groups_url,
        // never by the type string, which is "Todolist" either way (#544).
        "GetTodolistOrGroup" -> {
            val id = tc.pathParams.longParam("id")
            val todolist = account.todolists.get(id)
            DispatchResult(resultJson = Json.encodeToJsonElement(Todolist.serializer(), todolist))
        }

        // The group list decodes into an array of that same flat shape.
        // Dispatch convention (documented in the fixture): the runner returns
        // the FIRST decoded element as the result, so the responseBody
        // assertions read element 0. An empty decode has no element 0 — fail
        // loudly rather than report a missing field.
        "ListTodolistGroups" -> {
            val todolistId = tc.pathParams.longParam("todolistId")
            val groups = account.todolistGroups.list(todolistId)
            val first = groups.firstOrNull()
                ?: error(
                    "ListTodolistGroups decoded an empty list; the responseBody " +
                        "assertions read the first element"
                )
            DispatchResult(
                totalCount = groups.meta.totalCount,
                truncated = groups.meta.truncated,
                resultJson = Json.encodeToJsonElement(Todolist.serializer(), first),
            )
        }

        // Synthetic scenario key (not a wire operation, which is
        // UpdateTodolistOrGroup): the update composite, one PUT of the fields
        // the caller set. The same key covers the todolist-group variant.
        "UpdateTodolist" -> {
            val id = tc.pathParams.longParam("id")
            val rb = tc.requestBody
            account.todolists.update(id, UpdateTodolistBody(
                name = rb?.get("name")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                trackTodolist = rb?.get("track_todolist")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): exercises the edit
        // block by assigning each fixture key onto the corresponding
        // TodolistFields member.
        "EditTodolist" -> {
            val id = tc.pathParams.longParam("id")
            val rb = tc.requestBody
            val todolist = account.todolists.edit(id, requestOptionsOf(tc)) {
                rb?.get("name")?.jsonPrimitive?.content?.let { name = it }
                rb?.get("description")?.jsonPrimitive?.content?.let { description = it }
                rb?.get("track_todolist")?.jsonPrimitive?.booleanOrNull?.let { trackTodolist = it }
            }
            DispatchResult(resultJson = Json.encodeToJsonElement(Todolist.serializer(), todolist))
        }

        // Raw single PUT, no read-before-write: name is required, and an
        // unset description goes out as an explicit "" (explicitClears).
        "ReplaceTodolist" -> {
            val id = tc.pathParams.longParam("id")
            val rb = tc.requestBody
            account.todolists.replace(id, UpdateTodolistOrGroupBody(
                name = tc.requestBody.stringParam("name"),
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                trackTodolist = rb?.get("track_todolist")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): the update composite,
        // one PUT of the fields the caller set.
        "UpdateDocument" -> {
            val documentId = tc.pathParams.longParam("documentId")
            val rb = tc.requestBody
            account.documents.update(documentId, UpdateDocumentBody(
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                contentVersion = rb?.get("content_version")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "UpdateMessage" -> {
            val rb = tc.requestBody
            account.messages.update(tc.pathParams.longParam("messageId"), UpdateMessageBody(
                subject = rb?.get("subject")?.jsonPrimitive?.contentOrNull,
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                categoryId = rb?.get("category_id")?.jsonPrimitive?.let {
                    if (it.isString && it.content.isEmpty()) IdChange.Clear else IdChange.To(it.long)
                },
                contentVersion = rb?.get("content_version")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        // Synthetic scenario key (not a wire operation): exercises the edit
        // block by assigning each fixture key onto the corresponding
        // DocumentFields member.
        "EditDocument" -> {
            val documentId = tc.pathParams.longParam("documentId")
            val rb = tc.requestBody
            val document = account.documents.edit(documentId, requestOptionsOf(tc)) {
                rb?.get("title")?.jsonPrimitive?.content?.let { title = it }
                rb?.get("content")?.jsonPrimitive?.content?.let { content = it }
            }
            DispatchResult(resultJson = Json.encodeToJsonElement(Document.serializer(), document))
        }

        // Raw single PUT, no read-before-write: an unset title or description
        // stays off the wire, and Basecamp keeps it.
        "UpdateCloudFile" -> {
            val rb = tc.requestBody
            account.cloudFiles.updateCloudFile(tc.pathParams.longParam("cloudFileId"), UpdateCloudFileBody(
                url = rb.stringParam("url"),
                service = rb.stringParam("service"),
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "UpdateGoogleDocument" -> {
            val rb = tc.requestBody
            account.googleDocuments.updateGoogleDocument(tc.pathParams.longParam("googleDocumentId"), UpdateGoogleDocumentBody(
                url = rb.stringParam("url"),
                documentType = GoogleDocumentType.of(rb.stringParam("document_type")),
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "ReplaceDocument" -> {
            val documentId = tc.pathParams.longParam("documentId")
            val rb = tc.requestBody
            account.documents.replace(documentId, ReplaceDocumentBody(
                title = rb?.get("title")?.jsonPrimitive?.contentOrNull,
                content = rb?.get("content")?.jsonPrimitive?.contentOrNull,
                contentVersion = rb?.get("content_version")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "CreateTodo" -> {
            val todolistId = tc.pathParams.longParam("todolistId")
            val content = tc.requestBody.stringParam("content")
            account.todos.create(todolistId, CreateTodoBody(content = content), requestOptions = requestOptionsOf(tc))
            DispatchResult()
        }

        "ListTodosetTodos" -> {
            val bucketId = tc.pathParams.longParam("bucketId")
            val todosetId = tc.pathParams.longParam("todosetId")
            account.todos.listTodosetTodos(bucketId, todosetId)
            DispatchResult()
        }

        "CreateTodosetTodo" -> {
            val bucketId = tc.pathParams.longParam("bucketId")
            val todosetId = tc.pathParams.longParam("todosetId")
            val content = tc.requestBody.stringParam("content")
            account.todos.createTodosetTodo(bucketId, todosetId, CreateTodosetTodoBody(content = content))
            DispatchResult()
        }

        "CompleteTodo" -> {
            account.todos.complete(tc.pathParams.longParam("todoId"))
            DispatchResult()
        }

        "Subscribe" -> {
            account.subscriptions.subscribe(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "ListMyBookmarks" -> {
            account.bookmarks.listMyBookmarks()
            DispatchResult()
        }

        "ListMyAssignmentsByProject" -> {
            account.myAssignments.listMyAssignmentsByProject()
            DispatchResult()
        }

        "ListMyAssigningsByProject" -> {
            account.myAssignments.listMyAssigningsByProject()
            DispatchResult()
        }

        "ListMyOverdueAssignings" -> {
            account.myAssignments.listMyOverdueAssignings()
            DispatchResult()
        }

        "ListMyCompletedAssignings" -> {
            account.myAssignments.listMyCompletedAssignings()
            DispatchResult()
        }

        "ListMyCompletedAssignments" -> {
            account.myAssignments.listMyCompletedAssignments()
            DispatchResult()
        }

        // By-project lists page by an opaque cursor, so there is no first page to pin.
        "ListMyAssignmentsByProjectPage" -> {
            val ro = requestOptionsOf(tc)
            var result = account.myAssignments.listMyAssignmentsByProjectPage(firstContinuation(tc), ro)
            repeat(tc.followNext) {
                val next = result.next ?: return@repeat
                result = account.myAssignments.listMyAssignmentsByProjectPage(next.toString(), ro)
            }
            DispatchResult(pageMeta = pageReadMeta(tc, result))
        }

        "ListMyDrafts" -> {
            account.drafts.listMyDrafts()
            DispatchResult()
        }

        "GetMyNote" -> {
            account.myNotes.getMyNote()
            DispatchResult()
        }

        "PrioritizeAssignment" -> {
            account.myAssignments.prioritizeAssignment(PrioritizeAssignmentBody(id = tc.requestBody.longParam("id")))
            DispatchResult()
        }

        "DeprioritizeAssignment" -> {
            account.myAssignments.deprioritizeAssignment(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "ReorderUpNext" -> {
            account.myAssignments.reorderUpNext(
                ReorderUpNextBody(
                    sourceId = tc.requestBody.longParam("source_id"),
                    position = tc.requestBody.longParam("position").toInt(),
                )
            )
            DispatchResult()
        }

        "GetCalendar" -> {
            account.calendars.getCalendar(tc.pathParams.longParam("calendarId"))
            DispatchResult()
        }

        "UpdateBoost" -> {
            account.boosts.update(tc.pathParams.longParam("boostId"), UpdateBoostBody(content = tc.requestBody.stringParam("content")))
            DispatchResult()
        }

        "UpdateCalendar" -> {
            val cal = tc.requestBody?.get("calendar")?.jsonObject ?: JsonObject(emptyMap())
            account.calendars.updateCalendar(tc.pathParams.longParam("calendarId"), UpdateCalendarBody(calendar = cal))
            DispatchResult()
        }

        "UpdateMyNote" -> {
            val note = tc.requestBody?.get("note")?.jsonObject ?: JsonObject(emptyMap())
            account.myNotes.updateMyNote(UpdateMyNoteBody(note = note))
            DispatchResult()
        }

        "UpdateProjectClientAccess" -> {
            val rb = tc.requestBody
            val result = account.people.updateProjectClientAccess(
                tc.pathParams.longParam("projectId"),
                UpdateProjectClientAccessBody(
                    grant = rb?.get("grant")?.jsonArray?.map { it.jsonPrimitive.long },
                    revoke = rb?.get("revoke")?.jsonArray?.map { it.jsonPrimitive.long },
                    create = rb?.get("create")?.jsonArray?.map { it.jsonObject },
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(ProjectAccessResult.serializer(), result))
        }

        "EnableProjectClients" -> {
            val enablement = account.people.enableProjectClients(tc.pathParams.longParam("projectId"))
            DispatchResult(resultJson = Json.encodeToJsonElement(ProjectClientEnablement.serializer(), enablement))
        }

        "DisableProjectClients" -> {
            val enablement = account.people.disableProjectClients(tc.pathParams.longParam("projectId"))
            DispatchResult(resultJson = Json.encodeToJsonElement(ProjectClientEnablement.serializer(), enablement))
        }

        // SPEC §24 link siblings: the case's link, `{origin}` resolved to the
        // client's base URL, constructed as the operation's typed link value.
        // Each forwards the case's request options, as its id-addressed arm would.
        "GetBookmarkByLink" -> {
            val status = account.bookmarks.getBookmarkByLink(BookmarkLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult(resultJson = Json.encodeToJsonElement(BookmarkStatus.serializer(), status))
        }

        "BookmarkReadableByLink" -> {
            account.bookmarks.bookmarkReadableByLink(BookmarkLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult()
        }

        "DeleteBookmarkByLink" -> {
            account.bookmarks.deleteBookmarkByLink(BookmarkLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult()
        }

        "CreateBubbleUpByLink" -> {
            account.bubbleUps.createBubbleUpByLink(
                BubbleUpLink(caseLink(tc)),
                CreateBubbleUpBody(at = tc.requestBody?.get("at")?.jsonPrimitive?.contentOrNull),
                requestOptionsOf(tc),
            )
            DispatchResult()
        }

        "MarkReadableReadByLink" -> {
            account.myNotifications.markReadableReadByLink(UnreadLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult()
        }

        "UnsubscribeByLink" -> {
            account.subscriptions.unsubscribeByLink(SubscriptionLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult()
        }

        "CompleteTodoByLink" -> {
            account.todos.completeByLink(TodoCompletionLink(caseLink(tc)), requestOptionsOf(tc))
            DispatchResult()
        }

        "GetBookmark" -> {
            account.bookmarks.getBookmark(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "CreateBookmark" -> {
            account.bookmarks.createBookmark(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "DeleteBookmark" -> {
            account.bookmarks.deleteBookmark(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "GetBubbleUp" -> {
            account.bubbleUps.getBubbleUp(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "CreateBubbleUp" -> {
            val rb = tc.requestBody
            account.bubbleUps.createBubbleUp(
                tc.pathParams.longParam("recordingId"),
                CreateBubbleUpBody(
                    at = rb?.get("at")?.jsonPrimitive?.contentOrNull,
                ),
            )
            DispatchResult()
        }

        "DeleteBubbleUp" -> {
            account.bubbleUps.deleteBubbleUp(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "SpotlightRecording" -> {
            account.recordings.spotlight(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "UnspotlightRecording" -> {
            account.recordings.unspotlight(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "ListFolders" -> {
            account.folders.listFolders()
            DispatchResult()
        }

        "GetFolder" -> {
            account.folders.getFolder(tc.pathParams.longParam("folderId"))
            DispatchResult()
        }

        "CreateFolder" -> {
            val rb = tc.requestBody
            account.folders.createFolder(
                CreateFolderBody(
                    name = rb?.get("name")?.jsonPrimitive?.contentOrNull,
                    projectIds = rb?.get("project_ids")?.jsonArray?.map { it.jsonPrimitive.long },
                )
            )
            DispatchResult()
        }

        "UpdateFolder" -> {
            account.folders.updateFolder(
                tc.pathParams.longParam("folderId"),
                UpdateFolderBody(name = tc.requestBody.stringParam("name")),
            )
            DispatchResult()
        }

        "DeleteFolder" -> {
            account.folders.deleteFolder(tc.pathParams.longParam("folderId"))
            DispatchResult()
        }

        "GetTimesheetEntry" -> {
            val entryId = tc.pathParams.longParam("timesheetEntryId")
                .let { if (it != 0L) it else tc.pathParams.longParam("entryId") }
            account.timesheets.get(entryId)
            DispatchResult()
        }

        "DestroyTimesheetEntry" -> {
            val entryId = tc.pathParams.longParam("timesheetEntryId")
                .let { if (it != 0L) it else tc.pathParams.longParam("entryId") }
            account.timesheets.destroy(entryId)
            DispatchResult()
        }

        "CreateTimesheetEntry" -> {
            val recordingId = tc.pathParams.longParam("recordingId")
            val date = tc.requestBody.stringParam("date")
            val hours = tc.requestBody.stringParam("hours")
            val description = tc.requestBody?.get("description")?.jsonPrimitive?.contentOrNull
            account.timesheets.create(recordingId,
                CreateTimesheetEntryBody(date = date, hours = hours, description = description))
            DispatchResult()
        }

        "UpdateTimesheetEntry" -> {
            val entryId = tc.pathParams.longParam("entryId")
                .let { if (it != 0L) it else tc.pathParams.longParam("timesheetEntryId") }
            val date = tc.requestBody?.get("date")?.jsonPrimitive?.contentOrNull
            val hours = tc.requestBody?.get("hours")?.jsonPrimitive?.contentOrNull
            val description = tc.requestBody?.get("description")?.jsonPrimitive?.contentOrNull
            account.timesheets.update(entryId,
                UpdateTimesheetEntryBody(date = date, hours = hours, description = description))
            DispatchResult()
        }

        "GetProjectTimeline" -> {
            val projectId = tc.pathParams.longParam("projectId")
            account.timeline.projectTimeline(projectId)
            DispatchResult()
        }

        "GetProgressReport" -> {
            account.reports.progress(
                GetProgressReportOptions(
                    date = tc.queryParams?.get("date")?.asString(),
                    since = tc.queryParams?.get("since")?.asString(),
                    until = tc.queryParams?.get("until")?.asString(),
                ),
            )
            DispatchResult()
        }

        "GetPersonProgress" -> {
            val personId = tc.pathParams.longParam("personId")
            account.reports.personProgress(personId)
            DispatchResult()
        }

        // The window is fixed here rather than read from the case, which
        // predates the requestQueryParam assertion. Both bounds are required, so
        // the call cannot be made without them.
        //
        // Until #635 this operation returned a bare JsonElement, so Kotlin
        // enforced no contract on it at all — a case here would have passed
        // against any body. It now decodes into GetUpcomingScheduleResponseContent, whose
        // members are @Serializable data classes, so a missing required key
        // raises MissingFieldException and fails the case.
        "GetUpcomingSchedule" -> {
            val upcoming = account.reports.upcoming(UPCOMING_WINDOW_START, UPCOMING_WINDOW_END)
            DispatchResult(resultJson = summarizeUpcoming(upcoming))
        }

        "GetProjectTimesheet" -> {
            val projectId = tc.pathParams.longParam("projectId")
            account.timesheets.forProject(projectId)
            DispatchResult()
        }

        "ListWebhooks" -> {
            val bucketId = tc.pathParams.longParam("bucketId")
            account.webhooks.list(bucketId)
            DispatchResult()
        }

        "CreateWebhook" -> {
            val bucketId = tc.pathParams.longParam("bucketId")
            val payloadUrl = tc.requestBody!!["payload_url"]!!.jsonPrimitive.content
            val types = tc.requestBody!!["types"]!!.jsonArray.map { it.jsonPrimitive.content }
            account.webhooks.create(bucketId,
                CreateWebhookBody(payloadUrl = payloadUrl, types = types))
            DispatchResult()
        }

        "GetTool" -> {
            val toolId = tc.pathParams.longParam("toolId")
            account.tools.get(toolId)
            DispatchResult()
        }

        "CreateTool" -> {
            val bucketId = tc.pathParams!!["bucketId"]!!.jsonPrimitive.long
            val toolType = tc.requestBody!!["tool_type"]!!.jsonPrimitive.content
            val title = tc.requestBody?.get("title")?.jsonPrimitive?.contentOrNull
            account.tools.create(bucketId, CreateToolBody(toolType = toolType, title = title))
            DispatchResult()
        }

        "EnableTool" -> {
            val toolId = tc.pathParams.longParam("toolId")
            account.tools.enable(toolId)
            DispatchResult()
        }

        "GetEverythingMessages" -> {
            account.everything.everythingMessages()
            DispatchResult()
        }

        "GetEverythingComments" -> {
            account.everything.everythingComments()
            DispatchResult()
        }

        "GetEverythingCheckins" -> {
            account.everything.everythingCheckins()
            DispatchResult()
        }

        "GetEverythingForwards" -> {
            account.everything.everythingForwards()
            DispatchResult()
        }

        "GetEverythingFiles" -> {
            account.everything.everythingFiles()
            DispatchResult()
        }

        "GetEverythingOverdueTodos" -> {
            account.everything.everythingOverdueTodos()
            DispatchResult()
        }

        "GetEverythingOverdueCards" -> {
            account.everything.everythingOverdueCards()
            DispatchResult()
        }

        "GetEverythingOpenTodos" -> {
            account.everything.everythingOpenTodos()
            DispatchResult()
        }

        "GetEverythingCompletedTodos" -> {
            account.everything.everythingCompletedTodos()
            DispatchResult()
        }

        "GetEverythingUnassignedTodos" -> {
            account.everything.everythingUnassignedTodos()
            DispatchResult()
        }

        "GetEverythingNoDueDateTodos" -> {
            account.everything.everythingNoDueDateTodos()
            DispatchResult()
        }

        "GetEverythingOpenCards" -> {
            account.everything.everythingOpenCards()
            DispatchResult()
        }

        "GetEverythingCompletedCards" -> {
            account.everything.everythingCompletedCards()
            DispatchResult()
        }

        "GetEverythingUnassignedCards" -> {
            account.everything.everythingUnassignedCards()
            DispatchResult()
        }

        "GetEverythingNoDueDateCards" -> {
            account.everything.everythingNoDueDateCards()
            DispatchResult()
        }

        "GetEverythingNotNowCards" -> {
            account.everything.everythingNotNowCards()
            DispatchResult()
        }

        "DownloadURL" -> {
            // Construct an absolute URL the SDK will accept. downloadURL
            // rewrites the scheme+host to the configured baseUrl, so the
            // synthetic host here is never actually hit — only tc.path
            // matters for mock routing. Same shape as the Go runner.
            account.downloadURL("https://storage.3.basecamp.com" + tc.path)
            DispatchResult()
        }

        "UploadsDownload" -> {
            val uploadId = tc.pathParams.longParam("uploadId")
            account.uploads.download(uploadId)
            DispatchResult()
        }

        // The SPEC §18 recording-summary composite. The projection is serialized
        // whole rather than flattened: every field the fixture asserts is a
        // top-level key or one hop into a nested identity, and this runner's
        // navigator resolves both, so nothing is lost by handing over the model.
        "RecordingsSummarize" -> {
            val summary = account.recordings.summarize(
                RecordingRef(
                    bucketId = tc.pathParams.longParam("bucketId"),
                    recordingId = tc.pathParams.longParam("recordingId"),
                    eventType = tc.pathParams.stringParam("eventType"),
                    recordingType = tc.pathParams.stringParam("recordingType"),
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(RecordingSummary.serializer(), summary))
        }

        "RecordingsMoveAndWait" -> {
            val filing = account.recordings.moveAndWait(
                tc.pathParams.longParam("recordingId"),
                com.basecamp.sdk.generated.services.MoveRecordingBody(
                    filingDestinationId = tc.requestBody.longParam("filing_destination_id"),
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(com.basecamp.sdk.generated.models.Filing.serializer(), filing))
        }

        "RecordingsCopyAndWait" -> {
            val filing = account.recordings.copyAndWait(
                tc.pathParams.longParam("recordingId"),
                com.basecamp.sdk.generated.services.CopyRecordingBody(
                    filingDestinationId = tc.requestBody.longParam("filing_destination_id"),
                ),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(com.basecamp.sdk.generated.models.Filing.serializer(), filing))
        }

        "CommentsCreateWithMentions" -> {
            val rb = tc.requestBody
            val comment = account.comments.createWithMentions(
                tc.pathParams.longParam("recordingId"),
                rb.stringParam("content"),
                rb?.get("mentions")?.jsonArray?.map { it.jsonPrimitive.long }.orEmpty(),
            )
            DispatchResult(resultJson = Json.encodeToJsonElement(Comment.serializer(), comment))
        }

        // Presence-bearing, like ReplaceScheduleEntry: a key the fixture omits
        // stays null and `?.let` keeps it off the wire, so an unaddressed
        // description carries forward while an explicit "" is sent and clears.
        "CreateUpload" -> {
            val rb = tc.requestBody
            val upload = account.uploads.create(tc.pathParams.longParam("vaultId"), CreateUploadBody(
                attachableSgid = rb.stringParam("attachable_sgid"),
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                baseName = rb?.get("base_name")?.jsonPrimitive?.contentOrNull,
                subscriptions = rb?.get("subscriptions")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long },
                visibleToClients = rb?.get("visible_to_clients")?.jsonPrimitive?.booleanOrNull,
            ))
            DispatchResult(resultJson = Json.encodeToJsonElement(Upload.serializer(), upload))
        }

        "CreateUploadVersion" -> {
            val uploadId = tc.pathParams.longParam("uploadId")
            val rb = tc.requestBody
            account.uploads.createVersion(uploadId, CreateUploadVersionBody(
                attachableSgid = tc.requestBody.stringParam("attachable_sgid"),
                baseName = rb?.get("base_name")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
                notify = rb?.get("notify")?.jsonPrimitive?.contentOrNull,
                subscriptions = rb?.get("subscriptions")?.jsonArray
                    ?.map { element -> element.jsonPrimitive.long },
            ))
            DispatchResult()
        }

        "UpdateUpload" -> {
            val uploadId = tc.pathParams.longParam("uploadId")
            val rb = tc.requestBody
            account.uploads.update(uploadId, UpdateUploadBody(
                baseName = rb?.get("base_name")?.jsonPrimitive?.contentOrNull,
                description = rb?.get("description")?.jsonPrimitive?.contentOrNull,
            ))
            DispatchResult()
        }

        "ListUploadVersions" -> {
            val uploadId = tc.pathParams.longParam("uploadId")
            val result = account.uploads.listVersions(uploadId)
            // ListResult<T> delegates to List<T>, so it IS the item list.
            DispatchResult(resultJson = summarizeUploadVersions(result))
        }

        "ListForwards" -> {
            val inboxId = tc.pathParams.longParam("inboxId")
            val result = account.forwards.list(inboxId)
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        // #588: nine flat spellings bc3 only draws bucket-scoped. Each pins the
        // bucketId segment on the wire — the segment whose absence made them 404.
        "ListChatbots" -> {
            val result = account.campfires.listChatbots(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("campfireId"),
            )
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        "GetChatbot" -> {
            account.campfires.getChatbot(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("campfireId"),
                tc.pathParams.longParam("chatbotId"),
            )
            DispatchResult()
        }

        "CreateChatbot" -> {
            account.campfires.createChatbot(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("campfireId"),
                CreateChatbotBody(
                    serviceName = tc.requestBody.stringParam("service_name"),
                    commandUrl = tc.requestBody.stringParam("command_url"),
                ),
            )
            DispatchResult()
        }

        "UpdateChatbot" -> {
            account.campfires.updateChatbot(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("campfireId"),
                tc.pathParams.longParam("chatbotId"),
                UpdateChatbotBody(
                    serviceName = tc.requestBody.stringParam("service_name"),
                    commandUrl = tc.requestBody.stringParam("command_url"),
                ),
            )
            DispatchResult()
        }

        "DeleteChatbot" -> {
            account.campfires.deleteChatbot(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("campfireId"),
                tc.pathParams.longParam("chatbotId"),
            )
            DispatchResult()
        }

        "ListClientApprovals" -> {
            val result = account.clientApprovals.list(tc.pathParams.longParam("bucketId"))
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        "ListClientCorrespondences" -> {
            val result = account.clientCorrespondences.list(tc.pathParams.longParam("bucketId"))
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        "ListClientReplies" -> {
            val result = account.clientReplies.list(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("recordingId"),
            )
            DispatchResult(totalCount = result.meta.totalCount, truncated = result.meta.truncated)
        }

        "GetClientReply" -> {
            account.clientReplies.get(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("recordingId"),
                tc.pathParams.longParam("replyId"),
            )
            DispatchResult()
        }

        "RepositionTodolistGroup" -> {
            val groupId = tc.pathParams.longParam("groupId")
            account.todolistGroups.reposition(
                groupId,
                RepositionTodolistGroupBody(
                    position = tc.requestBody.longParam("position").toInt(),
                    parentId = tc.requestBody?.get("parent_id")?.jsonPrimitive?.longOrNull,
                ),
            )
            DispatchResult()
        }

        "CreateTodolistGroup" -> {
            account.todolistGroups.create(
                tc.pathParams.longParam("todolistId"),
                CreateTodolistGroupBody(
                    name = tc.requestBody.stringParam("name"),
                    color = tc.requestBody?.get("color").stringOnly(),
                ),
            )
            DispatchResult()
        }

        "UpdateTodolistGroup" -> {
            account.todolistGroups.update(
                tc.pathParams.longParam("bucketId"),
                tc.pathParams.longParam("todolistId"),
                tc.pathParams.longParam("groupId"),
                UpdateTodolistGroupBody(
                    color = tc.requestBody.stringParam("color"),
                    name = tc.requestBody?.get("name").stringOnly(),
                ),
            )
            DispatchResult()
        }

        "CreateTodolist" -> {
            account.todolists.create(
                tc.pathParams.longParam("todosetId"),
                CreateTodolistBody(
                    name = tc.requestBody.stringParam("name"),
                    description = tc.requestBody?.get("description").stringOnly(),
                    trackTodolist = tc.requestBody?.get("track_todolist")?.jsonPrimitive?.booleanOrNull,
                ),
            )
            DispatchResult()
        }

        "RepositionTodolist" -> {
            account.todolists.reposition(
                tc.pathParams.longParam("todolistId"),
                RepositionTodolistBody(
                    position = tc.requestBody.longParam("position").toInt(),
                    showCompleted = tc.requestBody?.get("show_completed")?.jsonPrimitive?.booleanOrNull,
                    parentId = tc.requestBody?.get("parent_id")?.jsonPrimitive?.longOrNull,
                ),
            )
            DispatchResult()
        }

        "UncompleteTodo" -> {
            account.todos.uncomplete(tc.pathParams.longParam("todoId"))
            DispatchResult()
        }

        "RepositionTodo" -> {
            account.todos.reposition(
                tc.pathParams.longParam("todoId"),
                RepositionTodoBody(
                    position = tc.requestBody.longParam("position").toInt(),
                    parentId = tc.requestBody?.get("parent_id")?.jsonPrimitive?.longOrNull,
                ),
            )
            DispatchResult()
        }

        "TrashRecording" -> {
            account.recordings.trash(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "ArchiveRecording" -> {
            account.recordings.archive(tc.pathParams.longParam("recordingId"))
            DispatchResult()
        }

        "MarkAsRead" -> {
            account.myNotifications.markAsRead(
                MarkAsReadBody(readables = tc.requestBody!!.getValue("readables").jsonArray.map { it.jsonPrimitive.content }),
            )
            DispatchResult()
        }

        "UngroupTodolistGroup" -> {
            account.todolistGroups.ungroupTodolistGroup(
                tc.pathParams.longParam("todolistId"),
                tc.pathParams.longParam("groupId"),
                tc.queryParams?.takeIf { "parent_id" in it }
                    ?.let { UngroupTodolistGroupOptions(parentId = it.longParam("parent_id")) },
            )
            DispatchResult()
        }

        "AssignCard" -> {
            account.cards.assign(
                tc.pathParams.longParam("cardId"),
                AssignCardBody(assigneeId = tc.requestBody.stringParam("assignee_id")),
            )
            DispatchResult()
        }

        "GetMyNotificationSettings" -> {
            account.myNotifications.myNotificationSettings()
            DispatchResult()
        }

        "UpdateMyNotificationSettings" -> {
            account.myNotifications.updateMyNotificationSettings(
                UpdateMyNotificationSettingsBody(sortPingsFirst = tc.requestBody?.get("sort_pings_first")?.jsonPrimitive?.booleanOrNull ?: true),
            )
            DispatchResult()
        }

        "EnableMyNotifications" -> {
            account.myNotifications.enableMyNotifications()
            DispatchResult()
        }

        "DisableMyNotifications" -> {
            account.myNotifications.disableMyNotifications()
            DispatchResult()
        }

        "SnoozeMyNotifications" -> {
            account.myNotifications.snoozeMyNotifications(
                SnoozeMyNotificationsBody(duration = tc.requestBody.longParam("duration").toInt()),
            )
            DispatchResult()
        }

        "GetNavigationPings" -> {
            account.internal.navigationPings()
            DispatchResult()
        }

        "GetNavigationAssignments" -> {
            account.internal.navigationAssignments()
            DispatchResult()
        }

        "CreateDevice" -> {
            account.internal.createDevice(
                CreateDeviceBody(
                    name = tc.requestBody.stringParam("name"),
                    token = tc.requestBody.stringParam("token"),
                    platform = DevicePlatform(tc.requestBody.stringParam("platform")),
                    uuid = tc.requestBody.stringParam("uuid"),
                ),
            )
            DispatchResult()
        }

        "GetDevice" -> {
            account.internal.device(tc.pathParams.longParam("deviceId"))
            DispatchResult()
        }

        "UpdateDevice" -> {
            account.internal.updateDevice(
                tc.pathParams.longParam("deviceId"),
                UpdateDeviceBody(token = tc.requestBody.stringParam("token")),
            )
            DispatchResult()
        }

        "DeleteDevice" -> {
            account.internal.deleteDevice(tc.pathParams.longParam("deviceId"))
            DispatchResult()
        }

        "CreateReply" -> {
            account.internal.createReply(
                tc.pathParams.longParam("recordingId"),
                CreateReplyBody(content = tc.requestBody.stringParam("content")),
            )
            DispatchResult()
        }

        "ListProjectsDirectory" -> {
            account.projects.listProjectsDirectory()
            DispatchResult()
        }

        "GetHome" -> {
            account.projects.home()
            DispatchResult()
        }

        "GetMatchingPingGroups" -> {
            val groups = account.pings.matchingPingGroups(listOf(1049715915L, 1049715916L))
            DispatchResult(resultJson = Json.encodeToJsonElement(GetMatchingPingGroupsResponseContent.serializer(), groups))
        }

        "ListProjectAutocompletables" -> {
            account.people.listProjectAutocompletables(
                tc.pathParams.longParam("projectId"),
                ListProjectAutocompletablesOptions(
                    peopleScope = "team_users",
                    includeGroups = true,
                    excludeAgents = true,
                    mentionable = true,
                ),
            )
            DispatchResult()
        }

        "ListPingAutocompletables" -> {
            account.pings.listPingAutocompletables()
            DispatchResult()
        }

        // Same fixed window as GetUpcomingSchedule, for the same reason.
        "GetMyUpcomingSchedule" -> {
            account.reports.myUpcomingSchedule(UPCOMING_WINDOW_START, UPCOMING_WINDOW_END)
            DispatchResult()
        }

        // SPEC §18 "Merged Upcoming Schedule": the window comes from the case,
        // since the bad-window case's refusal is what it tests. queryParams.time_zone
        // is the composite's argument, which it sends on its read.
        "ReportsUpcomingMerged" -> {
            val merged = account.reports.upcomingMerged(
                tc.windowParam("window_starts_on"), tc.windowParam("window_ends_on"), tc.timeZoneParam())
            DispatchResult(resultJson = summarizeMergedUpcoming(merged))
        }

        "ReportsMyUpcomingScheduleMerged" -> {
            val merged = account.reports.myUpcomingScheduleMerged(
                tc.windowParam("window_starts_on"), tc.windowParam("window_ends_on"), tc.timeZoneParam())
            DispatchResult(resultJson = summarizeMergedUpcoming(merged))
        }

        else ->
            throw UnsupportedOperationException("Unknown operation: ${tc.operation}")
    }
}

// --- Helpers ---

/**
 * Normalizes a mock response body for SDK compatibility.
 *
 * Conformance test fixtures may wrap arrays in objects (e.g., `{"projects": [...]}`),
 * but the Kotlin SDK's list operations expect a raw JSON array. When the body is
 * a JSON object with a single key whose value is an array, unwrap it.
 *
 * Success bodies only: an error body with one array-valued key is the unwrapped
 * field map (`{"payload_url": ["is invalid"]}`), and unwrapping it would rewrite
 * the fixture on the wire.
 *
 * And only where the operation responds with an array: an object response whose
 * one member present is an array (`{"unreads": []}` from GetNavigationPings,
 * with `recents` absent) is already the wire shape, and unwrapping it hands the
 * object decoder a list. [respondsWithArray] is null when openapi.json names no
 * response schema, which keeps the unwrap.
 */
internal fun normalizeBody(body: JsonElement, status: Int?, respondsWithArray: Boolean?): JsonElement {
    if (respondsWithArray != false && (status ?: 200) < 400 && body is JsonObject && body.size == 1) {
        val value = body.values.first()
        if (value is JsonArray) return value
    }
    return body
}

/** openapi.json, read once; the runner's working directory is `kotlin/`. */
private val responseShapes by lazy { SchemaWalker("../openapi.json") }

/**
 * Resolves a per-request assertion index (0-based; negative = from the end)
 * against the number of recorded requests. Null when out of range.
 */
internal fun resolveRequestIndex(index: Int, size: Int): Int? {
    val resolved = if (index < 0) size + index else index
    return if (resolved in 0 until size) resolved else null
}

/** Extracts a request's outgoing content as a parsed JSON object, or null. */
private fun parseRequestBody(body: io.ktor.http.content.OutgoingContent): JsonObject? {
    val text = when (body) {
        is TextContent -> body.text
        is OutgoingContent.ByteArrayContent -> body.bytes().decodeToString()
        else -> null
    }
    return text?.takeIf { it.isNotBlank() }
        ?.let { runCatching { Json.parseToJsonElement(it) }.getOrNull() } as? JsonObject
}

private fun JsonObject?.longParam(key: String): Long {
    if (this == null) return 0L
    val element = this[key] ?: return 0L
    return when {
        // `JsonPrimitive.long` does not look at `isString`, so a quoted
        // "2085958499" would read as a number — the same conflation the
        // assertion side already guards against. A path param is a number or it
        // is not one.
        element is JsonPrimitive && !element.isString -> element.long
        else -> 0L
    }
}

private fun JsonObject?.stringParam(key: String): String {
    if (this == null) return ""
    val element = this[key] ?: return ""
    return when (element) {
        is JsonPrimitive -> element.content
        else -> ""
    }
}

private fun JsonElement.asInt(): Int? = when (this) {
    is JsonPrimitive -> intOrNull ?: longOrNull?.toInt()
    else -> null
}

/** A JSON string's content; null for anything else, a number or boolean included, rather than its text. */
private fun JsonElement?.stringOnly(): String? = (this as? JsonPrimitive)?.takeIf { it.isString }?.content

private fun JsonElement.asString(): String? = when (this) {
    is JsonPrimitive -> content
    else -> null
}

/**
 * Navigates a dot-separated path through a JsonElement: object keys, and arrays
 * by numeric segment — `creator.id`, `assignees.0.id` — the way the Go, Ruby and
 * Python runners' dig do, so a fixture can pin a nested identity rather than
 * only a top-level scalar. A bare key still reads top-level.
 */
private fun navigateJsonPath(element: JsonElement, path: String): JsonElement? {
    var current = element
    for (key in path.split(".")) {
        current = when (val node = current) {
            is JsonObject -> node[key] ?: return null
            is JsonArray -> {
                val index = key.toIntOrNull() ?: return null
                node.getOrNull(index) ?: return null
            }
            else -> return null
        }
    }
    return current
}

/** Compare two JsonElements for equality (handles large integers). */
private fun compareJsonValues(label: String, expected: JsonElement?, actual: JsonElement): TestResult? {
    if (expected == null) return TestResult(false, "$label: expected value is null in assertion")
    if (expected is JsonPrimitive && actual is JsonPrimitive) {
        // Compare as long to preserve large integer precision. `longOrNull` does
        // not look at `isString`, so the guard has to: without it the quoted
        // "1069479345" and the bare 1069479345 compare equal, and a fixture
        // pinning a string would be satisfied by a number (and the reverse). The
        // Go runner cannot conflate them — it switches on the expected value's
        // Go type — and this projection now carries both shapes side by side
        // (`updated_at` a string, `campfire_id` a number).
        val expLong = if (expected.isString) null else expected.longOrNull
        val actLong = if (actual.isString) null else actual.longOrNull
        if (expLong != null && actLong != null) {
            if (expLong != actLong) {
                return TestResult(false, "Expected $label = $expLong, got $actLong")
            }
            return null
        }
        // Two RFC 3339 timestamps compare as instants, so a fixture can pin a
        // time without making any one language's rendering the contract:
        // "2024-01-20T15:30:00.000-06:00" and "2024-01-20T21:30:00Z" agree. The
        // Go runner does the same; a value that is not a timestamp falls through
        // to the exact comparison below.
        if (expected.isString && actual.isString) {
            val expInstant = parseRfc3339(expected.content)
            val actInstant = parseRfc3339(actual.content)
            if (expInstant != null && actInstant != null) {
                if (expInstant != actInstant) {
                    return TestResult(
                        false,
                        "Expected $label = ${expected.content} (as an instant), got ${actual.content}",
                    )
                }
                return null
            }
        }
    }
    if (expected != actual) {
        return TestResult(false, "Expected $label = $expected, got $actual")
    }
    return null
}

/**
 * Parses an RFC 3339 timestamp into the instant it names, or null when the
 * string is not one. `java.time` is the parser because this runner is a JVM
 * program; the SDK itself carries timestamps as strings and never needs one.
 */
private fun parseRfc3339(value: String): java.time.Instant? =
    runCatching { java.time.OffsetDateTime.parse(value).toInstant() }.getOrNull()
