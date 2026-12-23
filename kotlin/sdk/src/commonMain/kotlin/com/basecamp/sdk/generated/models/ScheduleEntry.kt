@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.FlexibleTime

/**
 * ScheduleEntry entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ScheduleEntry(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    val summary: String,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    /**
     * Always sent. schedule_entries.all_day is NOT NULL with a false default,
     * and every partial that renders an entry emits it.
     */
    @SerialName("all_day") val allDay: Boolean,
    /**
     * Always sent, and a date rather than a timestamp for an all-day entry:
     * BC3 renders starts_at_date_or_time, which is `starts_at.to_date` unless
     * the entry is timed, so an all-day entry reads back as `2016-06-01` and a
     * timed one as a full timestamp. The sibling all_day field discriminates.
     *
     * ISO8601DateOrTimestamp carries no date format, so both shapes decode;
     * treat the value as opaque and round-trip it verbatim rather than parsing
     * it into a date type and re-rendering, which would rewrite an all-day
     * entry's bounds.
     */
    @SerialName("starts_at") val startsAt: FlexibleTime,
    /** Always sent. See starts_at for the date-vs-timestamp rendering. */
    @SerialName("ends_at") val endsAt: FlexibleTime,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val description: String? = null,
    val participants: List<Person>? = null,
    /**
     * The entry's join link, or null when it has none.
     *
     * Sent under this key rather than `url`, which is the entry's own Basecamp
     * API URL: recordings/_recording writes that key first and the entry partial
     * renders after it. Write it back through the `url` member of
     * ReplaceScheduleEntry — the two spellings are deliberate, not a typo.
     *
     * Optional is now UNDER-modelled, and deliberately left that way for one
     * release. Every operation that still returns this structure —
     * GetScheduleEntry, GetScheduleEntryOccurrence, ListScheduleEntries,
     * CreateScheduleEntry, ReplaceScheduleEntry — renders
     * schedules/entries/_entry, which emits this key unconditionally, so it is
     * really required-and-nullable.
     *
     * It was optional because this structure used to cover two wire shapes: the
     * reduced schedules/calendar/_entry, which omits it, reached here through
     * GetUpcomingSchedule. That is no longer true — the report has its own
     * UpcomingScheduleEntry projection (#635) — so the reason is retired and
     * only the cost of tightening remains. Promoting it is a separate contract
     * change: it forces every inline schedule-entry stub across six SDKs to
     * carry the key, and pairs with a required-and-nullable jsonAdd, so it
     * belongs in its own reviewable diff rather than riding this one.
     */
    @SerialName("join_url") val joinUrl: String? = null,
    /**
     * Whether the entry is highlighted on the schedule.
     *
     * Under-modelled for the same reason as join_url, and more plainly so: this
     * one is not even nullable (`schedule_entries.highlighted` is NOT NULL with
     * a false default), so the entry partial's unconditional emission makes it
     * straightforwardly @required. Tracked with join_url.
     */
    val highlighted: Boolean? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    @SerialName("recurrence_schedule") val recurrenceSchedule: RecurrenceSchedule? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
