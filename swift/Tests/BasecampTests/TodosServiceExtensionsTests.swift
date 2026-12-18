import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// Thread-safe capture of requests seen by the mock transport.
private final class RequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var _methods: [String] = []
    private var _putBody: [String: Any]?

    var methods: [String] { lock.withLock { _methods } }
    var putBody: [String: Any]? { lock.withLock { _putBody } }

    func record(_ request: URLRequest) {
        lock.withLock {
            _methods.append(request.httpMethod ?? "?")
            if request.httpMethod == "PUT", let data = request.httpBody ?? request.bodyStreamData() {
                _putBody = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
        }
    }
}

extension URLRequest {
    /// URLSession moves httpBody into a stream in some paths; drain it if needed.
    fileprivate func bodyStreamData() -> Data? {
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

private final class OperationRecorder: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _operations: [String] = []

    var operations: [String] { lock.withLock { _operations } }

    func onOperationStart(_ info: OperationInfo) {
        lock.withLock { _operations.append(info.operation) }
    }
}

/// A repeating to-do: the full todo plus the ten-key `repetition_schedule`
/// read shape.
func repeatingTodoJSON() -> [String: Any] {
    var todo = fullTodoJSON()
    todo["repetition_schedule"] = [
        "frequency": "every_week", "days": [4], "hour": 0, "minute": 0,
        "week_instance": NSNull(), "week_interval": NSNull(), "month_interval": NSNull(),
        "start_date": "2024-02-01", "duration": NSNull(), "end_date": NSNull(),
    ] as [String: Any]
    return todo
}

/// The full todo with neither a due date nor a start date.
func undatedTodoJSON() -> [String: Any] {
    var todo = fullTodoJSON()
    todo.removeValue(forKey: "due_on")
    todo.removeValue(forKey: "starts_on")
    return todo
}

/// Full todo JSON on wire (snake_case) keys, with description, dates,
/// an assignee, and a completion subscriber populated.
func fullTodoJSON(id: Int = 42) -> [String: Any] {
    [
        "id": id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z",
        "updated_at": "2026-01-01T00:00:00Z",
        "title": "Buy milk",
        "inherits_status": true,
        "type": "Todo",
        "url": "https://3.basecampapi.com/999999999/buckets/1/todos/\(id).json",
        "app_url": "https://3.basecamp.com/999999999/buckets/1/todos/\(id)",
        "content": "Buy milk",
        "description": "<p>From the store</p>",
        "due_on": "2024-03-01",
        "starts_on": "2024-02-01",
        "assignees": [["id": 100, "name": "Jane Doe"] as [String: Any]],
        "completion_subscribers": [["id": 555, "name": "Sub Scriber"] as [String: Any]],
        "completed": false,
        "parent": [
            "id": 2, "title": "Todolist", "type": "Todolist",
            "url": "https://3.basecampapi.com/999999999/buckets/1/todolists/2.json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/todolists/2"
        ] as [String: Any],
        "bucket": ["id": 1, "name": "Project", "type": "Project"] as [String: Any],
        "creator": ["id": 1, "name": "Test User"] as [String: Any],
        "description_attachments": []
    ]
}

/// An actor that edits a todo and touches its own state inside the closure.
/// That compiles only because the closure is isolated to the caller.
private actor TodoEditingActor {
    private(set) var contentSeen: String?

    func edit(_ account: AccountClient) async throws {
        _ = try await account.todos.edit(todoId: 42) { fields in
            self.contentSeen = fields.content
            fields.content = "x"
        }
    }
}

final class TodosServiceExtensionsTests: XCTestCase {

    // MARK: - isolation (SE-0420)

    /// The closure runs on the caller's actor, so a `@MainActor` caller's
    /// closure runs on the main thread. Without `isolation: #isolation` it
    /// ran on the cooperative pool in a Swift 5 client, and a Swift 6 client
    /// couldn't capture main-actor state in it at all.
    @MainActor
    func testEdit_closureRunsOnTheCallersActor() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)
        var ranOnMainThread = false

        _ = try await account.todos.edit(todoId: 42) { fields in
            ranOnMainThread = Thread.isMainThread
            fields.content = "x"
        }

        XCTAssertTrue(ranOnMainThread)
    }

    /// The same for any actor: the closure mutates the calling actor's state
    /// synchronously.
    func testEdit_closureRunsOnACallingActor() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)
        let caller = TodoEditingActor()

        try await caller.edit(account)

        let seen = await caller.contentSeen
        XCTAssertEqual(seen, "Buy milk")
    }

    private func makeTodosClient(
        log: RequestLog,
        hooks: (any BasecampHooks)? = nil,
        todo: [String: Any] = fullTodoJSON()
    ) throws -> AccountClient {
        let todoData = try JSONSerialization.data(withJSONObject: todo)
        let transport = MockTransport { request in
            log.record(request)
            return (
                todoData,
                makeHTTPResponse(
                    url: request.url!.absoluteString,
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"]
                )
            )
        }
        return makeTestAccountClient(transport: transport, hooks: hooks)
    }

    // MARK: - update (one PUT of the set fields)

    func testUpdate_isOnePutOfExactlyTheSetFields() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        let todo = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(content: "Updated task"))

        XCTAssertEqual(todo.id, 42)
        XCTAssertEqual(log.methods, ["PUT"], "update makes no read")
        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body as NSDictionary, ["content": "Updated task"] as NSDictionary)
    }

    func testUpdate_explicitEmptyValuesAreSent() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.update(
            todoId: 42, req: UpdateTodoRequest(assigneeIds: [], description: "", dueOn: ""))

        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(
            body as NSDictionary,
            ["assignee_ids": [Int](), "description": "", "due_on": ""] as NSDictionary,
            "a clear is sent as itself, and nothing unset rides along")
    }

    func testUpdate_notifyOnlyWhenTrue() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(content: "ping", notify: true))
        XCTAssertEqual(try XCTUnwrap(log.putBody)["notify"] as? Bool, true)

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(content: "ping", notify: false))
        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content": "ping"] as NSDictionary)
    }

    /// A request that sets nothing goes out as it is, like `cards.update`.
    func testUpdate_nothingSetSendsAnEmptyBody() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest())

        XCTAssertEqual(log.methods, ["PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody).count, 0)
    }

    /// Basecamp settles the dates itself, so a start date alone is sent alone.
    func testUpdate_startDateAloneIsSentAlone() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log, todo: undatedTodoJSON())

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(startsOn: "2024-02-01"))

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["starts_on": "2024-02-01"] as NSDictionary)
    }

    func testUpdate_hooksObserveReplaceOnly() async throws {
        let log = RequestLog()
        let recorder = OperationRecorder()
        let account = try makeTodosClient(log: log, hooks: recorder)

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(content: "observed"))

        XCTAssertEqual(recorder.operations, ["ReplaceTodo"])
    }

    // MARK: - edit (a PUT of the assigned fields)

    func testEdit_sendsOnlyTheAssignedFields() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        let todo = try await account.todos.edit(todoId: 42) { fields in
            XCTAssertEqual(fields.content, "Buy milk")
            XCTAssertEqual(fields.description, "<p>From the store</p>")
            XCTAssertEqual(fields.assigneeIds, [100])
            XCTAssertEqual(fields.dueOn, "2024-03-01")
            fields.content = "🚨 " + fields.content
        }

        XCTAssertEqual(todo.id, 42)
        XCTAssertEqual(log.methods, ["GET", "PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content": "🚨 Buy milk"] as NSDictionary)
    }

    /// Tracking is by assignment, never by comparing with the read.
    func testEdit_assigningTheValueReadStillSendsIt() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.edit(todoId: 42) { fields in
            fields.description = fields.description
            fields.dueOn = "2024-03-01"
        }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["description": "<p>From the store</p>", "due_on": "2024-03-01"] as NSDictionary)
    }

    /// Mutating a list in place is an assignment too.
    func testEdit_mutatingAListInPlaceSendsIt() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.edit(todoId: 42) { $0.assigneeIds.append(7) }

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["assignee_ids": [100, 7]] as NSDictionary)
    }

    func testEdit_clearsArePresentAndEmpty() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.edit(todoId: 42) { fields in
            fields.description = ""
            fields.assigneeIds = []
            fields.completionSubscriberIds = []
            fields.dueOn = ""
        }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["description": "", "assignee_ids": [Int](), "completion_subscriber_ids": [Int](), "due_on": ""] as NSDictionary,
            "Basecamp clears the start date with the due date; edit does not send it")
    }

    func testEdit_assigningNothingSendsNoPutAndReturnsTheRead() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        let todo = try await account.todos.edit(todoId: 42) { fields in
            _ = fields.content
            fields.notify = false
        }

        XCTAssertEqual(log.methods, ["GET"])
        XCTAssertEqual(todo.content, "Buy milk")
    }

    func testEdit_notifyOnlyWhenTrue() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.edit(todoId: 42) { fields in
            fields.content = "ping"
            fields.notify = true
        }

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content": "ping", "notify": true] as NSDictionary)
    }

    /// `notify` is a directive, not a field: on its own it makes no PUT,
    /// whichever value it is given.
    func testEdit_notifyAloneSendsNoPut() async throws {
        for notify in [true, false] {
            let log = RequestLog()
            let account = try makeTodosClient(log: log)

            let todo = try await account.todos.edit(todoId: 42) { $0.notify = notify }

            XCTAssertEqual(log.methods, ["GET"], "notify \(notify)")
            XCTAssertEqual(todo.id, 42)
        }
    }

    func testEdit_closureErrorAbortsWithoutPut() async throws {
        struct Abort: Error {}
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        do {
            _ = try await account.todos.edit(todoId: 42) { fields in
                fields.content = "never written"
                throw Abort()
            }
            XCTFail("expected the closure error to propagate")
        } catch is Abort {
            // expected
        }

        XCTAssertEqual(log.methods, ["GET"], "no PUT after a closure error")
    }

    func testEdit_hooksObserveGetThenReplace() async throws {
        let log = RequestLog()
        let recorder = OperationRecorder()
        let account = try makeTodosClient(log: log, hooks: recorder)

        _ = try await account.todos.edit(todoId: 42) { fields in
            fields.content = "observed"
        }

        XCTAssertEqual(recorder.operations, ["GetTodo", "ReplaceTodo"])
    }

    /// A legacy row holding a start date with no due date reads as undated.
    func testEdit_legacyStartDateWithoutDueDateReadsAsUndated() async throws {
        let log = RequestLog()
        var legacy = fullTodoJSON()
        legacy.removeValue(forKey: "due_on")
        let account = try makeTodosClient(log: log, todo: legacy)

        _ = try await account.todos.edit(todoId: 42) { fields in
            XCTAssertEqual(fields.startsOn, "")
            fields.content = "Renamed"
        }

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content": "Renamed"] as NSDictionary)
    }

    // MARK: - repetition schedule (write-only, sent only when set)

    func testUpdate_sendsRepetitionScheduleOnlyWhenSet() async throws {
        let unsetLog = RequestLog()
        let unset = try makeTodosClient(log: unsetLog, todo: repeatingTodoJSON())
        _ = try await unset.todos.update(todoId: 42, req: UpdateTodoRequest(content: "New title"))
        let unsetBody = try XCTUnwrap(unsetLog.putBody)
        XCTAssertNil(unsetBody["repetition_schedule_attributes"], "an unset schedule must not be sent")
        XCTAssertNil(unsetBody["repetition_schedule"], "the read shape must never be sent back")

        let setLog = RequestLog()
        let set = try makeTodosClient(log: setLog, todo: repeatingTodoJSON())
        _ = try await set.todos.update(todoId: 42, req: UpdateTodoRequest(
            repetitionScheduleAttributes: TodoRepetitionScheduleAttributes(
                schedule: TodoRepetitionPattern(frequency: .everyWeek), repeatsUntil: "2024-06-30")))
        let setBody = try XCTUnwrap(setLog.putBody)
        XCTAssertEqual(
            setBody as NSDictionary,
            ["repetition_schedule_attributes": ["schedule": ["frequency": "every_week"], "repeats_until": "2024-06-30"]]
                as NSDictionary)
    }

    func testUpdate_blankFrequencyStopsRepeating() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log, todo: repeatingTodoJSON())

        _ = try await account.todos.update(todoId: 42, req: UpdateTodoRequest(
            repetitionScheduleAttributes: TodoRepetitionScheduleAttributes(
                schedule: TodoRepetitionPattern(frequency: RecurrenceFrequency(rawValue: "")))))

        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(
            body["repetition_schedule_attributes"] as? NSDictionary,
            ["schedule": ["frequency": ""]] as NSDictionary,
            "the stop is a blank frequency, never null or omitted")
    }

    func testEdit_sendsRepetitionScheduleOnlyWhenClosureSetsIt() async throws {
        let unsetLog = RequestLog()
        let unset = try makeTodosClient(log: unsetLog, todo: repeatingTodoJSON())
        _ = try await unset.todos.edit(todoId: 42) { fields in
            XCTAssertNil(fields.repetitionScheduleAttributes, "never populated from the GET")
            fields.content = "New title"
        }
        let unsetBody = try XCTUnwrap(unsetLog.putBody)
        XCTAssertNil(unsetBody["repetition_schedule_attributes"])
        XCTAssertNil(unsetBody["repetition_schedule"])

        let setLog = RequestLog()
        let set = try makeTodosClient(log: setLog, todo: repeatingTodoJSON())
        _ = try await set.todos.edit(todoId: 42) { fields in
            fields.repetitionScheduleAttributes = TodoRepetitionScheduleAttributes(
                schedule: TodoRepetitionPattern(frequency: .customWeek, weekInterval: 2))
        }
        let setBody = try XCTUnwrap(setLog.putBody)
        XCTAssertEqual(
            setBody as NSDictionary,
            ["repetition_schedule_attributes": ["schedule": ["frequency": "custom_week", "week_interval": 2]]]
                as NSDictionary)
    }

    func testGet_decodesRepetitionSchedule() async throws {
        let data = try JSONSerialization.data(withJSONObject: repeatingTodoJSON())
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 200, data: data))

        let todo = try await account.todos.get(todoId: 42)

        let schedule = try XCTUnwrap(todo.repetitionSchedule)
        XCTAssertEqual(schedule.frequency, .everyWeek)
        XCTAssertEqual(schedule.days, [4])
        XCTAssertEqual(schedule.startDate.description, "2024-02-01")
        XCTAssertNil(schedule.weekInterval)
        XCTAssertNil(schedule.endDate)
    }

    // MARK: - replace (full-replacement PUT, explicit clears)

    func testReplace_sendsEveryUnsetClearableFieldClearedWithNoGet() async throws {
        let log = RequestLog()
        let recorder = OperationRecorder()
        let account = try makeTodosClient(log: log, hooks: recorder)

        let todo = try await account.todos.replace(todoId: 42, req: ReplaceTodoRequest(content: "the whole new todo"))

        XCTAssertEqual(todo.id, 42)
        XCTAssertEqual(log.methods, ["PUT"], "replace must not GET")
        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["content"] as? String, "the whole new todo")
        XCTAssertEqual(body["description"] as? String, "")
        XCTAssertEqual(body["assignee_ids"] as? [Int], [])
        XCTAssertEqual(body["completion_subscriber_ids"] as? [Int], [])
        XCTAssertEqual(body["due_on"] as? String, "")
        XCTAssertEqual(body["starts_on"] as? String, "")
        // A send directive and the repetition schedule are never filled, and nothing is null.
        XCTAssertNil(body["notify"])
        XCTAssertNil(body["repetition_schedule_attributes"])
        XCTAssertFalse(body.values.contains { $0 is NSNull }, "a fill never sends null")
        XCTAssertEqual(Set(body.keys), ["content", "description", "assignee_ids", "completion_subscriber_ids", "due_on", "starts_on"])
        XCTAssertEqual(recorder.operations, ["ReplaceTodo"])
    }

    /// bc3's `Todo#starts_on=` fills a blank due date with the start date, so a
    /// replace naming only a start date sends that day as the due date too.
    func testReplace_startDateAloneIsSentWithTheSameDueDate() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.replace(
            todoId: 42, req: ReplaceTodoRequest(content: "c", startsOn: "2024-02-01"))

        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["starts_on"] as? String, "2024-02-01")
        XCTAssertEqual(body["due_on"] as? String, "2024-02-01")
    }

    /// A value the caller set wins over the fill, an explicit "" included.
    func testReplace_callerSetValuesWinOverTheFill() async throws {
        let log = RequestLog()
        let account = try makeTodosClient(log: log)

        _ = try await account.todos.replace(todoId: 42, req: ReplaceTodoRequest(
            assigneeIds: [7],
            completionSubscriberIds: [8],
            content: "c",
            description: "<p>kept</p>",
            dueOn: "2024-03-01",
            notify: true,
            startsOn: "2024-02-01"))

        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["assignee_ids"] as? [Int], [7])
        XCTAssertEqual(body["completion_subscriber_ids"] as? [Int], [8])
        XCTAssertEqual(body["description"] as? String, "<p>kept</p>")
        XCTAssertEqual(body["due_on"] as? String, "2024-03-01", "a set due date is not replaced by the start date")
        XCTAssertEqual(body["starts_on"] as? String, "2024-02-01")
        XCTAssertEqual(body["notify"] as? Bool, true)

        _ = try await account.todos.replace(
            todoId: 42, req: ReplaceTodoRequest(content: "c", dueOn: "", startsOn: "2024-02-01"))
        let cleared = try XCTUnwrap(log.putBody)
        XCTAssertEqual(cleared["due_on"] as? String, "", "an explicit \"\" due date is the caller's, not the default's")
    }

    // MARK: - description_attachments dimension decode

    /// The API pairs a Todo's rich-text description with a
    /// description_attachments array whose pixel dimensions arrive
    /// float-spelled (1024.0) for images and null for non-image blobs.
    /// Swift's JSONDecoder decodes both faithfully: 1024.0 → 1024 into
    /// Int32?, and null → nil. This is a decode-only assertion — re-encode
    /// omission of nil dimensions is a separate, documented SDK-wide encoder
    /// behavior, out of scope for this response field (see SPEC.md §10).
    func testDescriptionAttachmentsDecodeDimensions() async throws {
        var todo = fullTodoJSON(id: 77)
        todo["description_attachments"] = [
            [
                "id": 1069480000,
                "sgid": "BAh7CEki-img",
                "filename": "leto-schematic.png",
                "content_type": "image/png",
                "byte_size": 284111,
                "download_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/img/download/leto-schematic.png",
                "width": 1024.0,
                "height": 768,
                "previewable": true,
                "preview_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/img/previews/leto-schematic.png",
                "thumbnail_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/img/thumbnails/leto-schematic.png",
            ] as [String: Any],
            [
                "id": 1069480001,
                "sgid": "BAh7CEki-pdf",
                "filename": "leto-spec.pdf",
                "content_type": "application/pdf",
                "byte_size": 1048576,
                "download_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/pdf/download/leto-spec.pdf",
                "width": NSNull(),
                "height": NSNull(),
                "previewable": false,
                "preview_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/pdf/previews/leto-spec.pdf",
                "thumbnail_url": "https://3.basecampapi.com/999999999/buckets/1/blobs/pdf/thumbnails/leto-spec.pdf",
            ] as [String: Any],
        ]
        let data = try JSONSerialization.data(withJSONObject: todo)
        let transport = MockTransport(statusCode: 200, data: data)
        let account = makeTestAccountClient(transport: transport)

        let decoded: Todo = try await account.todos.get(todoId: 77)
        XCTAssertEqual(decoded.descriptionAttachments.count, 2)

        let image = decoded.descriptionAttachments[0]
        XCTAssertEqual(image.filename, "leto-schematic.png")
        // Float-spelled 1024.0 decodes to 1024.
        XCTAssertEqual(image.width, Int32(1024))
        XCTAssertEqual(image.height, Int32(768))
        XCTAssertTrue(image.previewable)

        let pdf = decoded.descriptionAttachments[1]
        XCTAssertEqual(pdf.contentType, "application/pdf")
        // null dimensions decode to nil, not a sentinel 0.
        XCTAssertNil(pdf.width)
        XCTAssertNil(pdf.height)
    }
}

// SPEC §18 / §13: a composite hands its request options to every request it makes.
extension TodosServiceExtensionsTests {
    func testUpdateAndEditPassTheirRequestOptionsToEveryRequest() async throws {
        let executor = TestExecutor { _ in
            ExecutorResponse(
                status: 200, headers: ["Content-Type": "application/json"],
                body: try JSONSerialization.data(withJSONObject: fullTodoJSON()))
        }
        let todos = try makeExecutorClient(executor).forAccount("999999999").todos

        _ = try await todos.update(todoId: 42, req: UpdateTodoRequest(content: "x"), requestOptions: tracedOptions)
        _ = try await todos.edit(todoId: 42, requestOptions: tracedOptions) { $0.content = "y" }

        XCTAssertEqual(executor.requests.map(\.method), ["PUT", "GET", "PUT"])
        XCTAssertTrue(allTraced(executor.requests))
    }
}
