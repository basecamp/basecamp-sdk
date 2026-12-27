// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedSubtask
import BasecampSharedTodoBucket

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
    func complete(subtaskId: Int, requestOptions: RequestOptions) async throws
    func completeByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions) async throws
    func create(recordingId: Int, req: CreateSubtaskRequest, requestOptions: RequestOptions) async throws -> Subtask
    func delete(subtaskId: Int, requestOptions: RequestOptions) async throws
    func get(subtaskId: Int, requestOptions: RequestOptions) async throws -> Subtask
    func list(recordingId: Int, options: ListSubtaskOptions?, requestOptions: RequestOptions) async throws -> ListResult<Subtask>
    func listPage(recordingId: Int, options: ListPageSubtaskOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Subtask>
    func reposition(subtaskId: Int, req: RepositionSubtaskRequest, requestOptions: RequestOptions) async throws
    func uncomplete(subtaskId: Int, requestOptions: RequestOptions) async throws
    func uncompleteByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions) async throws
    func update(subtaskId: Int, req: UpdateSubtaskRequest, requestOptions: RequestOptions) async throws -> Subtask
}

extension SubtasksServiceProtocol {
    @_alwaysEmitIntoClient public func complete(subtaskId: Int) async throws {
        try await complete(subtaskId: subtaskId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func completeByLink(_ link: SubtaskCompletionLink) async throws {
        try await completeByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateSubtaskRequest) async throws -> Subtask {
        return try await create(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(subtaskId: Int) async throws {
        try await delete(subtaskId: subtaskId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(subtaskId: Int) async throws -> Subtask {
        return try await get(subtaskId: subtaskId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int) async throws -> ListResult<Subtask> {
        return try await list(recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, options: ListSubtaskOptions?) async throws -> ListResult<Subtask> {
        return try await list(recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, requestOptions: RequestOptions) async throws -> ListResult<Subtask> {
        return try await list(recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageSubtaskOptions?) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, continuation: String?) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageSubtaskOptions?, continuation: String?) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, requestOptions: RequestOptions) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageSubtaskOptions?, requestOptions: RequestOptions) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Subtask> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func reposition(subtaskId: Int, req: RepositionSubtaskRequest) async throws {
        try await reposition(subtaskId: subtaskId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uncomplete(subtaskId: Int) async throws {
        try await uncomplete(subtaskId: subtaskId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uncompleteByLink(_ link: SubtaskCompletionLink) async throws {
        try await uncompleteByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(subtaskId: Int, req: UpdateSubtaskRequest) async throws -> Subtask {
        return try await update(subtaskId: subtaskId, req: req, requestOptions: .init())
    }
}

extension SubtasksServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func complete(subtaskId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "complete", requirement: "complete(subtaskId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func completeByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "completeByLink", requirement: "completeByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateSubtaskRequest, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "create", requirement: "create(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(subtaskId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "delete", requirement: "delete(subtaskId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(subtaskId: Int, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "get", requirement: "get(subtaskId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, options: ListSubtaskOptions?, requestOptions: RequestOptions) async throws -> ListResult<Subtask> {
        throw NotFakedError(service: "SubtasksService", method: "list", requirement: "list(recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageSubtaskOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Subtask> {
        throw NotFakedError(service: "SubtasksService", method: "listPage", requirement: "listPage(recordingId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(subtaskId: Int, req: RepositionSubtaskRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "reposition", requirement: "reposition(subtaskId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uncomplete(subtaskId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "uncomplete", requirement: "uncomplete(subtaskId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uncompleteByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubtasksService", method: "uncompleteByLink", requirement: "uncompleteByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(subtaskId: Int, req: UpdateSubtaskRequest, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "SubtasksService", method: "update", requirement: "update(subtaskId:req:requestOptions:)")
    }
}

public final class SubtasksService: BaseService, @unchecked Sendable {
    /// Mark a subtask as completed
    public func complete(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "CompleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "POST",
            path: "/subtasks/\(subtaskId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "CompleteSubtask"),
            requestOptions: requestOptions
        )
    }

    /// `CompleteSubtask` sent to a server-provided `SubtaskCompletionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func completeByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "CompleteSubtask", resourceType: "subtask", isMutation: true),
            method: "POST",
            path: url,
            retryConfig: Metadata.retryConfig(for: "CompleteSubtask"),
            requestOptions: requestOptions
        )
    }

    /// Create a subtask under a to-do or a card
    public func create(recordingId: Int, req: CreateSubtaskRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "CreateSubtask", resourceType: "subtask", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/subtasks.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateSubtask"),
            requestOptions: requestOptions
        )
    }

    /// Delete a subtask
    public func delete(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "DeleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "DELETE",
            path: "/subtasks/\(subtaskId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteSubtask"),
            requestOptions: requestOptions
        )
    }

    /// Get a subtask by ID
    public func get(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "GetSubtask", resourceType: "subtask", isMutation: false, resourceId: subtaskId),
            method: "GET",
            path: "/subtasks/\(subtaskId).json",
            retryConfig: Metadata.retryConfig(for: "GetSubtask"),
            requestOptions: requestOptions
        )
    }

    /// List a recording's subtasks, in position order
    public func list(recordingId: Int, options: ListSubtaskOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Subtask> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Subtasks", operation: "ListSubtasks", resourceType: "subtask", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/subtasks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListSubtasks"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(recordingId: Int, options: ListPageSubtaskOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Subtask> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Subtasks", operation: "ListSubtasks", resourceType: "subtask", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/subtasks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListSubtasks"),
            requestOptions: requestOptions
        )
    }

    /// Move a subtask to a new position among its siblings
    public func reposition(subtaskId: Int, req: RepositionSubtaskRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "RepositionSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "PUT",
            path: "/subtasks/\(subtaskId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionSubtask"),
            requestOptions: requestOptions
        )
    }

    /// Mark a subtask as not completed
    public func uncomplete(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "UncompleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "DELETE",
            path: "/subtasks/\(subtaskId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "UncompleteSubtask"),
            requestOptions: requestOptions
        )
    }

    /// `UncompleteSubtask` sent to a server-provided `SubtaskCompletionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func uncompleteByLink(_ link: SubtaskCompletionLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "UncompleteSubtask", resourceType: "subtask", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "UncompleteSubtask"),
            requestOptions: requestOptions
        )
    }

    /// Update a subtask
    public func update(subtaskId: Int, req: UpdateSubtaskRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "UpdateSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "PUT",
            path: "/subtasks/\(subtaskId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubtask"),
            requestOptions: requestOptions
        )
    }
}

extension SubtasksService: SubtasksServiceProtocol {}
