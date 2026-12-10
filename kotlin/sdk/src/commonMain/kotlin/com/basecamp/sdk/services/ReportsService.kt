package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.CalendarDate
import com.basecamp.sdk.FlexibleTime
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.UpcomingAssignable
import com.basecamp.sdk.generated.models.UpcomingScheduleEntry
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
 * 1. whether the element started before the window — the UTC calendar date of
 *    its `starts_at` is earlier than `windowStartsOn`; those sort last;
 * 2. `starts_at` as an instant: a bare date (an all-day element) is midnight
 *    UTC that day, a timestamp the instant its offset names — never compared as
 *    text;
 * 3. `id`, ascending;
 * 4. position in the read: every `schedule_entries` element, in wire order,
 *    before every `recurring_schedule_entry_occurrences` element, in wire order.
 *
 * Unlike bc3, which applies that key only under a `limit`, the composites
 * apply it always, so the order is the same at every length.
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
     * @param requestOptions Passed through unchanged to the one read.
     * @throws BasecampException.Usage before any request when [windowStartsOn] is
     *   not a real `YYYY-MM-DD` calendar date.
     * @throws BasecampException the read's own error, unchanged; a `starts_at`
     *   that is neither a date nor a timestamp fails the read's decode.
     */
    suspend fun upcomingMerged(
        windowStartsOn: String,
        windowEndsOn: String,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): MergedUpcomingSchedule {
        val windowStart = parseWindowStart(windowStartsOn)
        val read = upcoming(windowStartsOn, windowEndsOn, requestOptions)
        return merge(windowStart, read.scheduleEntries, read.recurringScheduleEntryOccurrences, read.assignables)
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
     * @param requestOptions Passed through unchanged to the one read.
     * @throws BasecampException.Usage before any request when [windowStartsOn] is
     *   not a real `YYYY-MM-DD` calendar date.
     * @throws BasecampException the read's own error, unchanged; a `starts_at`
     *   that is neither a date nor a timestamp fails the read's decode.
     */
    suspend fun myUpcomingScheduleMerged(
        windowStartsOn: String,
        windowEndsOn: String,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): MergedUpcomingSchedule {
        val windowStart = parseWindowStart(windowStartsOn)
        val read = myUpcomingSchedule(windowStartsOn, windowEndsOn, requestOptions)
        return merge(windowStart, read.scheduleEntries, read.recurringScheduleEntryOccurrences, read.assignables)
    }

    private companion object {
        /**
         * The merge needs the window's first day to tell what started before
         * it, so anything but a real `YYYY-MM-DD` is refused before a request
         * whose answer could not be ordered.
         */
        fun parseWindowStart(windowStartsOn: String): Instant {
            val day = CalendarDate.parseOrNull(windowStartsOn)
                ?: throw BasecampException.Usage(
                    "windowStartsOn must be a calendar date as YYYY-MM-DD, got \"$windowStartsOn\"",
                    hint = "The merge orders entries that started before the window's first day last, " +
                        "so it needs that day as a date.",
                )
            return midnightUtc(day)
        }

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
            windowStart: Instant,
            entries: List<UpcomingScheduleEntry>,
            occurrences: List<UpcomingScheduleEntry>,
            assignables: List<UpcomingAssignable>,
        ): MergedUpcomingSchedule {
            val keyed = (entries + occurrences).mapIndexed { position, entry ->
                val start = startInstant(entry.startsAt)
                Keyed(
                    entry = entry,
                    // The UTC date of the start is earlier than the window's first
                    // day exactly when the start is earlier than that day's midnight UTC.
                    startedBefore = start < windowStart,
                    start = start,
                    position = position,
                )
            }
            return MergedUpcomingSchedule(
                scheduleEntries = keyed.sortedWith(ORDER).map { it.entry },
                assignables = assignables,
            )
        }

        /**
         * A bare date is midnight UTC that day, as bc3's `in_time_zone` reads it
         * on the API host, which renders in UTC; a timestamp is the instant its
         * offset names.
         */
        fun startInstant(startsAt: FlexibleTime): Instant = when (startsAt) {
            is FlexibleTime.Date -> midnightUtc(startsAt.day)
            is FlexibleTime.DateTime -> startsAt.at
        }

        /** The first instant of [day] in UTC. Any real CalendarDate (years 0..9999) parses. */
        fun midnightUtc(day: CalendarDate): Instant = Instant.parse("${day}T00:00:00Z")
    }
}
