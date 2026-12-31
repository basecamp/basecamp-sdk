package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.ScheduleEntry
import com.basecamp.sdk.generated.services.ReplaceScheduleEntryPartialBody

/**
 * A schedule entry's writable state, the receiver of the
 * [SchedulesService.editEntry] block.
 *
 * Every field starts as the value the GET read, so the block can inspect it:
 * [url] from the read's **`join_url`** (never its `url`, which is the entry's
 * own API URL) and [participantIds] from its `participants`. Only the fields
 * the block assigns are sent. Tracking is by assignment, not by comparing
 * with the read: assigning the value the GET returned (`url = url`) still
 * sends it, and a field the block leaves alone stays off the wire, so
 * Basecamp keeps it.
 *
 * Seeding does not record anything: a Kotlin property initializer assigns
 * the backing field directly rather than going through the custom setter.
 * A [participantIds] list changed in place, through a cast to `MutableList`
 * or from Java, is sent too: it is compared with a copy of its seed taken
 * before the block.
 */
class ScheduleEntryFields internal constructor(
    summary: String,
    startsAt: String,
    endsAt: String,
    description: String,
    allDay: Boolean,
    seedParticipantIds: List<Long>?,
    seedUrl: String?,
    seedHighlighted: Boolean?,
) {
    /** The keys the block assigned, in their wire spelling. */
    private val addressedKeys: MutableSet<String> = mutableSetOf()

    /** A copy of the seeded participants, so a change made in place is found. */
    private val seedParticipantIdsCopy: List<Long>? = seedParticipantIds?.toList()

    /** Plain-text summary. Assign `""` to clear — the entry then reads back as "Untitled". */
    var summary: String = summary
        set(value) {
            addressedKeys.add(SUMMARY)
            field = value
        }

    /**
     * Start of the entry, as read. BC3 renders a bare date (`"2026-06-05"`)
     * for an all-day entry and a full timestamp otherwise, so this stays a
     * `String`.
     */
    var startsAt: String = startsAt
        set(value) {
            addressedKeys.add(STARTS_AT)
            field = value
        }

    /** End of the entry, as read. See [startsAt]. */
    var endsAt: String = endsAt
        set(value) {
            addressedKeys.add(ENDS_AT)
            field = value
        }

    /** Rich text description (HTML). Assign `""` to clear. */
    var description: String = description
        set(value) {
            addressedKeys.add(DESCRIPTION)
            field = value
        }

    /** Whether the entry spans whole days. */
    var allDay: Boolean = allDay
        set(value) {
            addressedKeys.add(ALL_DAY)
            field = value
        }

    /**
     * The entry's participants, seeded from the read's `participants`.
     * Assign `emptyList()` to remove everyone.
     */
    var participantIds: List<Long>? = seedParticipantIds?.toMutableList()
        set(value) {
            addressedKeys.add(PARTICIPANT_IDS)
            field = value
        }

    /** The entry's join link, seeded from the read's `join_url`. Assign `""` to drop the link. */
    var url: String? = seedUrl
        set(value) {
            addressedKeys.add(URL)
            field = value
        }

    /** Whether the entry is highlighted, seeded from the read. Assign `false` to remove the highlight. */
    var highlighted: Boolean? = seedHighlighted
        set(value) {
            addressedKeys.add(HIGHLIGHTED)
            field = value
        }

    /**
     * Whether to notify participants. A directive rather than state, so
     * nothing in the read seeds it and it starts null. It is sent only when
     * `true`, and only beside a field the block assigned: a block that sets
     * only this sends nothing. Basecamp acts on the key's presence, not its
     * value, so `false` or null is never sent.
     */
    var notify: Boolean? = null

    /** Whether the block assigned [key]. */
    private fun isAddressed(key: String): Boolean = key in addressedKeys

    /**
     * The body of what the block assigned: an unassigned field is null, so it
     * stays off the wire. A null assigned to a list or string is sent as its
     * empty value, which is what clearing it means; a null assigned to a
     * boolean has no such spelling and is refused rather than dropped.
     * [notify] is a directive, not a field: sent only when `true`.
     */
    internal fun assignedBody(): ReplaceScheduleEntryPartialBody = ReplaceScheduleEntryPartialBody(
        summary = summary.takeIf { isAddressed(SUMMARY) },
        startsAt = startsAt.takeIf { isAddressed(STARTS_AT) },
        endsAt = endsAt.takeIf { isAddressed(ENDS_AT) },
        description = description.takeIf { isAddressed(DESCRIPTION) },
        allDay = allDay.takeIf { isAddressed(ALL_DAY) },
        participantIds = if (isAddressed(PARTICIPANT_IDS) || participantIds != seedParticipantIdsCopy) {
            participantIds ?: emptyList()
        } else {
            null
        },
        url = if (isAddressed(URL)) url ?: "" else null,
        highlighted = if (isAddressed(HIGHLIGHTED)) highlighted ?: throw nullBoolean(HIGHLIGHTED) else null,
        notify = if (notify == true) true else null,
    )

    private fun nullBoolean(key: String) = BasecampException.Usage(
        message = "schedule entry $key must be true or false, not null",
        hint = "$key is a boolean with no empty value, and a null would leave it off the wire " +
            "rather than state it. Assign true or false, or leave the member alone.",
    )

    private companion object {
        const val SUMMARY = "summary"
        const val STARTS_AT = "starts_at"
        const val ENDS_AT = "ends_at"
        const val DESCRIPTION = "description"
        const val ALL_DAY = "all_day"
        const val PARTICIPANT_IDS = "participant_ids"
        const val URL = "url"
        const val HIGHLIGHTED = "highlighted"
    }
}

/**
 * Schedules service with [updateEntry] and [editEntry] on top of the
 * generated surface (`getEntry`, `replaceEntry`, `createEntry`,
 * `listEntries`, ...).
 *
 * Basecamp keeps every field an update leaves out (basecamp/bc3#15113), so
 * [updateEntry] is one PUT of the fields the caller set, and [editEntry] is a
 * GET and a PUT of the fields its block assigned. Both send through the same
 * wire operation as `replaceEntry` (`ReplaceScheduleEntry`), so hooks observe
 * it, not a synthetic composite. `replaceEntry` writes the whole writable
 * state: it requires both bounds and sends an unset summary, description or
 * all-day flag as cleared.
 *
 * An explicitly *empty* value is a clear: `participantIds = emptyList()`
 * removes everyone, `url = ""` drops the join link, `highlighted = false`
 * removes the highlight, `description = ""` clears the description.
 *
 * ## Non-recurring entries only
 *
 * `ensure_non_recurring_event` 302-redirects both `show` and `update` for a
 * recurring entry to one of its occurrences. No SDK follows a write's
 * redirect (SPEC §13 "Redirect Handling"), so `replaceEntry` on a recurring
 * entry surfaces the 302 as an api error. The client follows the GET's
 * same-origin redirect, so what [updateEntry] and [editEntry] read for a
 * recurring entry is one occurrence: each refuses a read carrying a
 * `recurrenceSchedule`, or another entry's id, with [BasecampException.Usage]
 * before the block runs or a PUT is sent. Use `getEntryOccurrence` to read
 * one occurrence.
 */
class SchedulesService(client: AccountClient) :
    com.basecamp.sdk.generated.services.SchedulesService(client) {

    /**
     * Sets the given fields on a schedule entry in one PUT. A null argument is
     * not sent, so Basecamp keeps that field; an explicit `""`, `emptyList()`
     * or `false` is sent and clears it. [notify] is sent only when `true`:
     * Basecamp acts on the key's presence, so a sent `false` would do what
     * `true` does.
     *
     * It reads the entry first (revalidating, as [editEntry] does), only to
     * refuse a recurring entry, or a read answering for another entry, before
     * the PUT (see the class docs): Basecamp answers a recurring entry's PUT
     * with a redirect no SDK follows. Nothing from the read is written; the
     * PUT carries only what was set.
     *
     * @param entryId The entry ID
     * @param summary New summary (null = keep current)
     * @param startsAt New start, a date or timestamp (null = keep current)
     * @param endsAt New end, a date or timestamp (null = keep current)
     * @param description New description (null = keep current, `""` clears)
     * @param allDay New all-day flag (null = keep current)
     * @param participantIds Replaces participants (null = keep current, `emptyList()` clears)
     * @param url New join link (null = keep current, `""` clears)
     * @param highlighted New highlight (null = keep current, `false` removes)
     * @param notify Notify participants: sent only when `true` (`false` and null are not sent)
     */
    suspend fun updateEntry(
        entryId: Long,
        summary: String? = null,
        startsAt: String? = null,
        endsAt: String? = null,
        description: String? = null,
        allDay: Boolean? = null,
        participantIds: List<Long>? = null,
        url: String? = null,
        highlighted: Boolean? = null,
        notify: Boolean? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): ScheduleEntry {
        val entry = getEntry(entryId, requestOptions = requestOptions.forEditRead())
        refuseAnotherEntrysRead(entryId, entry, "updateEntry")
        return replaceEntryPartial(
            entryId,
            ReplaceScheduleEntryPartialBody(
                summary = summary,
                startsAt = startsAt,
                endsAt = endsAt,
                description = description,
                allDay = allDay,
                participantIds = participantIds,
                url = url,
                highlighted = highlighted,
                notify = if (notify == true) true else null,
            ),
            requestOptions = requestOptions,
        )
    }

    /**
     * Edits a schedule entry through a block: GETs the current entry, runs the
     * block with its writable state ([ScheduleEntryFields]) as receiver, and
     * PUTs only the fields the block assigned, even one assigned the value the
     * read returned. A field the block leaves alone is not sent, so Basecamp
     * keeps it. A block that assigns nothing sends no PUT, and `editEntry`
     * returns the entry it read. If the block throws, nothing is written.
     *
     * ```kotlin
     * account.schedules.editEntry(entryId) {
     *     summary = "🚨 $summary"
     *     description = "" // clears the description
     * }
     *
     * account.schedules.editEntry(entryId) {
     *     if (url?.startsWith("https://meet.example.com/") == true) url = ""
     * }
     * ```
     *
     * A recurring entry, or a read answering for another entry, is refused
     * before the block runs (see the class docs).
     */
    suspend fun editEntry(entryId: Long, block: ScheduleEntryFields.() -> Unit): ScheduleEntry =
        editEntry(entryId, RequestOptions.Default, block)

    /**
     * [editEntry] carrying [requestOptions] to both of its calls, the GET and
     * the PUT. Options come before the block so the trailing-lambda form stays.
     */
    suspend fun editEntry(
        entryId: Long,
        requestOptions: RequestOptions,
        block: ScheduleEntryFields.() -> Unit,
    ): ScheduleEntry {
        val entry = getEntry(entryId, requestOptions = requestOptions.forEditRead())
        refuseAnotherEntrysRead(entryId, entry, "editEntry")
        val body = fieldsFromEntry(entry).apply(block).assignedBody()
        // notify is a directive, not stored state: it rides along with a
        // stored field and never by itself decides that edit writes.
        return if (body.copy(notify = null) == ReplaceScheduleEntryPartialBody()) {
            entry
        } else {
            replaceEntryPartial(entryId, body, requestOptions = requestOptions)
        }
    }

    /**
     * Stops [composite] ([updateEntry] or [editEntry]) before it writes, or its
     * block sees, a read that is not [entryId]'s own state. A recurring entry's GET follows bc3's same-origin redirect to
     * one of its occurrences, whose fields belong to that occurrence, and a
     * read answering for another id was not addressed by this call.
     */
    private fun refuseAnotherEntrysRead(entryId: Long, entry: ScheduleEntry, composite: String) {
        // Recurrence first: the occurrence renders its own id, so a recurring
        // entry's read fails both checks and is named for what it is.
        if (entry.recurrenceSchedule != null) {
            throw BasecampException.Usage(
                "Schedule entry $entryId recurs; $composite serves non-recurring entries only",
                hint = "Read one occurrence with getEntryOccurrence, and change it with replaceEntryOccurrence.",
            )
        }
        if (entry.id != entryId) {
            throw BasecampException.Usage(
                "The read of schedule entry $entryId answered for entry ${entry.id}; $composite " +
                    "writes only the entry it read",
                hint = "Use replaceEntry to write the entry deliberately.",
            )
        }
    }

    /**
     * Seeds the block's fields from a fetched entry: the bounds as their wire
     * strings, never parsed and re-rendered; `url` from `joinUrl`; the
     * participants' ids.
     */
    private fun fieldsFromEntry(entry: ScheduleEntry): ScheduleEntryFields = ScheduleEntryFields(
        summary = entry.summary,
        startsAt = entry.startsAt.wireValue,
        endsAt = entry.endsAt.wireValue,
        description = entry.description ?: "",
        allDay = entry.allDay,
        seedParticipantIds = entry.participants?.map { it.id },
        seedUrl = entry.joinUrl,
        seedHighlighted = entry.highlighted,
    )
}
