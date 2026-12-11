package com.basecamp.sdk

import kotlin.time.Instant

/**
 * An IANA time zone the SDK reads calendar dates in: the two conversions
 * `ReportsService.upcomingMerged` keys its order on (SPEC.md §18, "Merged
 * Upcoming Schedule"). The zone database is the platform's, so the SDK carries
 * no date library (see `CalendarDate`).
 */
internal interface CalendarZone {
    /**
     * Whether the calendar date [instant] falls on in this zone is earlier than
     * [day]. Compared without narrowing that date to [CalendarDate], whose four
     * digit years a valid instant can leave (9999-12-31T23:30Z is year 10000 in
     * Asia/Tokyo).
     */
    fun isBefore(instant: Instant, day: CalendarDate): Boolean

    /**
     * The first instant of [day] in this zone: local midnight, or where the
     * zone skips midnight, the first instant that exists on that day (the end
     * of the gap), as Rails' `Date#in_time_zone` reads it.
     */
    fun startOf(day: CalendarDate): Instant
}

/**
 * The zone named by IANA zone name [id] (`America/Los_Angeles`, `UTC`), or
 * null when the platform's zone database has no zone of that name. A fixed
 * offset (`+02:00`, `UTC+1`) is not a zone name and resolves to null.
 */
internal expect fun calendarZoneOrNull(id: String): CalendarZone?

/**
 * UTC without the platform's zone database: the zone a merge reads in when the
 * caller names none, or names "UTC". On the JVM a named zone resolves through `java.time`,
 * which Android has only from API 26, so the default path stays off it.
 */
internal object UtcCalendarZone : CalendarZone {
    // In UTC an instant's date precedes [day] exactly when it precedes [day]'s midnight.
    override fun isBefore(instant: Instant, day: CalendarDate): Boolean = instant < startOf(day)

    override fun startOf(day: CalendarDate): Instant = Instant.parse("${day}T00:00:00Z")
}
