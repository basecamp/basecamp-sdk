import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// Thread-safe capture of requests seen by the mock transport.
private final class ScheduleEntryRequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var _methods: [String] = []
    private var _putBody: [String: Any]?

    var methods: [String] { lock.withLock { _methods } }
    var putBody: [String: Any]? { lock.withLock { _putBody } }

    func record(_ request: URLRequest) {
        lock.withLock {
            _methods.append(request.httpMethod ?? "?")
            if request.httpMethod == "PUT",
                let data = request.httpBody ?? request.scheduleEntryBodyStreamData()
            {
                _putBody = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
        }
    }
}

extension URLRequest {
    /// URLSession moves httpBody into a stream in some paths; drain it if needed.
    fileprivate func scheduleEntryBodyStreamData() -> Data? {
        guard let stream = httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}

private final class ScheduleEntryOperationRecorder: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _operations: [String] = []

    var operations: [String] { lock.withLock { _operations } }

    func onOperationStart(_ info: OperationInfo) {
        lock.withLock { _operations.append(info.operation) }
    }
}

/// Full schedule-entry JSON on wire (snake_case) keys, with a join link under
/// `join_url`, `highlighted: true`, and two participants. `url` is the entry's
/// own Basecamp API URL — the trap the `join_url` seeding exists to avoid.
private func fullScheduleEntryJSON(id: Int = 1069479523) -> [String: Any] {
    [
        "id": id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z",
        "updated_at": "2026-01-01T00:00:00Z",
        "title": "Team Meeting",
        "inherits_status": true,
        "type": "Schedule::Entry",
        "url": "https://3.basecampapi.com/999999999/buckets/1/schedule_entries/\(id).json",
        "app_url": "https://3.basecamp.com/999999999/buckets/1/schedule_entries/\(id)",
        "summary": "Team Meeting",
        "description": "<div>Agenda in the doc.</div>",
        "description_attachments": [] as [Any],
        "all_day": false,
        "starts_at": "2026-06-05T06:00:00Z",
        "ends_at": "2026-06-05T08:30:00Z",
        "join_url": "https://meet.example.com/team",
        "highlighted": true,
        "participants": [
            ["id": 1049715914, "name": "Victor Cooper"],
            ["id": 1049715915, "name": "Annie Bryan"],
        ],
        "parent": [
            "id": 1069479521,
            "title": "Schedule",
            "type": "Schedule",
            "url": "https://3.basecampapi.com/999999999/buckets/1/schedules/1069479521.json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/schedules/1069479521",
        ] as [String: Any],
        "bucket": ["id": 1, "name": "The Leto Laptop", "type": "Project"] as [String: Any],
        "creator": [
            "id": 1049715914,
            "name": "Victor Cooper",
            "email_address": "victor@honchodesign.com",
            "created_at": "2026-01-01T00:00:00Z",
            "updated_at": "2026-01-01T00:00:00Z",
        ] as [String: Any],
    ]
}

/// The `updateEntry` / `editEntry` composites and the `replaceEntry` beside them.
///
/// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113).
/// `updateEntry` reads the entry only to refuse a recurring one, then sends
/// one PUT of the fields the caller set; `editEntry` reads,
/// then PUTs the fields its closure assigned; `replaceEntry` writes the whole
/// writable state, sending an unset summary, description and all-day flag
/// cleared. An explicit `[]`, `""` or `false` is an address, and is sent.
final class SchedulesServiceExtensionsTests: XCTestCase {

    // MARK: - isolation (SE-0420)

    /// The closure runs on the caller's actor, so a `@MainActor` caller's
    /// closure runs on the main thread. Without `isolation: #isolation` it
    /// ran on the cooperative pool in a Swift 5 client, and a Swift 6 client
    /// couldn't capture main-actor state in it at all.
    @MainActor
    func testEdit_closureRunsOnTheCallersActor() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)
        var ranOnMainThread = false

        _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
            ranOnMainThread = Thread.isMainThread
            fields.summary = "x"
        }

        XCTAssertTrue(ranOnMainThread)
    }

    private func makeSchedulesClient(
        log: ScheduleEntryRequestLog,
        body: [String: Any]? = nil,
        hooks: (any BasecampHooks)? = nil
    ) throws -> AccountClient {
        let entryData = try JSONSerialization.data(withJSONObject: body ?? fullScheduleEntryJSON())
        let transport = MockTransport { request in
            log.record(request)
            return (
                entryData,
                makeHTTPResponse(
                    url: request.url!.absoluteString,
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"]
                )
            )
        }
        return makeTestAccountClient(transport: transport, hooks: hooks)
    }

    // MARK: - Recurring entries

    /// A recurring entry's GET lands on an occurrence (bc3's same-origin 302,
    /// followed with the credential): both composites refuse it, and a read
    /// answering for another entry, before a closure runs or a PUT is sent.
    func testTheCompositesRefuseARecurringEntryBeforeWriting() async throws {
        var recurring = fullScheduleEntryJSON()
        recurring["recurrence_schedule"] = [
            "frequency": "every_week", "hour": 9, "minute": 0, "start_date": "2026-06-05",
        ] as [String: Any]
        for (body, fragment) in [(recurring, "recurs;"), (fullScheduleEntryJSON(id: 1069479999), "answered for")] {
            let log = ScheduleEntryRequestLog()
            let account = try makeSchedulesClient(log: log, body: body)
            var ran = false
            do {
                _ = try await account.schedules.editEntry(entryId: 1069479523) { _ in ran = true }
                XCTFail("Expected a usage error")
            } catch let error as BasecampError {
                guard case .usage(let message, _) = error else { return XCTFail("Expected .usage, got \(error)") }
                XCTAssertTrue(message.contains(fragment) && message.contains("editEntry"), message)
            }
            XCTAssertFalse(ran)
            do {
                _ = try await account.schedules.updateEntry(
                    entryId: 1069479523, req: UpdateScheduleEntryRequest(summary: "x"))
                XCTFail("Expected a usage error")
            } catch let error as BasecampError {
                guard case .usage(let message, _) = error else { return XCTFail("Expected .usage, got \(error)") }
                XCTAssertTrue(message.contains(fragment) && message.contains("updateEntry"), message)
            }
            XCTAssertEqual(log.methods, ["GET", "GET"], "no PUT after either refusal")
        }
    }

    /// The read revalidates like editEntry's (SPEC §18 rule 7), and nothing
    /// from it is written.
    func testUpdateEntry_readRevalidates() async throws {
        let executor = TestExecutor { _ in
            ExecutorResponse(
                status: 200, headers: ["Content-Type": "application/json"],
                body: try JSONSerialization.data(withJSONObject: fullScheduleEntryJSON()))
        }
        let schedules = try makeExecutorClient(executor).forAccount("999999999").schedules
        let options = RequestOptions(headers: ["X-Trace": "t"]).with(CachePolicy.Key.self, .cacheOnly)

        _ = try await schedules.updateEntry(
            entryId: 1069479523, req: UpdateScheduleEntryRequest(summary: "x"), requestOptions: options)

        XCTAssertEqual(executor.requests.map(\.method), ["GET", "PUT"])
        let get = executor.requests[0]
        XCTAssertEqual(get.header("Cache-Control"), "no-cache")
        XCTAssertEqual(get.requestOptions[CachePolicy.Key.self], .networkOnly)
        XCTAssertEqual(get.header("X-Trace"), "t", "the caller's other headers still ride")
    }

    // MARK: - updateEntry (one PUT of the set fields)

    func testUpdateEntry_isOnePutOfExactlyTheSetFields() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        let entry = try await account.schedules.updateEntry(
            entryId: 1069479523, req: UpdateScheduleEntryRequest(summary: "Team Sync"))

        XCTAssertEqual(entry.id, 1069479523)
        XCTAssertEqual(log.methods, ["GET", "PUT"], "a read to refuse a recurring entry, then the PUT")
        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["summary": "Team Sync"] as NSDictionary)
    }

    func testUpdateEntry_explicitEmptiesReachTheWire() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.updateEntry(
            entryId: 1069479523,
            req: UpdateScheduleEntryRequest(description: "", highlighted: false, participantIds: [], url: ""))

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["description": "", "highlighted": false, "participant_ids": [Int](), "url": ""] as NSDictionary)
    }

    /// The request spells the join link `url`; the response spells it `join_url`.
    func testUpdateEntry_joinLinkUsesTheRequestSpelling() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.updateEntry(
            entryId: 1069479523,
            req: UpdateScheduleEntryRequest(highlighted: true, url: "https://meet.example.com/new-room"))

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["url": "https://meet.example.com/new-room", "highlighted": true] as NSDictionary)
    }

    /// An all-day bound is a bare date, sent as the caller wrote it.
    func testUpdateEntry_sendsAnAllDayBareDateVerbatim() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.updateEntry(
            entryId: 1069479523,
            req: UpdateScheduleEntryRequest(allDay: true, endsAt: "2026-06-05", startsAt: "2026-06-05"))

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["all_day": true, "starts_at": "2026-06-05", "ends_at": "2026-06-05"] as NSDictionary)
    }

    func testUpdateEntry_nothingSetSendsAnEmptyBody() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.updateEntry(entryId: 1069479523, req: UpdateScheduleEntryRequest())

        XCTAssertEqual(log.methods, ["GET", "PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody).count, 0)
    }

    func testUpdateEntry_hooksObserveGetThenReplace() async throws {
        let log = ScheduleEntryRequestLog()
        let recorder = ScheduleEntryOperationRecorder()
        let account = try makeSchedulesClient(log: log, hooks: recorder)

        _ = try await account.schedules.updateEntry(
            entryId: 1069479523, req: UpdateScheduleEntryRequest(summary: "observed"))

        XCTAssertEqual(recorder.operations, ["GetScheduleEntry", "ReplaceScheduleEntry"])
    }

    // MARK: - editEntry (a PUT of the assigned fields)

    /// Every field is seeded so the closure can inspect it — and `url` is
    /// seeded from `join_url`, never from the entry's own `url`.
    func testEditEntry_seedsEveryFieldForReadingFromJoinUrl() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
            XCTAssertEqual(fields.summary, "Team Meeting")
            XCTAssertEqual(fields.startsAt, "2026-06-05T06:00:00Z")
            XCTAssertEqual(fields.endsAt, "2026-06-05T08:30:00Z")
            XCTAssertEqual(fields.description, "<div>Agenda in the doc.</div>")
            XCTAssertEqual(fields.allDay, false)
            XCTAssertEqual(fields.url, "https://meet.example.com/team")
            XCTAssertEqual(fields.highlighted, true)
            XCTAssertEqual(fields.participantIds, [1049715914, 1049715915])
            XCTAssertFalse(fields.notify)
            fields.summary = "Team Sync"
        }

        XCTAssertEqual(log.methods, ["GET", "PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["summary": "Team Sync"] as NSDictionary)
    }

    /// Tracking is by setter invocation, not a snapshot diff: the closure
    /// assigns exactly what the GET returned, and both are still sent.
    func testEditEntry_assigningTheReadValueStillSendsIt() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
            fields.url = fields.url
            fields.highlighted = fields.highlighted
            fields.startsAt = fields.startsAt
        }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["url": "https://meet.example.com/team", "highlighted": true, "starts_at": "2026-06-05T06:00:00Z"]
                as NSDictionary)
    }

    func testEditEntry_explicitEmptiesReachTheWire() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
            fields.description = ""
            fields.url = ""
            fields.highlighted = false
            fields.participantIds = []
        }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["description": "", "url": "", "highlighted": false, "participant_ids": [Int]()] as NSDictionary)
    }

    func testEditEntry_assigningNothingSendsNoPutAndReturnsTheRead() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        let entry = try await account.schedules.editEntry(entryId: 1069479523) { _ in }

        XCTAssertEqual(log.methods, ["GET"])
        XCTAssertEqual(entry.summary, "Team Meeting")
    }

    /// `notify` is a directive: alone it makes no PUT, and beside a stored
    /// field it rides along only when true. BC3 checks the key's presence, so
    /// a sent `false` would recompute a draft's subscribers like `true`.
    func testEditEntry_notifyRidesAlongOnlyWithAStoredField() async throws {
        for notify in [true, false] {
            let log = ScheduleEntryRequestLog()
            let account = try makeSchedulesClient(log: log)

            _ = try await account.schedules.editEntry(entryId: 1069479523) { $0.notify = notify }
            XCTAssertEqual(log.methods, ["GET"], "notify \(notify) alone")

            _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
                fields.summary = "Team Sync"
                fields.notify = notify
            }
            let expected: NSDictionary =
                notify ? ["summary": "Team Sync", "notify": true] : ["summary": "Team Sync"]
            XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, expected, "notify \(notify)")
        }
    }

    /// `updateEntry` sends `notify` only when true, like `editEntry`.
    func testUpdateEntry_sendsNotifyOnlyWhenTrue() async throws {
        for notify in [true, false] {
            let log = ScheduleEntryRequestLog()
            let account = try makeSchedulesClient(log: log)

            _ = try await account.schedules.updateEntry(
                entryId: 1069479523, req: .init(notify: notify, summary: "Revised"))

            let expected: NSDictionary =
                notify ? ["summary": "Revised", "notify": true] : ["summary": "Revised"]
            XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, expected, "notify \(notify)")
        }
    }

    /// Mutating a list in place goes through its setter, so it counts as an
    /// assignment and sends the whole list.
    func testEditEntry_appendingAParticipantSendsTheList() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.editEntry(entryId: 1069479523) { $0.participantIds.append(7) }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["participant_ids": [1049715914, 1049715915, 7]] as NSDictionary)
    }

    func testEditEntry_closureErrorAbortsWithoutPut() async throws {
        struct Abort: Error {}
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        do {
            _ = try await account.schedules.editEntry(entryId: 1069479523) { fields in
                fields.summary = "never written"
                throw Abort()
            }
            XCTFail("expected the closure error to propagate")
        } catch is Abort {
            // expected
        }

        XCTAssertEqual(log.methods, ["GET"], "no PUT after a closure error")
    }

    // MARK: - replaceEntry (server-native verbatim PUT)

    /// SPEC §18 rule 6: the generated single-request method stays reachable
    /// under a name that says what it does. A full payload, and still exactly
    /// one PUT — no GET at index 0.
    func testReplaceEntry_sendsVerbatimWithNoGet() async throws {
        let log = ScheduleEntryRequestLog()
        let recorder = ScheduleEntryOperationRecorder()
        let account = try makeSchedulesClient(log: log, hooks: recorder)

        let entry = try await account.schedules.replaceEntry(
            entryId: 1069479523,
            req: ReplaceScheduleEntryRequest(
                endsAt: "2026-07-01T17:00:00Z",
                startsAt: "2026-07-01T09:00:00Z",
                summary: "Offsite"))

        XCTAssertEqual(entry.id, 1069479523)
        XCTAssertEqual(log.methods, ["PUT"], "replaceEntry must not GET")
        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["summary"] as? String, "Offsite")
        // A participant list, join link and highlight left unset stay off the
        // wire, and Basecamp keeps them.
        XCTAssertFalse(body.keys.contains("participant_ids"))
        XCTAssertFalse(body.keys.contains("url"))
        XCTAssertFalse(body.keys.contains("highlighted"))
        XCTAssertFalse(body.keys.contains("notify"), "notify is a send directive and is never filled")
        // The other members left unset are sent cleared (SPEC §18, Explicit
        // Clears): Basecamp keeps what a body omits, so the clear is explicit.
        XCTAssertEqual(body["description"] as? String, "")
        XCTAssertEqual(body["all_day"] as? Bool, false)
        XCTAssertEqual(recorder.operations, ["ReplaceScheduleEntry"])
    }

    func testReplaceEntry_sendsAnUnsetSummaryAsEmpty() async throws {
        let log = ScheduleEntryRequestLog()
        let account = try makeSchedulesClient(log: log)

        _ = try await account.schedules.replaceEntry(
            entryId: 1069479523,
            req: ReplaceScheduleEntryRequest(
                allDay: true, description: "<p>kept</p>",
                endsAt: "2026-07-01", startsAt: "2026-07-01"))

        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["summary"] as? String, "")
        XCTAssertEqual(body["all_day"] as? Bool, true, "a caller-set value wins over the fill")
        XCTAssertEqual(body["description"] as? String, "<p>kept</p>")
        XCTAssertFalse(body.values.contains { $0 is NSNull }, "a fill never sends null")
    }
}

// SPEC §18 / §13: a composite hands its request options to every request it makes.
extension SchedulesServiceExtensionsTests {
    func testUpdateEntryAndEditEntryPassTheirRequestOptionsToEveryRequest() async throws {
        let executor = TestExecutor { _ in
            ExecutorResponse(
                status: 200, headers: ["Content-Type": "application/json"],
                body: try JSONSerialization.data(withJSONObject: fullScheduleEntryJSON()))
        }
        let schedules = try makeExecutorClient(executor).forAccount("999999999").schedules

        _ = try await schedules.updateEntry(
            entryId: 1069479523, req: UpdateScheduleEntryRequest(summary: "x"), requestOptions: tracedOptions)
        _ = try await schedules.editEntry(entryId: 1069479523, requestOptions: tracedOptions) { $0.summary = "y" }

        XCTAssertEqual(executor.requests.map(\.method), ["GET", "PUT", "GET", "PUT"])
        XCTAssertTrue(allTraced(executor.requests))
    }
}
