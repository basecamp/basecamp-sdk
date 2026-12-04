// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListSubtaskOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageSubtaskOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `SubtasksService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SubtasksServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.subtasks` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SubtasksServiceProtocol: Sendable {
    func complete(subtaskId: Int) async throws
    func create(recordingId: Int, req: CreateSubtaskRequest) async throws -> Subtask
    func delete(subtaskId: Int) async throws
    func get(subtaskId: Int) async throws -> Subtask
    func list(recordingId: Int, options: ListSubtaskOptions?) async throws -> ListResult<Subtask>
    func listPage(recordingId: Int, options: ListPageSubtaskOptions?, continuation: String?) async throws -> Page<Subtask>
    func reposition(subtaskId: Int, req: RepositionSubtaskRequest) async throws
    func uncomplete(subtaskId: Int) async throws
    func update(subtaskId: Int, req: UpdateSubtaskRequest) async throws -> Subtask
}

extension SubtasksServiceProtocol {
    public func list(recordingId: Int) async throws -> ListResult<Subtask> {
        return try await list(recordingId: recordingId, options: nil)
    }
    public func listPage(recordingId: Int) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil)
    }
    public func listPage(recordingId: Int, options: ListPageSubtaskOptions?) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil)
    }
    public func listPage(recordingId: Int, continuation: String?) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation)
    }
}

extension SubtasksServiceProtocol where Self: BasecampFake {
    public func complete(subtaskId: Int) async throws {
        throw NotFakedError(service: "SubtasksService", method: "complete")
    }
    public func create(recordingId: Int, req: CreateSubtaskRequest) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "create")
    }
    public func delete(subtaskId: Int) async throws {
        throw NotFakedError(service: "SubtasksService", method: "delete")
    }
    public func get(subtaskId: Int) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "get")
    }
    public func list(recordingId: Int, options: ListSubtaskOptions?) async throws -> ListResult<Subtask> {
        throw NotFakedError(service: "SubtasksService", method: "list")
    }
    public func listPage(recordingId: Int, options: ListPageSubtaskOptions?, continuation: String?) async throws -> Page<Subtask> {
        throw NotFakedError(service: "SubtasksService", method: "listPage")
    }
    public func reposition(subtaskId: Int, req: RepositionSubtaskRequest) async throws {
        throw NotFakedError(service: "SubtasksService", method: "reposition")
    }
    public func uncomplete(subtaskId: Int) async throws {
        throw NotFakedError(service: "SubtasksService", method: "uncomplete")
    }
    public func update(subtaskId: Int, req: UpdateSubtaskRequest) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "update")
    }
}

public final class SubtasksService: BaseService, @unchecked Sendable {
    public func complete(subtaskId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "CompleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "POST",
            path: "/subtasks/\(subtaskId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "CompleteSubtask")
        )
    }

    public func create(recordingId: Int, req: CreateSubtaskRequest) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "CreateSubtask", resourceType: "subtask", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/subtasks.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateSubtask")
        )
    }

    public func delete(subtaskId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "DeleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "DELETE",
            path: "/subtasks/\(subtaskId)",
            retryConfig: Metadata.retryConfig(for: "DeleteSubtask")
        )
    }

    public func get(subtaskId: Int) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "GetSubtask", resourceType: "subtask", isMutation: false, resourceId: subtaskId),
            method: "GET",
            path: "/subtasks/\(subtaskId)",
            retryConfig: Metadata.retryConfig(for: "GetSubtask")
        )
    }

    public func list(recordingId: Int, options: ListSubtaskOptions? = nil) async throws -> ListResult<Subtask> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Subtasks", operation: "ListSubtasks", resourceType: "subtask", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/subtasks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListSubtasks")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(recordingId: Int, options: ListPageSubtaskOptions? = nil, continuation: String? = nil) async throws -> Page<Subtask> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Subtasks", operation: "ListSubtasks", resourceType: "subtask", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/subtasks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListSubtasks")
        )
    }

    public func reposition(subtaskId: Int, req: RepositionSubtaskRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "RepositionSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "PUT",
            path: "/subtasks/\(subtaskId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionSubtask")
        )
    }

    public func uncomplete(subtaskId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "UncompleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "DELETE",
            path: "/subtasks/\(subtaskId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "UncompleteSubtask")
        )
    }

    public func update(subtaskId: Int, req: UpdateSubtaskRequest) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "UpdateSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "PUT",
            path: "/subtasks/\(subtaskId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubtask")
        )
    }
}

extension SubtasksService: SubtasksServiceProtocol {}
