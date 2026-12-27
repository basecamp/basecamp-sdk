// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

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


/// The body `replacePartial` sends: every member of `ReplaceTodoRequest`,
/// each optional, so the call sends exactly the members set. Internal: only
/// the service's own composites build one.
struct PartialReplaceTodoRequest: Encodable, Sendable {
    var assigneeIds: [Int]? = nil
    var completionSubscriberIds: [Int]? = nil
    var content: String? = nil
    var description: String? = nil
    var dueOn: String? = nil
    var notify: Bool? = nil
    var repetitionScheduleAttributes: TodoRepetitionScheduleAttributes? = nil
    var startsOn: String? = nil
}

/// The `TodosService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TodosServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.todos` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TodosServiceProtocol: Sendable {
    func complete(todoId: Int, requestOptions: RequestOptions) async throws
    func completeByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions) async throws
    func create(todolistId: Int, req: CreateTodoRequest, requestOptions: RequestOptions) async throws -> Todo
    func createTodosetTodo(bucketId: Int, todosetId: Int, req: CreateTodosetTodoRequest, requestOptions: RequestOptions) async throws -> Todo
    func get(todoId: Int, requestOptions: RequestOptions) async throws -> Todo
    func list(todolistId: Int, options: ListTodoOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todo>
    func listPage(todolistId: Int, options: ListPageTodoOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo>
    func listTodosetTodos(bucketId: Int, todosetId: Int, options: ListTodosetTodosTodoOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todo>
    func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo>
    func replace(todoId: Int, req: ReplaceTodoRequest, requestOptions: RequestOptions) async throws -> Todo
    func reposition(todoId: Int, req: RepositionTodoRequest, requestOptions: RequestOptions) async throws
    func uncomplete(todoId: Int, requestOptions: RequestOptions) async throws
    func uncompleteByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions) async throws
}

extension TodosServiceProtocol {
    @_alwaysEmitIntoClient public func complete(todoId: Int) async throws {
        try await complete(todoId: todoId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func completeByLink(_ link: TodoCompletionLink) async throws {
        try await completeByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(todolistId: Int, req: CreateTodoRequest) async throws -> Todo {
        return try await create(todolistId: todolistId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createTodosetTodo(bucketId: Int, todosetId: Int, req: CreateTodosetTodoRequest) async throws -> Todo {
        return try await createTodosetTodo(bucketId: bucketId, todosetId: todosetId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(todoId: Int) async throws -> Todo {
        return try await get(todoId: todoId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int) async throws -> ListResult<Todo> {
        return try await list(todolistId: todolistId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, options: ListTodoOptions?) async throws -> ListResult<Todo> {
        return try await list(todolistId: todolistId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, requestOptions: RequestOptions) async throws -> ListResult<Todo> {
        return try await list(todolistId: todolistId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodoOptions?) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, continuation: String?) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodoOptions?, continuation: String?) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodoOptions?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listTodosetTodos(bucketId: Int, todosetId: Int) async throws -> ListResult<Todo> {
        return try await listTodosetTodos(bucketId: bucketId, todosetId: todosetId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodos(bucketId: Int, todosetId: Int, options: ListTodosetTodosTodoOptions?) async throws -> ListResult<Todo> {
        return try await listTodosetTodos(bucketId: bucketId, todosetId: todosetId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodos(bucketId: Int, todosetId: Int, requestOptions: RequestOptions) async throws -> ListResult<Todo> {
        return try await listTodosetTodos(bucketId: bucketId, todosetId: todosetId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions?) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, continuation: String?) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions?, continuation: String?) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        return try await listTodosetTodosPage(bucketId: bucketId, todosetId: todosetId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func replace(todoId: Int, req: ReplaceTodoRequest) async throws -> Todo {
        return try await replace(todoId: todoId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reposition(todoId: Int, req: RepositionTodoRequest) async throws {
        try await reposition(todoId: todoId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uncomplete(todoId: Int) async throws {
        try await uncomplete(todoId: todoId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uncompleteByLink(_ link: TodoCompletionLink) async throws {
        try await uncompleteByLink(link, requestOptions: .init())
    }
}

extension TodosServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func complete(todoId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodosService", method: "complete", requirement: "complete(todoId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func completeByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodosService", method: "completeByLink", requirement: "completeByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(todolistId: Int, req: CreateTodoRequest, requestOptions: RequestOptions) async throws -> Todo {
        throw NotFakedError(service: "TodosService", method: "create", requirement: "create(todolistId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createTodosetTodo(bucketId: Int, todosetId: Int, req: CreateTodosetTodoRequest, requestOptions: RequestOptions) async throws -> Todo {
        throw NotFakedError(service: "TodosService", method: "createTodosetTodo", requirement: "createTodosetTodo(bucketId:todosetId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(todoId: Int, requestOptions: RequestOptions) async throws -> Todo {
        throw NotFakedError(service: "TodosService", method: "get", requirement: "get(todoId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, options: ListTodoOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todo> {
        throw NotFakedError(service: "TodosService", method: "list", requirement: "list(todolistId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodoOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        throw NotFakedError(service: "TodosService", method: "listPage", requirement: "listPage(todolistId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listTodosetTodos(bucketId: Int, todosetId: Int, options: ListTodosetTodosTodoOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todo> {
        throw NotFakedError(service: "TodosService", method: "listTodosetTodos", requirement: "listTodosetTodos(bucketId:todosetId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todo> {
        throw NotFakedError(service: "TodosService", method: "listTodosetTodosPage", requirement: "listTodosetTodosPage(bucketId:todosetId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func replace(todoId: Int, req: ReplaceTodoRequest, requestOptions: RequestOptions) async throws -> Todo {
        throw NotFakedError(service: "TodosService", method: "replace", requirement: "replace(todoId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(todoId: Int, req: RepositionTodoRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodosService", method: "reposition", requirement: "reposition(todoId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uncomplete(todoId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodosService", method: "uncomplete", requirement: "uncomplete(todoId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uncompleteByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodosService", method: "uncompleteByLink", requirement: "uncompleteByLink(_:requestOptions:)")
    }
}

public final class TodosService: BaseService, @unchecked Sendable {
    /// Mark a todo as complete
    public func complete(todoId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "CompleteTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "POST",
            path: "/todos/\(todoId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "CompleteTodo"),
            requestOptions: requestOptions
        )
    }

    /// `CompleteTodo` sent to a server-provided `TodoCompletionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func completeByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "CompleteTodo", resourceType: "todo", isMutation: true),
            method: "POST",
            path: url,
            retryConfig: Metadata.retryConfig(for: "CompleteTodo"),
            requestOptions: requestOptions
        )
    }

    /// Create a new todo in a todolist
    public func create(todolistId: Int, req: CreateTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "CreateTodo", resourceType: "todo", isMutation: true, resourceId: todolistId),
            method: "POST",
            path: "/todolists/\(todolistId)/todos.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodo"),
            requestOptions: requestOptions
        )
    }

    /// Create a to-do directly under a project's to-do set, outside any to-do list.
    public func createTodosetTodo(bucketId: Int, todosetId: Int, req: CreateTodosetTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "CreateTodosetTodo", resourceType: "todo", isMutation: true, projectId: bucketId, resourceId: todosetId),
            method: "POST",
            path: "/buckets/\(bucketId)/todosets/\(todosetId)/todos.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodosetTodo"),
            requestOptions: requestOptions
        )
    }

    /// Get a single todo by id, even one in the trash: its `status` is then `trashed`.
    public func get(todoId: Int, requestOptions: RequestOptions = .init()) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "GetTodo", resourceType: "todo", isMutation: false, resourceId: todoId),
            method: "GET",
            path: "/todos/\(todoId).json",
            retryConfig: Metadata.retryConfig(for: "GetTodo"),
            requestOptions: requestOptions
        )
    }

    /// List todos in a todolist
    public func list(todolistId: Int, options: ListTodoOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Todo> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodos"),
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
    public func listPage(todolistId: Int, options: ListPageTodoOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Todo> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodos"),
            requestOptions: requestOptions
        )
    }

    /// List the to-dos directly under a project's to-do set, outside any to-do list (loose to-dos).
    public func listTodosetTodos(bucketId: Int, todosetId: Int, options: ListTodosetTodosTodoOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Todo> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodosetTodos"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listTodosetTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listTodosetTodosPage(bucketId: Int, todosetId: Int, options: ListTodosetTodosPageTodoOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Todo> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodosetTodos"),
            requestOptions: requestOptions
        )
    }

    /// Replace a todo with a new complete representation.
    ///
    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `description` as `""`, `assigneeIds` as `[]`, `completionSubscriberIds` as `[]`, `dueOn` as `""`, `startsOn` as `""`.
    /// An unset `dueOn` beside a set `startsOn` is sent as `startsOn`.
    public func replace(todoId: Int, req: ReplaceTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        // Explicit clears (SPEC §18): an unset `description`, `assignee_ids`, `completion_subscriber_ids`, `due_on`, `starts_on`
        // is sent cleared, never left off the wire.
        var body = req
        if body.description == nil { body.description = "" }
        if body.assigneeIds == nil { body.assigneeIds = [] }
        if body.completionSubscriberIds == nil { body.completionSubscriberIds = [] }
        if body.dueOn == nil { body.dueOn = req.startsOn ?? "" }
        if body.startsOn == nil { body.startsOn = "" }
        return try await request(
            OperationInfo(service: "Todos", operation: "ReplaceTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "PUT",
            path: "/todos/\(todoId).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "ReplaceTodo"),
            requestOptions: requestOptions
        )
    }

    /// `replace` sending exactly the members `req` sets: no explicit
    /// clears and no required member (SPEC §18, Explicit Clears). Basecamp keeps
    /// what the body leaves out. Internal: the service's composites send through it.
    func replacePartial(todoId: Int, req: PartialReplaceTodoRequest, requestOptions: RequestOptions = .init()) async throws -> Todo {
        return try await request(
            OperationInfo(service: "Todos", operation: "ReplaceTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "PUT",
            path: "/todos/\(todoId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceTodo"),
            requestOptions: requestOptions
        )
    }

    /// Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
    public func reposition(todoId: Int, req: RepositionTodoRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "RepositionTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "PUT",
            path: "/todos/\(todoId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTodo"),
            requestOptions: requestOptions
        )
    }

    /// Mark a todo as incomplete
    public func uncomplete(todoId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "UncompleteTodo", resourceType: "todo", isMutation: true, resourceId: todoId),
            method: "DELETE",
            path: "/todos/\(todoId)/completion.json",
            retryConfig: Metadata.retryConfig(for: "UncompleteTodo"),
            requestOptions: requestOptions
        )
    }

    /// `UncompleteTodo` sent to a server-provided `TodoCompletionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func uncompleteByLink(_ link: TodoCompletionLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Todos", operation: "UncompleteTodo", resourceType: "todo", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "UncompleteTodo"),
            requestOptions: requestOptions
        )
    }
}

extension TodosService: TodosServiceProtocol {}
