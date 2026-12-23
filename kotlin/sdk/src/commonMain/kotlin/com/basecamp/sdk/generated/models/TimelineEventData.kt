package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.FlexibleTime

/**
 * Schedule-entry timing carried on schedule_entry_* timeline events. starts_at
 * and ends_at are date-or-timestamp: a full ISO 8601 timestamp for timed
 * entries, or a bare date (YYYY-MM-DD) when all_day is true. Modeled as
 * ISO8601DateOrTimestamp (mirroring ScheduleEntry): no date format, so both
 * forms decode, and Go and Rust read them as FlexibleTime, the other SDKs as
 * strings (SPEC.md §10, Date/Time Fields).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TimelineEventData(
    /**
     * Whether the entry is all-day. BC3 emits all three members unconditionally
     * whenever the data object is present (schedule_entry_* events), so they are
     * required within this struct.
     */
    @SerialName("all_day") val allDay: Boolean,
    /**
     * A schedule entry bound: a bare date (`2026-06-01`) for an all-day entry and a
     * full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. Kept
     * verbatim on both sides (SPEC.md §5, Write Surface (Schedule
     * Entries); §10, Date/Time Fields).
     */
    @SerialName("starts_at") val startsAt: FlexibleTime?,
    /**
     * A schedule entry bound: a bare date (`2026-06-01`) for an all-day entry and a
     * full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. Kept
     * verbatim on both sides (SPEC.md §5, Write Surface (Schedule
     * Entries); §10, Date/Time Fields).
     */
    @SerialName("ends_at") val endsAt: FlexibleTime?
)
