// Hand-written merge-safe update / edit surface for TodosService.
import Foundation
import BasecampSDKCore

/// Request parameters for the merge-safe ``TodosService/update(todoId:req:)``.
/// Every field is optional: a `nil` field is left untouched on the todo,
/// guaranteed. An explicitly-passed empty array is a set (clears the list).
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

/// A todo's full writable state, handed to the ``TodosService/edit(todoId:_:)``
/// closure. The whole value is PUT back to the server, so clearing a field
/// means setting it empty (`""` for strings and dates, `[]` for ID lists) —
/// there is no third state.
public struct TodoFields: Sendable {
    /// Text content (required; the server rejects an empty one).
    public var content: String
    /// Rich text description (HTML). Set `""` to clear.
    public var description: String
    /// Complete list of assigned person IDs. Set `[]` to clear.
    public var assigneeIds: [Int]
    /// Complete list of person IDs notified on completion. Set `[]` to clear.
    public var completionSubscriberIds: [Int]
    /// Due date (YYYY-MM-DD). Set `""` to clear.
    public var dueOn: String
    /// Start date (YYYY-MM-DD). Set `""` to clear.
    public var startsOn: String
    /// Send directive, not todo state: never populated from the current todo
    /// and sent only when true, asking the server to notify assignees about
    /// this write.
    public var notify: Bool
    /// Write-only, like `notify`: never populated from the current todo, and
    /// sent only when set, so leaving it `nil` keeps the current schedule. A
    /// schedule whose `frequency` is `""` (`RecurrenceFrequency(rawValue: "")`)
    /// stops the to-do repeating.
    public var repetitionScheduleAttributes: TodoRepetitionScheduleAttributes?

    init(from todo: Todo) {
        content = todo.content
        description = todo.description ?? ""
        assigneeIds = (todo.assignees ?? []).map { $0.id.value }
        completionSubscriberIds = (todo.completionSubscribers ?? []).map { $0.id.value }
        // A `CalendarDate` re-renders exactly the YYYY-MM-DD it decoded, so
        // the date this composite resends is byte-identical to the one read.
        dueOn = todo.dueOn?.description ?? ""
        // A start date with no due date is a legacy row Basecamp heals on its
        // next save by dropping the start date (bc3 `Todo`), so it reads as no
        // start date: a write that leaves it untouched clears both dates.
        startsOn = todo.dueOn == nil ? "" : todo.startsOn?.description ?? ""
        notify = false
        repetitionScheduleAttributes = nil
    }
}

// Merge-safe `update` and read-modify-write `edit`, composed from the public
// `get` and `replace` methods — hooks observe the two wire operations
// (`GetTodo` then `ReplaceTodo`), not a synthetic composite.
//
// Neither is atomic: there is no conditional-update signal on this endpoint,
// so a concurrent write between the GET and PUT is overwritten — last write
// wins for the whole representation. The window is one round-trip. Use
// `replace` to overwrite deliberately.
extension TodosService {
    /// Sets the given fields on a todo and preserves everything else: GETs
    /// the current todo, overlays the explicitly-set (non-`nil`) request
    /// fields, and PUTs the full representation back. A `nil` field is
    /// untouched, guaranteed; an explicitly-passed empty array clears.
    /// A repeating to-do keeps its schedule unless
    /// `repetitionScheduleAttributes` is set: the schedule is never sent back,
    /// and Basecamp keeps one a PUT doesn't mention.
    ///
    /// Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn` clears
    /// `startsOn` too, and a `startsOn` on a to-do with no due date becomes its
    /// `dueOn` as well. Clearing both dates stops a repeating to-do.
    ///
    /// Not atomic — see the extension docs for the GET→PUT race.
    public func update(todoId: Int, req: UpdateTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        var fields = TodoFields(from: try await get(todoId: todoId, requestOptions: try requestOptions.forMergeRead()))
        let currentDueOn = fields.dueOn
        if let content = req.content { fields.content = content }
        if let description = req.description { fields.description = description }
        if let assigneeIds = req.assigneeIds { fields.assigneeIds = assigneeIds }
        if let subscriberIds = req.completionSubscriberIds { fields.completionSubscriberIds = subscriberIds }
        if let dueOn = req.dueOn { fields.dueOn = dueOn }
        if let startsOn = req.startsOn { fields.startsOn = startsOn }
        if let notify = req.notify { fields.notify = notify }
        if let schedule = req.repetitionScheduleAttributes { fields.repetitionScheduleAttributes = schedule }
        Self.settleDates(&fields, currentDueOn: currentDueOn)
        return try await putFields(todoId: todoId, fields: fields, requestOptions: requestOptions)
    }

    /// Applies a read-modify-write closure to a todo: GETs the current todo,
    /// hands the closure the full writable representation (``TodoFields``),
    /// and PUTs the whole thing back. Clearing a field means setting it empty
    /// (`""` / `[]`) — an untouched field keeps its current value. If the
    /// closure throws, the edit aborts and nothing is written.
    ///
    /// Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn` clears
    /// `startsOn` too, and a `startsOn` on a to-do with no due date becomes its
    /// `dueOn` as well. A repeating to-do keeps its schedule unless the closure
    /// sets `repetitionScheduleAttributes`.
    ///
    /// ```swift
    /// try await account.todos.edit(todoId: 123) {
    ///     $0.content = "🚨 " + $0.content
    ///     $0.dueOn = "" // clearing = setting empty on a full object
    /// }
    /// ```
    ///
    /// Not atomic — see the extension docs for the GET→PUT race.
    public func edit(
        todoId: Int, requestOptions: RequestOptions = .init(), _ mutate: (inout TodoFields) throws -> Void
    ) async throws -> Todo {
        var fields = TodoFields(from: try await get(todoId: todoId, requestOptions: try requestOptions.forMergeRead()))
        let currentDueOn = fields.dueOn
        try mutate(&fields)
        Self.settleDates(&fields, currentDueOn: currentDueOn)
        return try await putFields(todoId: todoId, fields: fields, requestOptions: requestOptions)
    }

    /// PUTs the full writable state via `replace`: content, description, both
    /// ID lists and both dates are always sent, empties included, so a clear
    /// is `""` or `[]` on the wire and holds whether or not the server clears
    /// what a body omits (SPEC §18, Explicit Clears). After `settleDates` a
    /// start date never travels without a due date, so `replace`'s own fill of
    /// an unset due date from the start date never comes into play here.
    /// notify goes out only when true; the repetition schedule only when set.
    private func putFields(todoId: Int, fields: TodoFields, requestOptions: RequestOptions) async throws -> Todo {
        try await replace(todoId: todoId, req: ReplaceTodoRequest(
            assigneeIds: fields.assigneeIds,
            completionSubscriberIds: fields.completionSubscriberIds,
            content: fields.content,
            description: fields.description,
            dueOn: fields.dueOn,
            notify: fields.notify ? true : nil,
            repetitionScheduleAttributes: fields.repetitionScheduleAttributes,
            startsOn: fields.startsOn
        ), requestOptions: requestOptions)
    }

    /// Makes the dates the PUT sends the dates Basecamp will store. A to-do
    /// with a start date always has a due date: Basecamp's `Todo#starts_on=`
    /// fills a blank due date with the start date, and a blank due date clears
    /// the start date. So a start date left without a due date means one of
    /// two things. When the to-do had a due date, the write cleared it, and the
    /// start date goes with it. When it had none, the write set a start date,
    /// and the due date becomes that day too.
    private static func settleDates(_ fields: inout TodoFields, currentDueOn: String) {
        if fields.dueOn.isEmpty && !fields.startsOn.isEmpty {
            if currentDueOn.isEmpty {
                fields.dueOn = fields.startsOn
            } else {
                fields.startsOn = ""
            }
        }
    }
}
