package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * A recurring schedule entry's or repeating to-do's pattern, as BC3 renders
 * it: `RecurrenceSchedule#as_json`, which always emits all ten keys. A
 * to-do's reads back with hour and minute 0 and duration null.
 *
 * frequency, hour, minute and start_date are always populated. The other six
 * are null when they do not apply: the frequency-gated readers return nil for
 * week_instance, week_interval and month_interval outside their frequencies,
 * days may be null for `every_day` and `every_weekday`, duration is null when
 * the entry has no end, and end_date is null when the entry recurs
 * indefinitely. They are modeled optional and nullable.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecurrenceSchedule(
    /**
     * How often the entry repeats. An open enum, so an entry whose frequency
     * BC3 adds later still decodes, keeping the string it arrived as.
     */
    val frequency: RecurrenceFrequency,
    /**
     * Hour of the day the entry starts, in the entry's time zone; 0 for an
     * all-day entry.
     */
    val hour: Int,
    /** Minute of the hour the entry starts; 0 for an all-day entry. */
    val minute: Int,
    /** The first occurrence's date, from starts_at. */
    @SerialName("start_date") val startDate: CalendarDate,
    /**
     * Sorted days: days of the week (0 = Sunday) for the weekly and monthly
     * frequencies, days of the month for `every_day_of_month` and a
     * day-based `custom_month`.
     */
    val days: List<Int>? = null,
    @SerialName("week_instance") val weekInstance: Int? = null,
    @SerialName("week_interval") val weekInterval: Int? = null,
    @SerialName("month_interval") val monthInterval: Int? = null,
    /**
     * The last date the entry can recur on: the recurs_until it was created
     * with, or null when it recurs indefinitely.
     */
    @SerialName("end_date") val endDate: CalendarDate? = null,
    /** Length of each occurrence in seconds, from starts_at and ends_at. */
    val duration: Int? = null
)
