// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct GetTodolistOptions: Sendable {
    /// When true, the response also carries what the list holds, so one request renders a whole list: `remaining_todos`, `plain_text_description` (when the list has a description), and, for a to-do list but not a group, its `groups` (each expanded the same way) and `recently_completed_todos`. Only this read honors it: BC3's `todolists#show` casts `expanded` to a boolean, and no other route that renders a Todolist passes it.
    public var expanded: Bool?

    public init(expanded: Bool? = nil) {
        self.expanded = expanded
    }
}

public struct ListTodolistOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(status: String? = nil, page: Int? = nil, maxItems: Int? = nil) {
        self.status = status
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageTodolistOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, page: Int? = nil) {
        self.status = status
        self.page = page
    }
}


public final class TodolistsService: BaseService, @unchecked Sendable {
    public func create(todosetId: Int, req: CreateTodolistRequest) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "Todolists", operation: "CreateTodolist", resourceType: "todolist", isMutation: true, resourceId: todosetId),
            method: "POST",
            path: "/todosets/\(todosetId)/todolists.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodolist")
        )
    }

    public func get(id: Int, options: GetTodolistOptions? = nil) async throws -> Todolist {
        var queryItems: [URLQueryItem] = []
        if let expanded = options?.expanded {
            queryItems.append(URLQueryItem(name: "expanded", value: String(expanded)))
        }
        return try await request(
            OperationInfo(service: "Todolists", operation: "GetTodolistOrGroup", resourceType: "todolist_or_group", isMutation: false, resourceId: id),
            method: "GET",
            path: "/todolists/\(id)" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetTodolistOrGroup")
        )
    }

    public func list(todosetId: Int, options: ListTodolistOptions? = nil) async throws -> ListResult<Todolist> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Todolists", operation: "ListTodolists", resourceType: "todolist", isMutation: false, resourceId: todosetId),
            path: "/todosets/\(todosetId)/todolists.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListTodolists")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(todosetId: Int, options: ListPageTodolistOptions? = nil, continuation: String? = nil) async throws -> Page<Todolist> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Todolists", operation: "ListTodolists", resourceType: "todolist", isMutation: false, resourceId: todosetId),
            path: "/todosets/\(todosetId)/todolists.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListTodolists")
        )
    }

    public func reposition(todolistId: Int, req: RepositionTodolistRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Todolists", operation: "RepositionTodolist", resourceType: "todolist", isMutation: true, resourceId: todolistId),
            method: "PUT",
            path: "/todosets/todolists/\(todolistId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTodolist")
        )
    }

    public func replace(id: Int, req: UpdateTodolistOrGroupRequest) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "Todolists", operation: "UpdateTodolistOrGroup", resourceType: "todolist_or_group", isMutation: true, resourceId: id),
            method: "PUT",
            path: "/todolists/\(id)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTodolistOrGroup")
        )
    }
}
