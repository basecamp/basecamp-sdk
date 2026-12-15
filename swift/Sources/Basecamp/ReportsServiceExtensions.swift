// Hand-written read-only composites for ReportsService: the upcoming schedule's
// entries and recurring occurrences, merged into one list (SPEC §18 "Merged
// Upcoming Schedule").
import Foundation
import BasecampSDKCore

/// The upcoming schedule with its two entry arrays merged into one list, as
/// `ReportsService/upcomingMerged(windowStartsOn:windowEndsOn:timeZone:requestOptions:)`
/// and `ReportsService/myUpcomingScheduleMerged(windowStartsOn:windowEndsOn:timeZone:requestOptions:)`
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
    /// (`app/models/recording/scheduled.rb`), with calendar dates read in
    /// `timeZone`: elements whose `startsAt` falls on a calendar day before
    /// `windowStartsOn` in that zone sort after all others (a bare all-day date
    /// is its own day in every zone); then by `startsAt` as an instant (a bare
    /// all-day date is the first instant of that day in the zone: midnight, or
    /// where the zone skips midnight the instant the day begins); then by `id`;
    /// then by position in the read, entries before occurrences. Nothing is
    /// deduplicated: occurrences of one entry share its `id`, so an element's
    /// identity is `id` with `startsAt`. `assignables` are returned as read.
    ///
    /// - Parameter timeZone: An IANA zone name (`"America/Los_Angeles"`) to read
    ///   calendar dates in, as an app showing the schedule in that zone orders it;
    ///   `nil` reads them in UTC. A zone is also sent on the read as
    ///   `time_zone`, so bc3 bounds the window at its midnights; `nil` sends
    ///   nothing. The response renders as without it.
    /// - Throws: `BasecampError.usage` before any request when `windowStartsOn`
    ///   is not a `YYYY-MM-DD` calendar date or `timeZone` is not a zone name
    ///   the platform knows (an empty string included); otherwise whatever the
    ///   read throws.
    public func upcomingMerged(
        windowStartsOn: String, windowEndsOn: String, timeZone: String? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> MergedUpcomingSchedule {
        let windowStart = try Self.mergedWindowStart(windowStartsOn, method: "upcomingMerged")
        let zone = try Self.mergedTimeZone(timeZone, method: "upcomingMerged")
        let read = try await upcoming(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn,
            options: UpcomingReportOptions(timeZone: timeZone), requestOptions: requestOptions)
        return Self.mergeUpcoming(
            entries: read.scheduleEntries, occurrences: read.recurringScheduleEntryOccurrences,
            assignables: read.assignables, windowStart: windowStart, timeZone: zone)
    }

    /// Reads the signed-in person's upcoming schedule (`GetMyUpcomingSchedule`)
    /// and merges its `schedule_entries` with its
    /// `recurring_schedule_entry_occurrences` into one list.
    ///
    /// The order is bc3's `Recording::Scheduled#upcoming_first_key`
    /// (`app/models/recording/scheduled.rb`), with calendar dates read in
    /// `timeZone`: elements whose `startsAt` falls on a calendar day before
    /// `windowStartsOn` in that zone sort after all others (a bare all-day date
    /// is its own day in every zone); then by `startsAt` as an instant (a bare
    /// all-day date is the first instant of that day in the zone: midnight, or
    /// where the zone skips midnight the instant the day begins); then by `id`;
    /// then by position in the read, entries before occurrences. Nothing is
    /// deduplicated: occurrences of one entry share its `id`, so an element's
    /// identity is `id` with `startsAt`. `assignables` are returned as read.
    ///
    /// - Parameter timeZone: An IANA zone name (`"America/Los_Angeles"`) to read
    ///   calendar dates in, as an app showing the schedule in that zone orders it;
    ///   `nil` reads them in UTC. A zone is also sent on the read as
    ///   `time_zone`, so bc3 bounds the window at its midnights; `nil` sends
    ///   nothing. The response renders as without it.
    /// - Throws: `BasecampError.usage` before any request when `windowStartsOn`
    ///   is not a `YYYY-MM-DD` calendar date or `timeZone` is not a zone name
    ///   the platform knows (an empty string included); otherwise whatever the
    ///   read throws.
    public func myUpcomingScheduleMerged(
        windowStartsOn: String, windowEndsOn: String, timeZone: String? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> MergedUpcomingSchedule {
        let windowStart = try Self.mergedWindowStart(windowStartsOn, method: "myUpcomingScheduleMerged")
        let zone = try Self.mergedTimeZone(timeZone, method: "myUpcomingScheduleMerged")
        let read = try await myUpcomingSchedule(
            windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn,
            options: MyUpcomingScheduleReportOptions(timeZone: timeZone), requestOptions: requestOptions)
        return Self.mergeUpcoming(
            entries: read.scheduleEntries, occurrences: read.recurringScheduleEntryOccurrences,
            assignables: read.assignables, windowStart: windowStart, timeZone: zone)
    }

    /// The window's first day, or a usage error when `windowStartsOn` is not a
    /// real `YYYY-MM-DD` date. The merge needs it to tell what started before
    /// the window; `windowEndsOn` is the server's to judge.
    private static func mergedWindowStart(_ windowStartsOn: String, method: String) throws -> CalendarDate {
        guard let day = CalendarDate(windowStartsOn) else {
            throw BasecampError.usage(
                message: "\(method) needs windowStartsOn as a YYYY-MM-DD date, got \"\(windowStartsOn)\"",
                hint: "Pass the window's first day as YYYY-MM-DD, for example 2026-06-01.")
        }
        return day
    }

    /// The zone the merge reads calendar dates in: UTC when the caller gives
    /// none, else the platform's zone of that IANA name, or a usage error when
    /// there is none (an empty name included).
    private static func mergedTimeZone(_ timeZone: String?, method: String) throws -> TimeZone {
        guard let timeZone else { return utc }
        guard !timeZone.isEmpty, let zone = TimeZone(identifier: timeZone) else {
            throw BasecampError.usage(
                message: "\(method) needs timeZone as an IANA zone name, got \"\(timeZone)\"",
                hint: "Pass a zone name such as America/Los_Angeles, or nil for UTC.")
        }
        return zone
    }

    private static let utc = TimeZone(secondsFromGMT: 0)!

    /// Sorts by an explicit, total key, so the order never rests on the sort's
    /// stability.
    ///
    /// "Started before the window" compares calendar dates: a bare date is its
    /// own, a timestamp's is the day it falls on in `timeZone`. That is not the
    /// same test as comparing the instant with the window's first instant: a
    /// zone that falls back across midnight (São Paulo did, each February until
    /// 2019) reads the hour after that first instant as the day before. An instant
    /// whose local day has no `YYYY-MM-DD` spelling falls back to that instant
    /// comparison.
    static func mergeUpcoming(
        entries: [UpcomingScheduleEntry], occurrences: [UpcomingScheduleEntry],
        assignables: [UpcomingAssignable], windowStart: CalendarDate, timeZone: TimeZone
    ) -> MergedUpcomingSchedule {
        struct Keyed {
            let startedBefore: Bool
            let start: Date
            let id: Int
            let position: Int
            let entry: UpcomingScheduleEntry
        }
        let windowStartInstant = windowStart.startOfDay(in: timeZone)
        let keyed = (entries + occurrences).enumerated().map { position, entry in
            let start = entry.startsAt.instant(in: timeZone)
            let startedBefore: Bool
            switch entry.startsAt.value {
            case .date(let day):
                startedBefore = day < windowStart
            case .dateTime(let instant):
                startedBefore = CalendarDate(instant, in: timeZone).map { $0 < windowStart }
                    ?? (instant < windowStartInstant)
            }
            return Keyed(
                startedBefore: startedBefore, start: start, id: entry.id,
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
