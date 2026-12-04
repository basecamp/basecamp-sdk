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
