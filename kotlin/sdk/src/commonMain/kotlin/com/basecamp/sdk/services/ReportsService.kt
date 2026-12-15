package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.CalendarDate
import com.basecamp.sdk.CalendarZone
import com.basecamp.sdk.FlexibleTime
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.UtcCalendarZone
import com.basecamp.sdk.calendarZoneOrNull
import com.basecamp.sdk.generated.models.UpcomingAssignable
import com.basecamp.sdk.generated.models.UpcomingScheduleEntry
import com.basecamp.sdk.generated.services.GetMyUpcomingScheduleOptions
import com.basecamp.sdk.generated.services.GetUpcomingScheduleOptions
import kotlin.time.Instant

/**
 * The upcoming schedule with its two entry arrays merged into one list: the
 * result of [ReportsService.upcomingMerged] and
 * [ReportsService.myUpcomingScheduleMerged] (SPEC.md §18, "Merged Upcoming
 * Schedule").
 *
 * @property scheduleEntries `schedule_entries` and
 *   `recurring_schedule_entry_occurrences` merged, each element exactly as
 *   decoded, in bc3's upcoming-first order (see [ReportsService]). Nothing is
 *   deduplicated: every occurrence of one repeating entry carries that entry's
 *   `id`, so an element's identity here is `id` with `starts_at`, never `id`
 *   alone.
 * @property assignables The read's own `assignables`, untouched, in wire order.
 */
data class MergedUpcomingSchedule(
    val scheduleEntries: List<UpcomingScheduleEntry>,
    val assignables: List<UpcomingAssignable>,
)

/**
 * `ReportsService` with [upcomingMerged] and [myUpcomingScheduleMerged] on top
 * of the generated surface (`upcoming`, `myUpcomingSchedule`, `progress`, ...).
 *
 * `GetUpcomingSchedule` and `GetMyUpcomingSchedule` answer non-recurring
 * entries and recurring occurrences in two arrays, each sorted on its own
 * (bc3 `app/controllers/concerns/upcoming_schedule.rb`), so a caller reading
 * only `scheduleEntries` loses every repeating event and one concatenating the
 * two gets a list out of start order. The composites merge them the way bc3's
 * own web calendar read does (`Recording::Scheduled#schedule_entries_and_occurrences`).
 *
 * **Order.** The merged list is sorted by the key bc3 uses whenever it orders
 * a merge of entries with occurrences, `Recording::Scheduled#upcoming_first_key`
 * (`app/models/recording/scheduled.rb`), written out in full rather than left
 * to a sort's stability:
 *
 * 1. whether the element started before the window — the calendar date of
 *    its `starts_at` in the zone is earlier than `windowStartsOn` (a bare date
 *    is its own calendar date in every zone); those sort last;
 * 2. `starts_at` as an instant: a bare date (an all-day element) is the first
 *    instant of that date in the zone (local midnight, or the end of the
 *    skipped hour where the zone skips midnight, as Rails' `Date#in_time_zone`
 *    reads it), a timestamp the instant its offset names — never compared as
 *    text;
 * 3. `id`, ascending;
 * 4. position in the read: every `schedule_entries` element, in wire order,
 *    before every `recurring_schedule_entry_occurrences` element, in wire order.
 *
 * Unlike bc3, which applies that key only under a `limit`, the composites
 * apply it always, so the order is the same at every length.
 *
 * **Zone.** The zone is the caller's `timeZone`, an IANA zone name
 * (`America/Los_Angeles`) resolved from the platform's zone database, or UTC
 * when it is null. bc3's web calendar orders in the viewer's zone, and the
 * report carries none, so an app showing the schedule in the device's zone
 * passes that zone. It is also sent on the read as `time_zone`, so bc3 bounds
 * the window at that zone's midnights; the response renders as without it, and with
 * no zone nothing is sent.
 *
 * Hand-written composition over the generated reads (AGENTS.md; SPEC.md §18):
 * each composite makes exactly one generated read, with the caller's request
 * options unchanged, and mints no operation identity — hooks see
 * `GetUpcomingSchedule` / `GetMyUpcomingSchedule` under their own names
 * (SPEC.md §18 rule 3).
 */
class ReportsService(client: AccountClient) :
    com.basecamp.sdk.generated.services.ReportsService(client) {

    /**
     * Upcoming schedule entries and recurring occurrences within a window,
     * merged into one list, with the window's assignables.
     *
     * Merges `schedule_entries` with `recurring_schedule_entry_occurrences`
     * from one `GetUpcomingSchedule` read, ordered by bc3's
     * `Recording::Scheduled#upcoming_first_key` (see the class docs): not
     * started before the window first, then start instant, then `id`, then
     * position in the read. Occurrences of one repeating entry share its `id`;
     * an element's identity is `id` with `starts_at`.
     *
     * @param windowStartsOn Inclusive first day of the window, `YYYY-MM-DD`.
     * @param windowEndsOn Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge.
     * @param timeZone The IANA zone name (`America/Los_Angeles`) the order reads
     *   calendar dates in, also sent as `time_zone` so bc3 bounds the window at
     *   its midnights; null means UTC, and sends nothing.
     * @param requestOptions Passed through unchanged to the one read.
     * @throws BasecampException.Usage before any request when [windowStartsOn] is
     *   not a real `YYYY-MM-DD` calendar date, or [timeZone] is not an IANA zone
     *   name the platform's zone database knows.
     * @throws BasecampException the read's own error, unchanged; a `starts_at`
     *   that is neither a date nor a timestamp fails the read's decode.
     */
    suspend fun upcomingMerged(
        windowStartsOn: String,
        windowEndsOn: String,
        timeZone: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): MergedUpcomingSchedule {
        val windowStart = parseWindowStart(windowStartsOn)
        val zone = resolveZone(timeZone)
        val read = upcoming(windowStartsOn, windowEndsOn, GetUpcomingScheduleOptions(timeZone), requestOptions)
        return merge(windowStart, zone, read.scheduleEntries, read.recurringScheduleEntryOccurrences, read.assignables)
    }

    /**
     * The current user's own upcoming schedule entries and recurring
     * occurrences within a window, merged into one list, with the window's
     * assignables.
     *
     * Merges `schedule_entries` with `recurring_schedule_entry_occurrences`
     * from one `GetMyUpcomingSchedule` read, ordered by bc3's
     * `Recording::Scheduled#upcoming_first_key` (see the class docs): not
     * started before the window first, then start instant, then `id`, then
     * position in the read. Occurrences of one repeating entry share its `id`;
     * an element's identity is `id` with `starts_at`.
     *
     * @param windowStartsOn Inclusive first day of the window, `YYYY-MM-DD`.
     * @param windowEndsOn Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge.
     * @param timeZone The IANA zone name (`America/Los_Angeles`) the order reads
     *   calendar dates in, also sent as `time_zone` so bc3 bounds the window at
     *   its midnights; null means UTC, and sends nothing.
     * @param requestOptions Passed through unchanged to the one read.
     * @throws BasecampException.Usage before any request when [windowStartsOn] is
     *   not a real `YYYY-MM-DD` calendar date, or [timeZone] is not an IANA zone
     *   name the platform's zone database knows.
     * @throws BasecampException the read's own error, unchanged; a `starts_at`
     *   that is neither a date nor a timestamp fails the read's decode.
     */
    suspend fun myUpcomingScheduleMerged(
        windowStartsOn: String,
        windowEndsOn: String,
        timeZone: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): MergedUpcomingSchedule {
        val windowStart = parseWindowStart(windowStartsOn)
        val zone = resolveZone(timeZone)
        val read = myUpcomingSchedule(windowStartsOn, windowEndsOn, GetMyUpcomingScheduleOptions(timeZone), requestOptions)
        return merge(windowStart, zone, read.scheduleEntries, read.recurringScheduleEntryOccurrences, read.assignables)
    }

    private companion object {
        /**
         * The merge needs the window's first day to tell what started before
         * it, so anything but a real `YYYY-MM-DD` is refused before a request
         * whose answer could not be ordered.
         */
        fun parseWindowStart(windowStartsOn: String): CalendarDate =
            CalendarDate.parseOrNull(windowStartsOn)
                ?: throw BasecampException.Usage(
                    "windowStartsOn must be a calendar date as YYYY-MM-DD, got \"$windowStartsOn\"",
                    hint = "The merge orders entries that started before the window's first day last, " +
                        "so it needs that day as a date.",
                )

        /**
         * The zone the order reads dates in: UTC when [timeZone] is null, else
         * the named IANA zone, refused before any request when the platform's
         * zone database has no zone of that name.
         */
        fun resolveZone(timeZone: String?): CalendarZone =
            if (timeZone == null || timeZone == "UTC") UtcCalendarZone else calendarZoneOrNull(timeZone)
                ?: throw BasecampException.Usage(
                    "timeZone must be an IANA time zone name such as America/Los_Angeles, got \"$timeZone\"",
                    hint = "The merge reads calendar dates in that zone to order the schedule; " +
                        "pass null for UTC.",
                )

        /** One element with its sort key, k1..k4 of the class docs. */
        class Keyed(
            val entry: UpcomingScheduleEntry,
            val startedBefore: Boolean,
            val start: Instant,
            val position: Int,
        )

        val ORDER: Comparator<Keyed> =
            compareBy<Keyed> { it.startedBefore }
                .thenBy { it.start }
                .thenBy { it.entry.id }
                .thenBy { it.position }

        fun merge(
            windowStart: CalendarDate,
            zone: CalendarZone,
            entries: List<UpcomingScheduleEntry>,
            occurrences: List<UpcomingScheduleEntry>,
            assignables: List<UpcomingAssignable>,
        ): MergedUpcomingSchedule {
            val keyed = (entries + occurrences).mapIndexed { position, entry ->
                // A bare date is its own calendar date in every zone and starts at
                // the zone's first instant of it; a timestamp is the instant its
                // offset names, on the calendar date that instant falls on in the zone.
                val (startedBefore, start) = when (val startsAt = entry.startsAt) {
                    is FlexibleTime.Date -> (startsAt.day < windowStart) to zone.startOf(startsAt.day)
                    is FlexibleTime.DateTime -> zone.isBefore(startsAt.at, windowStart) to startsAt.at
                }
                Keyed(
                    entry = entry,
                    startedBefore = startedBefore,
                    start = start,
                    position = position,
                )
            }
            return MergedUpcomingSchedule(
                scheduleEntries = keyed.sortedWith(ORDER).map { it.entry },
                assignables = assignables,
            )
        }
    }
}
