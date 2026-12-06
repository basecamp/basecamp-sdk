@file:JvmName("CalendarDates")

package com.basecamp.sdk

/** The same day as a [java.time.LocalDate]. Every [CalendarDate] has one. */
fun CalendarDate.toJavaLocalDate(): java.time.LocalDate = java.time.LocalDate.of(year, month, day)

/**
 * The same day as a [CalendarDate].
 *
 * @throws IllegalArgumentException for a year outside 0..9999, which the API
 *   never sends and `YYYY-MM-DD` cannot spell.
 */
fun java.time.LocalDate.toCalendarDate(): CalendarDate = CalendarDate(year, monthValue, dayOfMonth)

/**
 * The bound on a timeline: a [FlexibleTime.DateTime]'s instant, or the start
 * of a [FlexibleTime.Date]'s day in [zone]. For an all-day entry's `ends_at`,
 * the entry ends where the next day begins.
 */
fun FlexibleTime.instant(zone: java.time.ZoneId): java.time.Instant = when (this) {
    is FlexibleTime.Date -> day.toJavaLocalDate().atStartOfDay(zone).toInstant()
    is FlexibleTime.DateTime -> java.time.Instant.ofEpochSecond(at.epochSeconds, at.nanosecondsOfSecond.toLong())
}
