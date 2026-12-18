// Hand-written update / edit surface for TodosService.
import Foundation
import BasecampSDKCore

/// Request parameters for ``TodosService/update(todoId:req:)``.
/// Every field is optional: a `nil` field is left off the PUT, and Basecamp
/// keeps what a PUT leaves out. A set empty value clears: `""` for a string or
/// date, `[]` for an ID list.
public struct UpdateTodoRequest: Codable, Sendable {
    public var assigneeIds: [Int]?
    public var completionSubscriberIds: [Int]?
    public var content: String?
    public var description: String?
    public var dueOn: String?
    public var notify: Bool?
    /// How the to-do repeats. Sent only when set, so leaving it `nil` keeps
    /// the current schedule. A schedule whose `frequency` is `""`
    /// (`RecurrenceFrequency(rawValue: "")`) stops the to-do repeating.
    public var repetitionScheduleAttributes: TodoRepetitionScheduleAttributes?
    public var startsOn: String?

    public init(
        assigneeIds: [Int]? = nil,
        completionSubscriberIds: [Int]? = nil,
        content: String? = nil,
        description: String? = nil,
        dueOn: String? = nil,
        notify: Bool? = nil,
        repetitionScheduleAttributes: TodoRepetitionScheduleAttributes? = nil,
        startsOn: String? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.completionSubscriberIds = completionSubscriberIds
        self.content = content
        self.description = description
        self.dueOn = dueOn
        self.notify = notify
        self.repetitionScheduleAttributes = repetitionScheduleAttributes
        self.startsOn = startsOn
    }
}

/// A todo's writable state as read, handed to the
/// ``TodosService/edit(todoId:_:)`` closure. Only the fields the closure
/// assigns are sent; Basecamp keeps the rest. Clearing a field means
/// assigning it empty (`""` for strings and dates, `[]` for ID lists).
/// Assigning the value already read still sends it.
public struct TodoFields: Sendable {
    /// Text content (the server rejects an empty one).
    public var content: String { didSet { assigned.insert(.content) } }
    /// Rich text description (HTML). Set `""` to clear.
    public var description: String { didSet { assigned.insert(.description) } }
    /// Complete list of assigned person IDs. Set `[]` to clear.
    public var assigneeIds: [Int] { didSet { assigned.insert(.assigneeIds) } }
    /// Complete list of person IDs notified on completion. Set `[]` to clear.
    public var completionSubscriberIds: [Int] { didSet { assigned.insert(.completionSubscriberIds) } }
    /// Due date (YYYY-MM-DD). Set `""` to clear; Basecamp clears the start
    /// date with it.
    public var dueOn: String { didSet { assigned.insert(.dueOn) } }
    /// Start date (YYYY-MM-DD). Set `""` to clear. On a to-do with no due
    /// date, Basecamp makes a start date the due date too.
    public var startsOn: String { didSet { assigned.insert(.startsOn) } }
    /// Send directive, not todo state: never populated from the current todo,
    /// and sent only when true, asking the server to notify assignees about
    /// this write. It rides along with a stored field: a closure that assigns
    /// only `notify` sends no PUT.
    public var notify: Bool
    /// Write-only, like `notify`: never populated from the current todo, and
    /// sent only when set, so leaving it `nil` keeps the current schedule. A
    /// schedule whose `frequency` is `""` (`RecurrenceFrequency(rawValue: "")`)
    /// stops the to-do repeating.
    public var repetitionScheduleAttributes: TodoRepetitionScheduleAttributes?

    /// The stored fields the closure assigned. Property observers don't run
    /// during initialization, so seeding leaves it empty.
    enum Field: Sendable { case content, description, assigneeIds, completionSubscriberIds, dueOn, startsOn }
    private(set) var assigned: Set<Field> = []

    init(from todo: Todo) {
        content = todo.content
        description = todo.description ?? ""
        assigneeIds = (todo.assignees ?? []).map { $0.id.value }
        completionSubscriberIds = (todo.completionSubscribers ?? []).map { $0.id.value }
        // A `CalendarDate` re-renders exactly the YYYY-MM-DD it decoded.
        dueOn = todo.dueOn?.description ?? ""
        // A start date with no due date is a legacy row Basecamp heals on its
        // next save by dropping the start date (bc3 `Todo`), so it reads as no
        // start date.
        startsOn = todo.dueOn == nil ? "" : todo.startsOn?.description ?? ""
        notify = false
        repetitionScheduleAttributes = nil
    }

    /// The PUT body: each assigned field, notify only when true, and the
    /// repetition schedule only when set.
    var partialBody: PartialReplaceTodoRequest {
        PartialReplaceTodoRequest(
            assigneeIds: assigned.contains(.assigneeIds) ? assigneeIds : nil,
            completionSubscriberIds: assigned.contains(.completionSubscriberIds) ? completionSubscriberIds : nil,
            content: assigned.contains(.content) ? content : nil,
            description: assigned.contains(.description) ? description : nil,
            dueOn: assigned.contains(.dueOn) ? dueOn : nil,
            notify: notify ? true : nil,
            repetitionScheduleAttributes: repetitionScheduleAttributes,
            startsOn: assigned.contains(.startsOn) ? startsOn : nil)
    }

    /// Whether the closure gave the PUT anything to send.
    var sendsNothing: Bool {
        assigned.isEmpty && repetitionScheduleAttributes == nil
    }
}

// `update` and `edit`, composed from the generated `get` and the internal
// `replacePartial` — hooks observe the wire operations (`ReplaceTodo`, and
// `GetTodo` first for `edit`), not a synthetic composite.
//
// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113), so both
// send only what the caller set. Basecamp settles the dates itself: a start
// date fills an empty due date, and clearing the due date clears the start
// date. Use `replace` to write the whole writable state; it sends each unset
// field cleared.
extension TodosService {
    /// Sets the given fields on a todo in one PUT, with no read. A `nil` field
    /// is left off the PUT, so Basecamp keeps it; a set empty value clears it.
    /// `notify` is sent only when true. A request with nothing set is sent as
    /// an empty body.
    public func update(todoId: Int, req: UpdateTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        try await replacePartial(todoId: todoId, req: PartialReplaceTodoRequest(
            assigneeIds: req.assigneeIds,
            completionSubscriberIds: req.completionSubscriberIds,
            content: req.content,
            description: req.description,
            dueOn: req.dueOn,
            notify: req.notify == true ? true : nil,
            repetitionScheduleAttributes: req.repetitionScheduleAttributes,
            startsOn: req.startsOn
        ), requestOptions: requestOptions)
    }

    /// GETs the todo, hands the closure its writable state (``TodoFields``),
    /// and PUTs only the fields the closure assigned. Assigning the value it
    /// read still sends it; a field it never assigns is left off, so Basecamp
    /// keeps it. Clearing a field means assigning it empty (`""` / `[]`).
    ///
    /// A closure that assigns no stored field (`notify` alone is a directive,
    /// not a field) sends no PUT, and `edit` returns the todo it read. If the
    /// closure throws, nothing is written.
    ///
    /// ```swift
    /// try await account.todos.edit(todoId: 123) {
    ///     $0.content = "🚨 " + $0.content
    ///     $0.dueOn = "" // clears the due date
    /// }
    /// ```
    ///
    /// The closure runs on the caller's actor: `isolation` defaults to
    /// `#isolation`, so a `@MainActor` caller's closure runs on the main actor
    /// and may touch its state, in Swift 5 and Swift 6 language modes alike.
    public func edit(
        todoId: Int, requestOptions: RequestOptions = .init(),
        isolation: isolated (any Actor)? = #isolation,
        _ mutate: (inout TodoFields) throws -> Void
    ) async throws -> Todo {
        let todo = try await get(todoId: todoId, requestOptions: try requestOptions.forMergeRead())
        var fields = TodoFields(from: todo)
        try mutate(&fields)
        if fields.sendsNothing { return todo }
        return try await replacePartial(todoId: todoId, req: fields.partialBody, requestOptions: requestOptions)
    }
}
