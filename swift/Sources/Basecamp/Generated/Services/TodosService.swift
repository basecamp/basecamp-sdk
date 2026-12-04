// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListTodoOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    public var completed: Bool?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        status: String? = nil,
        completed: Bool? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.status = status
        self.completed = completed
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageTodoOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    public var completed: Bool?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, completed: Bool? = nil, page: Int? = nil) {
        self.status = status
        self.completed = completed
        self.page = page
    }
}

public struct ListTodosetTodosTodoOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    public var completed: Bool?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        status: String? = nil,
        completed: Bool? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.status = status
        self.completed = completed
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListTodosetTodosPageTodoOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    public var completed: Bool?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, completed: Bool? = nil, page: Int? = nil) {
        self.status = status
        self.completed = completed
        self.page = page
    }
}


public final class TodosService: BaseService, @unchecked Sendable {
    public func complete(todoId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "CompleteTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "POST",
            path: "/todos/\(todoId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "CompleteTodo")
        )
    }

    public func create(todolistId: Int, req: CreateTodoRequest) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "CreateTodo", resourceType: "todo", isMutation: true, resourceId: todolistId),
            method: "POST",
            path: "/todolists/\(todolistId)/todos.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodo")
        )
    }

    public func createTodosetTodo(bucketId: Int, todosetId: Int, req: CreateTodosetTodoRequest) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "CreateTodosetTodo", resourceType: "todo", isMutation: true, projectId: bucketId, resourceId: todosetId),
            method: "POST",
            path: "/buckets/\(bucketId)/todosets/\(todosetId)/todos.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodosetTodo")
        )
    }

    public func get(todoId: Int) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "GetTodo", resourceType: "todo", isMutation: false, resourceId: todoId),
            method: "GET",
            path: "/todos/\(todoId)",
            retryConfig: Metadata.retryConfig(for: "GetTodo")
        )
    }

    public func list(todolistId: Int, options: ListTodoOptions? = nil) async throws -> ListResult<Todo> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let completed = options?.completed {
            queryItems.append(URLQueryItem(name: "completed", value: String(completed)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Todos", operation: "ListTodos", resourceType: "todo", isMutation: false, resourceId: todolistId),
            path: "/todolists/\(todolistId)/todos.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListTodos")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(todolistId: Int, options: ListPageTodoOptions? = nil, continuation: String? = nil) async throws -> Page<Todo> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let completed = options?.completed {
            queryItems.append(URLQueryItem(name: "completed", value: String(completed)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Todos", operation: "ListTodos", resourceType: "todo", isMutation: false, resourceId: todolistId),
            path: "/todolists/\(todolistId)/todos.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListTodos")
        )
    }

    public func listTodosetTodos(bucketId: Int, todosetId: Int, options: ListTodosetTodosTodoOptions? = nil) async throws -> ListResult<Todo> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let completed = options?.completed {
            queryItems.append(URLQueryItem(name: "completed", value: String(completed)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Todos", operation: "ListTodosetTodos", resourceType: "todo", isMutation: false, projectId: bucketId, resourceId: todosetId),
            path: "/buckets/\(bucketId)/todosets/\(todosetId)/todos.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListTodosetTodos")
        )
    }

    /// Reads one page of `listTodosetTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions? = nil, continuation: String? = nil) async throws -> Page<Todo> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let completed = options?.completed {
            queryItems.append(URLQueryItem(name: "completed", value: String(completed)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Todos", operation: "ListTodosetTodos", resourceType: "todo", isMutation: false, projectId: bucketId, resourceId: todosetId),
            path: "/buckets/\(bucketId)/todosets/\(todosetId)/todos.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListTodosetTodos")
        )
    }

    public func replace(todoId: Int, req: ReplaceTodoRequest) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "ReplaceTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "PUT",
            path: "/todos/\(todoId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceTodo")
        )
    }

    public func reposition(todoId: Int, req: RepositionTodoRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "RepositionTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "PUT",
            path: "/todos/\(todoId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTodo")
        )
    }

    public func uncomplete(todoId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "UncompleteTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "DELETE",
            path: "/todos/\(todoId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "UncompleteTodo")
        )
    }
}
