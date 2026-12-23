package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.FlexibleTime

/**
 * One schedule entry as the upcoming-schedule report renders it.
 *
 * This is NOT the ScheduleEntry projection. BC3 renders this report through
 * `app/views/api/schedules/calendar/_entry.json.jbuilder`, a purpose-built
 * calendar partial, while GetScheduleEntry, GetScheduleEntryOccurrence,
 * ListScheduleEntries, CreateScheduleEntry and ReplaceScheduleEntry all render
 * `schedules/entries/_entry.json.jbuilder` on top of the shared recording
 * partial. The calendar partial does not render `recordings/_recording` at
 * all — it writes its own keys — so relative to ScheduleEntry it drops
 * `created_at`, `updated_at`, `title`, `inherits_status`,
 * `description_attachments`, `description`, `bookmark_url`,
 * `subscription_url`, `comments_url`, `join_url`, `boosts_count` and
 * `boosts_url`, narrows `bucket` to id + name and `parent` to id + title, and
 * adds `recurring`, which no other schedule-entry projection emits.
 *
 * Every member here but `highlighted` is @required because the partial emits
 * every key unconditionally: there is no `if` in it. `highlighted` is the one
 * a server can lack (see it below).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpcomingScheduleEntry(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    /**
     * The entry's own Basecamp API URL. Unlike the ScheduleEntry projection,
     * this report never carries the entry's join link, so `url` here has no
     * `join_url` sibling to be confused with.
     */
    val url: String,
    @SerialName("app_url") val appUrl: String,
    /**
     * Always the literal string "ScheduleEntry" — the calendar partial hardcodes
     * it rather than deriving it from the recordable, so an occurrence reads
     * back as "ScheduleEntry" too, not "Schedule::Entry::Occurrence".
     */
    val type: String,
    val summary: String,
    /**
     * Whether the entry occupies whole days rather than a time range.
     * Discriminates the two renderings of starts_at/ends_at below.
     */
    @SerialName("all_day") val allDay: Boolean,
    /**
     * Whether the entry repeats. Emitted only by this partial —
     * `recording.schedule_entry.recurring?`, i.e. whether the entry carries a
     * recurrence schedule.
     *
     * It also discriminates the two envelope arrays: BC3 selects
     * `schedule_entries` with `recurrence_schedule: nil` and
     * `recurring_schedule_entry_occurrences` with `recurrence_schedule` NOT
     * NULL, so this reads false throughout the first array and true throughout
     * the second.
     */
    val recurring: Boolean,
    /**
     * A date for an all-day entry and a full timestamp for a timed one —
     * `starts_at_date_or_time`, the same rendering ScheduleEntry documents.
     * Treat it as opaque and round-trip it verbatim; the all_day sibling
     * discriminates.
     */
    @SerialName("starts_at") val startsAt: FlexibleTime,
    /** See starts_at for the date-vs-timestamp rendering. */
    @SerialName("ends_at") val endsAt: FlexibleTime,
    val creator: UpcomingSchedulePerson,
    /** Everyone attending. Present and possibly empty, never absent. */
    val participants: List<UpcomingSchedulePerson>,
    val bucket: UpcomingScheduleBucket,
    /** Comments on the entry — or, for an occurrence, on that occurrence. */
    @SerialName("comments_count") val commentsCount: Int,
    val parent: UpcomingAssignableParent,
    /**
     * Whether the entry is highlighted on its schedule. An occurrence reports
     * its recurring entry's highlight: the report renders a copy of the entry's
     * recordable for each occurrence, as GetScheduleEntryOccurrence does.
     *
     * BC3 #14912 added it to the calendar partial. A server without that change
     * omits the key, so it is optional rather than @required: a missing @required member fails a strict decoder on the whole response, which is
     * how this report became undecodable in Swift before (#635). Read an absent
     * value as unknown, not as false.
     */
    val highlighted: Boolean? = null
)
