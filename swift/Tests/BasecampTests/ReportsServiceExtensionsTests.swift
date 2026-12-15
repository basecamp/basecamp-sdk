import Foundation
import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampReports

private final class ReportsOperationRecorder: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _operations: [String] = []

    var operations: [String] { lock.withLock { _operations } }

    func onOperationStart(_ info: OperationInfo) {
        lock.withLock { _operations.append(info.operation) }
    }
}

/// SPEC §18 "Merged Upcoming Schedule": `upcomingMerged` and
/// `myUpcomingScheduleMerged` make the one generated read and merge its two
/// entry arrays in bc3's upcoming-first order. The bodies are the shared
/// conformance fixture's, read from disk so the native tests and every runner
/// see the same data.
final class ReportsServiceExtensionsTests: XCTestCase {
    private enum TraceKey: RequestOptionKey {
        typealias Value = String
    }

    /// The first mock body of the conformance case with this operation.
    private func fixtureBody(operation: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        let data = try Data(
            contentsOf: repoRoot.appendingPathComponent("conformance/tests/upcoming_schedule_merged.json"))
        let cases = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        let tc = try XCTUnwrap(cases.first {
            $0["operation"] as? String == operation
                && (($0["mockResponses"] as? [[String: Any]])?.first?["status"] as? Int) == 200
                && (($0["queryParams"] as? [String: Any])?["window_starts_on"] as? String) == "2026-06-01"
        })
        let response = try XCTUnwrap((tc["mockResponses"] as? [[String: Any]])?.first)
        return try JSONSerialization.data(withJSONObject: try XCTUnwrap(response["body"]))
    }

    /// The first mock body of the conformance case whose name starts with `name`.
    private func fixtureBody(caseNamed name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        let data = try Data(
            contentsOf: repoRoot.appendingPathComponent("conformance/tests/upcoming_schedule_merged.json"))
        let cases = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        let tc = try XCTUnwrap(cases.first { ($0["name"] as? String)?.hasPrefix(name + ":") == true })
        let response = try XCTUnwrap((tc["mockResponses"] as? [[String: Any]])?.first)
        return try JSONSerialization.data(withJSONObject: try XCTUnwrap(response["body"]))
    }

    /// An upcoming-schedule body whose `schedule_entries` are these, each
    /// `(id, starts_at)` with `comments_count` its position, so `order` names
    /// them by id and position.
    private func scheduleBody(_ entries: [(id: Int, startsAt: String)]) throws -> Data {
        let elements: [[String: Any]] = entries.enumerated().map { index, entry in
            [
                "id": entry.id, "status": "active", "visible_to_clients": false,
                "url": "https://3.basecampapi.com/999/buckets/1/schedule_entries/\(entry.id).json",
                "app_url": "https://3.basecamp.com/999/buckets/1/schedule_entries/\(entry.id)",
                "type": "ScheduleEntry", "summary": "Entry \(entry.id)",
                "all_day": entry.startsAt.count == 10, "recurring": false,
                "starts_at": entry.startsAt, "ends_at": entry.startsAt,
                "creator": [
                    "id": 1, "name": "Victor Cooper",
                    "avatar_url": "https://3.basecampapi.com/999/people/1/avatar",
                ],
                "participants": [], "bucket": ["id": 1, "name": "Project"],
                "parent": ["id": 2, "title": "Schedule"],
                "comments_count": index,
            ]
        }
        return try JSONSerialization.data(withJSONObject: [
            "schedule_entries": elements, "recurring_schedule_entry_occurrences": [], "assignables": [],
        ] as [String: Any])
    }

    private func makeClient(
        status: Int = 200, body: Data, hooks: (any BasecampHooks)? = nil
    ) -> (AccountClient, MockTransport) {
        let transport = MockTransport { request in
            (body, makeHTTPResponse(
                url: request.url!.absoluteString, statusCode: status,
                headers: ["Content-Type": "application/json"]))
        }
        return (makeTestAccountClient(transport: transport, hooks: hooks), transport)
    }

    private func order(_ merged: MergedUpcomingSchedule) -> [String] {
        merged.scheduleEntries.map { "\($0.id)/\($0.commentsCount)" }
    }

    private func query(_ request: URLRequest?) -> [String: String] {
        let items = request.flatMap { URLComponents(url: $0.url!, resolvingAgainstBaseURL: false)?.queryItems } ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: - Order

    /// 60 (all-day on the window's first day) first; 700's -02:00 start is
    /// 01:00Z on the first day, so not before the window; 250's +02:00 start
    /// (09:00Z) precedes 300 (10:00Z) though its text sorts after; 150 ties
    /// 200's all-day midnight and wins on id; 100 and 50 started before the
    /// window and go last, in start order.
    func testUpcomingMergedOrdersByBc3sUpcomingFirstKey() async throws {
        let recorder = ReportsOperationRecorder()
        let (account, transport) = makeClient(
            body: try fixtureBody(operation: "ReportsUpcomingMerged"), hooks: recorder)

        let merged = try await account.reports.upcomingMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30")

        XCTAssertEqual(order(merged), [
            "60/3", "700/10", "500/6", "250/7", "300/4", "500/8", "150/9", "200/5", "100/1", "50/2",
        ])
        XCTAssertEqual(merged.assignables.map(\.id), [9002, 9001])
        XCTAssertEqual(transport.requests.count, 1)
        let request = transport.lastRequest?.request
        XCTAssertEqual(request?.httpMethod, "GET")
        XCTAssertEqual(request?.url?.path, "/999999999/reports/schedules/upcoming.json")
        XCTAssertEqual(query(request), ["window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"])
        XCTAssertEqual(recorder.operations, ["GetUpcomingSchedule"])
    }

    /// Both occurrences of one entry share its id and are kept, in start order.
    func testMyUpcomingScheduleMergedKeepsEveryOccurrence() async throws {
        let recorder = ReportsOperationRecorder()
        let (account, transport) = makeClient(
            body: try fixtureBody(operation: "ReportsMyUpcomingScheduleMerged"), hooks: recorder)

        let merged = try await account.reports.myUpcomingScheduleMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30")

        XCTAssertEqual(order(merged), ["800/1", "800/2"])
        XCTAssertTrue(merged.assignables.isEmpty)
        XCTAssertEqual(transport.requests.count, 1)
        let request = transport.lastRequest?.request
        XCTAssertEqual(request?.url?.path, "/999999999/my/schedules/upcoming.json")
        XCTAssertEqual(query(request), ["window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"])
        XCTAssertEqual(recorder.operations, ["GetMyUpcomingSchedule"])
    }

    /// The key is total: the same elements in any wire order merge to the same
    /// list, and two elements equal on start and id keep their read order.
    func testMergeIsIndependentOfWireOrder() throws {
        let read = try BaseService.decoder.decode(
            GetUpcomingScheduleResponseContent.self,
            from: try fixtureBody(operation: "ReportsUpcomingMerged"))
        let all = read.scheduleEntries + read.recurringScheduleEntryOccurrences
        let windowStart = try XCTUnwrap(CalendarDate("2026-06-01"))
        let utc = TimeZone(secondsFromGMT: 0)!
        let expected = ReportsService.mergeUpcoming(
            entries: read.scheduleEntries, occurrences: read.recurringScheduleEntryOccurrences,
            assignables: read.assignables, windowStart: windowStart, timeZone: utc
        ).scheduleEntries.map { "\($0.id)/\($0.commentsCount)" }
        let reversed = ReportsService.mergeUpcoming(
            entries: all.reversed(), occurrences: [], assignables: [], windowStart: windowStart,
            timeZone: utc
        ).scheduleEntries.map { "\($0.id)/\($0.commentsCount)" }
        XCTAssertEqual(reversed, expected)

        // A tie on every key but position: read order decides, entries first.
        func copy(_ e: UpcomingScheduleEntry, commentsCount: Int32) -> UpcomingScheduleEntry {
            UpcomingScheduleEntry(
                allDay: e.allDay, appUrl: e.appUrl, bucket: e.bucket, commentsCount: commentsCount,
                creator: e.creator, endsAt: e.endsAt, id: e.id, parent: e.parent,
                participants: e.participants,
                recurring: e.recurring, startsAt: e.startsAt, status: e.status, summary: e.summary,
                type: e.type, url: e.url, visibleToClients: e.visibleToClients)
        }
        let base = read.scheduleEntries[3]  // 300
        let tied = ReportsService.mergeUpcoming(
            entries: [copy(base, commentsCount: 2), copy(base, commentsCount: 1)],
            occurrences: [copy(base, commentsCount: 0)], assignables: [], windowStart: windowStart,
            timeZone: utc)
        XCTAssertEqual(tied.scheduleEntries.map { $0.commentsCount }, [2, 1, 0])
    }

    // MARK: - Zone

    /// The conformance case's body read in Los Angeles: 12 (03:00Z, 20:00 on
    /// 31 May there) and 13 (06:59Z, 23:59) started before the window and go
    /// last; all-day 10 starts at LA midnight (07:00Z), before 11 (07:30Z); 4
    /// (07:00Z on the 2nd, midnight there) ties all-day 5's LA midnight and
    /// wins on id. With no zone, or "UTC", every element is in the window and
    /// the order is by UTC instant. A zone goes on the read as `time_zone`, so
    /// bc3 bounds the window at its midnights; with none, nothing is sent.
    func testATimeZoneKeysTheOrderInThatZoneAndIsSent() async throws {
        let (account, transport) = makeClient(body: try fixtureBody(caseNamed: "upcoming-merged-time-zone"))

        let la = try await account.reports.upcomingMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", timeZone: "America/Los_Angeles")
        let mine = try await account.reports.myUpcomingScheduleMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", timeZone: "America/Los_Angeles")
        let none = try await account.reports.upcomingMerged(windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30")
        let utc = try await account.reports.upcomingMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", timeZone: "UTC")

        XCTAssertEqual(order(la), ["10/1", "11/2", "4/4", "5/5", "12/3", "13/6"])
        XCTAssertEqual(order(mine), order(la))
        XCTAssertEqual(order(none), ["10/1", "12/3", "13/6", "11/2", "5/5", "4/4"])
        XCTAssertEqual(order(utc), order(none))
        XCTAssertEqual(transport.requests.count, 4)
        let window = ["window_starts_on": "2026-06-01", "window_ends_on": "2026-06-30"]
        XCTAssertEqual(
            transport.requests.map { query($0.request) },
            [
                window.merging(["time_zone": "America/Los_Angeles"]) { $1 },
                window.merging(["time_zone": "America/Los_Angeles"]) { $1 },
                window,
                window.merging(["time_zone": "UTC"]) { $1 },
            ])
        XCTAssertEqual(
            transport.requests.map { $0.request.url?.path ?? "" },
            [
                "/999999999/reports/schedules/upcoming.json", "/999999999/my/schedules/upcoming.json",
                "/999999999/reports/schedules/upcoming.json", "/999999999/reports/schedules/upcoming.json",
            ])
    }

    /// Santiago skips midnight on 6 September 2026 (24:00 on the 5th becomes
    /// 01:00 on the 6th, UTC-4 to UTC-3), so all-day 3 on the 6th starts at
    /// 04:00Z, the instant the day begins: after 1 (03:30Z, 23:30 on the 5th
    /// there), tied with 2 (04:00Z, which wins on id), before 4 (04:30Z).
    func testAnAllDayStartWhereTheZoneSkipsMidnightIsTheInstantTheDayBegins() async throws {
        let santiago = try XCTUnwrap(TimeZone(identifier: "America/Santiago"))
        let skipped = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-09-06T04:00:00Z"))
        XCTAssertEqual(santiago.secondsFromGMT(for: skipped.addingTimeInterval(-1)), -4 * 3600)
        XCTAssertEqual(santiago.secondsFromGMT(for: skipped), -3 * 3600)
        XCTAssertEqual(try XCTUnwrap(CalendarDate("2026-09-06")).startOfDay(in: santiago), skipped)

        let (account, _) = makeClient(body: try scheduleBody([
            (4, "2026-09-06T04:30:00.000Z"), (3, "2026-09-06"),
            (2, "2026-09-06T04:00:00.000Z"), (1, "2026-09-06T03:30:00.000Z"),
        ]))
        let merged = try await account.reports.upcomingMerged(
            windowStartsOn: "2026-09-05", windowEndsOn: "2026-09-30", timeZone: "America/Santiago")
        XCTAssertEqual(order(merged), ["1/3", "2/2", "3/1", "4/0"])
    }

    /// Started-before-the-window compares calendar dates, not instants: St.
    /// John's fell back just after midnight on 1 November 2009 (00:01 at
    /// UTC-2:30 became 23:01 on 31 October at UTC-3:30), so 03:00Z comes after
    /// the 1st's first instant (02:30Z) yet reads as 23:30 on 31 October, before
    /// the window, while 03:45Z reads as 00:15 on the 1st.
    func testStartedBeforeTheWindowComparesCalendarDatesInTheZone() async throws {
        let stJohns = try XCTUnwrap(TimeZone(identifier: "America/St_Johns"))
        XCTAssertEqual(try XCTUnwrap(CalendarDate("2009-11-01")).startOfDay(in: stJohns),
                       Date(timeIntervalSince1970: 1_257_042_600)) // 2009-11-01T02:30:00Z
        let (account, _) = makeClient(body: try scheduleBody([
            (1, "2009-11-01T03:00:00.000Z"), (2, "2009-11-01T03:45:00.000Z"),
        ]))
        let merged = try await account.reports.upcomingMerged(
            windowStartsOn: "2009-11-01", windowEndsOn: "2009-11-30", timeZone: "America/St_Johns")
        XCTAssertEqual(order(merged), ["2/1", "1/0"])
    }

    func testAnUnknownTimeZoneIsAUsageErrorBeforeAnyRequest() async throws {
        let (account, transport) = makeClient(
            body: Data(#"{"schedule_entries":[],"recurring_schedule_entry_occurrences":[],"assignables":[]}"#.utf8))
        for bad in ["Mars/Olympus_Mons", ""] {
            for call in [
                {
                    try await account.reports.upcomingMerged(
                        windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", timeZone: bad)
                },
                {
                    try await account.reports.myUpcomingScheduleMerged(
                        windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", timeZone: bad)
                },
            ] as [() async throws -> MergedUpcomingSchedule] {
                do {
                    _ = try await call()
                    XCTFail("Expected a usage error for \"\(bad)\"")
                } catch let error as BasecampError {
                    guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
                }
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    // MARK: - Refusal

    func testABadWindowStartIsAUsageErrorBeforeAnyRequest() async throws {
        let (account, transport) = makeClient(
            body: Data(#"{"schedule_entries":[],"recurring_schedule_entry_occurrences":[],"assignables":[]}"#.utf8))
        for bad in ["June 1, 2026", "2026-6-1", "2026-02-30", "2026-06-01T00:00:00Z", ""] {
            for call in [
                { try await account.reports.upcomingMerged(windowStartsOn: bad, windowEndsOn: "2026-06-30") },
                { try await account.reports.myUpcomingScheduleMerged(windowStartsOn: bad, windowEndsOn: "2026-06-30") },
            ] as [() async throws -> MergedUpcomingSchedule] {
                do {
                    _ = try await call()
                    XCTFail("Expected a usage error for \(bad)")
                } catch let error as BasecampError {
                    guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
                }
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    // MARK: - Pass-through

    func testTheReadsErrorIsTheCompositesError() async throws {
        let (account, transport) = makeClient(status: 404, body: Data(#"{"error":"Not found"}"#.utf8))
        do {
            _ = try await account.reports.upcomingMerged(windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30")
            XCTFail("Expected not_found")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// A read-only composite keeps the caller's options, cache policy included
    /// (SPEC §18 rule 7): nothing is replaced with networkOnly.
    func testTheCallersRequestOptionsReachTheReadUnchanged() async throws {
        let (account, transport) = makeClient(
            body: try fixtureBody(operation: "ReportsMyUpcomingScheduleMerged"))
        let options = RequestOptions(headers: ["X-Request-Tag": "tag"])
            .with(TraceKey.self, "trace-7f3a")
            .with(CachePolicy.Key.self, .default)

        _ = try await account.reports.upcomingMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", requestOptions: options)
        _ = try await account.reports.myUpcomingScheduleMerged(
            windowStartsOn: "2026-06-01", windowEndsOn: "2026-06-30", requestOptions: options)

        XCTAssertEqual(transport.requests.count, 2)
        for recorded in transport.requests {
            XCTAssertEqual(recorded.requestOptions?[TraceKey.self], "trace-7f3a")
            XCTAssertEqual(recorded.requestOptions?[CachePolicy.Key.self], .default)
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
            XCTAssertNotEqual(recorded.request.value(forHTTPHeaderField: "Cache-Control"), "no-cache")
        }
    }
}
