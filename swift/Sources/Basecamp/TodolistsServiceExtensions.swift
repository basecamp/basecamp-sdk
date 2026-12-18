// Hand-written update / edit surface for TodolistsService.
import Foundation
import BasecampSDKCore

/// Request parameters for ``TodolistsService/update(id:req:)``.
/// Every field is optional: a `nil` field is left off the PUT, and Basecamp
/// keeps what a PUT leaves out. A set `""` description clears it.
public struct UpdateTodolistRequest: Codable, Sendable {
    public var description: String?
    public var name: String?
    /// `true` plots the list on the project's hill chart, `false` takes it off,
    /// and `nil` leaves it as it is. Basecamp refuses a body carrying only
    /// this (400), so set it beside the name; `edit` does that for you.
    public var trackTodolist: Bool?

    public init(
        description: String? = nil,
        name: String? = nil,
        trackTodolist: Bool? = nil
    ) {
        self.description = description
        self.name = name
        self.trackTodolist = trackTodolist
    }
}

/// A todolist's writable state as read, handed to the
/// ``TodolistsService/edit(id:_:)`` closure. Only the fields the closure
/// assigns are sent; Basecamp keeps the rest. Clearing the description means
/// assigning it `""`. Assigning the value already read still sends it.
public struct TodolistFields: Sendable {
    /// The list's name. The server presence-validates it, so it can't be
    /// cleared: assigning `""` is a usage error before any PUT.
    public var name: String { didSet { assigned.insert(.name) } }
    /// Rich text description (HTML). Set `""` to clear.
    public var description: String { didSet { assigned.insert(.description) } }
    /// Write-only: never populated from the current list, because no response
    /// says whether a list is tracked. Set `true` to plot the list on the
    /// project's hill chart or `false` to take it off; left `nil`, it isn't sent
    /// and nothing changes. Set with no other field, it is sent with the name
    /// the edit read, since Basecamp refuses it alone. That writes the read
    /// name back, so a rename made elsewhere after the read is reverted. To
    /// change tracking without touching the name, use
    /// `hillCharts.updateSettings(todosetId:req:)` with `tracked` or `untracked`.
    public var trackTodolist: Bool?

    /// The stored fields the closure assigned. Property observers don't run
    /// during initialization, so seeding leaves it empty.
    enum Field: Sendable { case name, description }
    private(set) var assigned: Set<Field> = []

    init(from todolist: Todolist) {
        name = todolist.name
        description = todolist.description
    }
}

// `update` and `edit`, composed from the generated `get` and the internal
// `replacePartial` — hooks observe the wire operations (`UpdateTodolistOrGroup`,
// and `GetTodolistOrGroup` first for `edit`), not a synthetic composite.
//
// BC3 renders a group through the same partial as a list, so a group IS a
// todolist here, and nothing branches on which one came back.
//
// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113), so both
// send only what the caller set. Use `replace` to write the whole writable
// state; it sends an unset description cleared.
extension TodolistsService {
    /// Sets the given fields on a todolist in one PUT, with no read. A `nil`
    /// field is left off the PUT, so Basecamp keeps it; a set `""` description
    /// clears it. A request with nothing set is sent as an empty body.
    public func update(id: Int, req: UpdateTodolistRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        try Self.refuseEmptyName(req.name)
        return try await replacePartial(
            id: id,
            req: PartialUpdateTodolistOrGroupRequest(
                description: req.description, name: req.name, trackTodolist: req.trackTodolist),
            requestOptions: requestOptions)
    }

    /// GETs the todolist, hands the closure its writable state
    /// (``TodolistFields``), and PUTs only the fields the closure assigned.
    /// Assigning the value it read still sends it; a field it never assigns is
    /// left off, so Basecamp keeps it.
    ///
    /// A closure that assigns nothing sends no PUT, and `edit` returns the
    /// todolist it read. One that sets only `trackTodolist` sends it beside
    /// the name as read, since Basecamp refuses a body carrying only
    /// `track_todolist`. If the closure throws, nothing is written.
    ///
    /// ```swift
    /// try await account.todolists.edit(id: 123) {
    ///     $0.name = "🚨 " + $0.name
    ///     $0.description = "" // clears the description
    /// }
    /// ```
    ///
    /// The closure runs on the caller's actor: `isolation` defaults to
    /// `#isolation`, so a `@MainActor` caller's closure runs on the main actor
    /// and may touch its state, in Swift 5 and Swift 6 language modes alike.
    public func edit(
        id: Int, requestOptions: RequestOptions = .init(),
        isolation: isolated (any Actor)? = #isolation,
        _ mutate: (inout TodolistFields) throws -> Void
    ) async throws -> Todolist {
        let todolist = try await get(id: id, requestOptions: try requestOptions.forMergeRead())
        var fields = TodolistFields(from: todolist)
        try mutate(&fields)
        if fields.assigned.isEmpty && fields.trackTodolist == nil { return todolist }
        // The one place `edit` sends a field the closure didn't assign:
        // Basecamp answers a body carrying only `track_todolist` with a 400,
        // so a tracking toggle on its own goes out beside the name as read.
        let name = fields.assigned.contains(.name) || fields.assigned.isEmpty ? fields.name : nil
        try Self.refuseEmptyName(name)
        return try await replacePartial(
            id: id,
            req: PartialUpdateTodolistOrGroupRequest(
                description: fields.assigned.contains(.description) ? fields.description : nil,
                name: name,
                trackTodolist: fields.trackTodolist),
            requestOptions: requestOptions)
    }

    /// A set name must not be empty: BC3 presence-validates it, so `""` can
    /// only be a 422, never a clear.
    private static func refuseEmptyName(_ name: String?) throws {
        guard name?.isEmpty != true else {
            throw BasecampError.usage(
                message: "Todolist name cannot be empty",
                hint: "The server presence-validates a todolist's name; set a non-empty name."
            )
        }
    }
}
