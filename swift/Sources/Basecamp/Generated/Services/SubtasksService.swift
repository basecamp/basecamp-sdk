// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class SubtasksService: BaseService, @unchecked Sendable {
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

    public func delete(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subtasks", operation: "DeleteSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "DELETE",
            path: "/subtasks/\(subtaskId)",
            retryConfig: Metadata.retryConfig(for: "DeleteSubtask"),
            requestOptions: requestOptions
        )
    }

    public func get(subtaskId: Int, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "GetSubtask", resourceType: "subtask", isMutation: false, resourceId: subtaskId),
            method: "GET",
            path: "/subtasks/\(subtaskId)",
            retryConfig: Metadata.retryConfig(for: "GetSubtask"),
            requestOptions: requestOptions
        )
    }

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

    public func update(subtaskId: Int, req: UpdateSubtaskRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "Subtasks", operation: "UpdateSubtask", resourceType: "subtask", isMutation: true, resourceId: subtaskId),
            method: "PUT",
            path: "/subtasks/\(subtaskId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubtask"),
            requestOptions: requestOptions
        )
    }
}
