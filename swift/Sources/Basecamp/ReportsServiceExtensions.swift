// Hand-written read-only composites for ReportsService: the upcoming schedule's
// entries and recurring occurrences, merged into one list (SPEC §18 "Merged
// Upcoming Schedule").
import Foundation
import BasecampSDKCore

/// The upcoming schedule with its two entry arrays merged into one list, as
/// `ReportsService/upcomingMerged(windowStartsOn:windowEndsOn:requestOptions:)`
/// and `ReportsService/myUpcomingScheduleMerged(windowStartsOn:windowEndsOn:requestOptions:)`
/// answer it.
public struct MergedUpcomingSchedule: Sendable {
    /// `schedule_entries` and `recurring_schedule_entry_occurrences` merged, in
    /// bc3's upcoming-first order, each element exactly as decoded. Not
    /// deduplicated: every occurrence of one repeating entry carries that
    /// entry's `id`, so an element's identity here is `id` with `startsAt`.
    public let scheduleEntries: [UpcomingScheduleEntry]
    /// The read's `assignables`, untouched, in wire order.
    public let assignables: [UpcomingAssignable]

    public init(scheduleEntries: [UpcomingScheduleEntry], assignables: [UpcomingAssignable]) {
        self.scheduleEntries = scheduleEntries
        self.assignables = assignables
    }
}

// Each composite makes exactly one generated read, with the caller's request
// options and cache policy unchanged (SPEC §18 rule 7: a read-only composite),
// so hooks see `GetUpcomingSchedule` or `GetMyUpcomingSchedule` under its own
// identity (rule 3). A failed read is the composite's error, unchanged. The raw
// `upcoming` and `myUpcomingSchedule` keep their names and behaviour.
extension ReportsService {
    /// Reads the account's upcoming schedule (`GetUpcomingSchedule`) and merges
    /// its `schedule_entries` (entries without a recurrence) with its
    /// `recurring_schedule_entry_occurrences` (one element per occurrence in the
    /// window) into one list, which bc3 answers as two arrays sorted each on its
    /// own.
    ///
    /// The order is bc3's `Recording::Scheduled#upcoming_first_key`
    /// (`app/models/recording/scheduled.rb`): elements whose `startsAt` falls on
    /// a UTC calendar day before `windowStartsOn` sort after all others; then by
    /// `startsAt` as an instant (a bare all-day date is midnight UTC that day);
    /// then by `id`; then by position in the read, entries before occurrences.
    /// Nothing is deduplicated: occurrences of one entry share its `id`, so an
    /// element's identity is `id` with `startsAt`. `assignables` are returned
    /// as read.
    ///
    /// - Throws: `BasecampError.usage` before any request when `windowStartsOn`
    ///   is not a `YYYY-MM-DD` calendar date; otherwise whatever the read throws.
    public func upcomingMerged(
        windowStartsOn: String, windowEndsOn: String, requestOptions: RequestOptions = .init()
    ) async throws -> MergedUpcomingSchedule {
        let windowStart = try Self.mergedWindowStart(windowStartsOn, method: "upcomingMerged")
        let read = try await upcoming(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, requestOptions: requestOptions)
        return Self.mergeUpcoming(
            entries: read.scheduleEntries, occurrences: read.recurringScheduleEntryOccurrences,
            assignables: read.assignables, windowStart: windowStart)
    }

    /// Reads the signed-in person's upcoming schedule (`GetMyUpcomingSchedule`)
    /// and merges its `schedule_entries` with its
    /// `recurring_schedule_entry_occurrences` into one list.
    ///
    /// The order is bc3's `Recording::Scheduled#upcoming_first_key`
    /// (`app/models/recording/scheduled.rb`): elements whose `startsAt` falls on
    /// a UTC calendar day before `windowStartsOn` sort after all others; then by
    /// `startsAt` as an instant (a bare all-day date is midnight UTC that day);
    /// then by `id`; then by position in the read, entries before occurrences.
    /// Nothing is deduplicated: occurrences of one entry share its `id`, so an
    /// element's identity is `id` with `startsAt`. `assignables` are returned
    /// as read.
    ///
    /// - Throws: `BasecampError.usage` before any request when `windowStartsOn`
    ///   is not a `YYYY-MM-DD` calendar date; otherwise whatever the read throws.
    public func myUpcomingScheduleMerged(
        windowStartsOn: String, windowEndsOn: String, requestOptions: RequestOptions = .init()
    ) async throws -> MergedUpcomingSchedule {
        let windowStart = try Self.mergedWindowStart(windowStartsOn, method: "myUpcomingScheduleMerged")
        let read = try await myUpcomingSchedule(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, requestOptions: requestOptions)
        return Self.mergeUpcoming(
            entries: read.scheduleEntries, occurrences: read.recurringScheduleEntryOccurrences,
            assignables: read.assignables, windowStart: windowStart)
    }

    /// The first instant of the window's first day in UTC, or a usage error
    /// when `windowStartsOn` is not a real `YYYY-MM-DD` date. The merge needs it
    /// to tell what started before the window; `windowEndsOn` is the server's
    /// to judge.
    private static func mergedWindowStart(_ windowStartsOn: String, method: String) throws -> Date {
        guard let day = CalendarDate(windowStartsOn) else {
            throw BasecampError.usage(
                message: "\(method) needs windowStartsOn as a YYYY-MM-DD date, got \"\(windowStartsOn)\"",
                hint: "Pass the window's first day as YYYY-MM-DD, for example 2026-06-01.")
        }
        return day.startOfDay(in: utc)
    }

    private static let utc = TimeZone(secondsFromGMT: 0)!

    /// Sorts by an explicit, total key, so the order never rests on the sort's
    /// stability.
    ///
    /// "Started before the window" compares the instant with the window's
    /// first UTC midnight, which is the same test as comparing `startsAt`'s UTC
    /// calendar date with `windowStartsOn`, without a day that may have no
    /// `YYYY-MM-DD` spelling.
    static func mergeUpcoming(
        entries: [UpcomingScheduleEntry], occurrences: [UpcomingScheduleEntry],
        assignables: [UpcomingAssignable], windowStart: Date
    ) -> MergedUpcomingSchedule {
        struct Keyed {
            let startedBefore: Bool
            let start: Date
            let id: Int
            let position: Int
            let entry: UpcomingScheduleEntry
        }
        let keyed = (entries + occurrences).enumerated().map { position, entry in
            let start = entry.startsAt.instant(in: utc)
            return Keyed(
                startedBefore: start < windowStart, start: start, id: entry.id,
                position: position, entry: entry)
        }
        let sorted = keyed.sorted { a, b in
            if a.startedBefore != b.startedBefore { return !a.startedBefore }
            if a.start != b.start { return a.start < b.start }
            if a.id != b.id { return a.id < b.id }
            return a.position < b.position
        }
        return MergedUpcomingSchedule(scheduleEntries: sorted.map(\.entry), assignables: assignables)
    }
}
