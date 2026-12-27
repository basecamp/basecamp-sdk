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
import BasecampSharedTodolist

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


/// The body `replacePartial` sends: every member of `UpdateTodolistOrGroupRequest`,
/// each optional, so the call sends exactly the members set. Internal: only
/// the service's own composites build one.
struct PartialUpdateTodolistOrGroupRequest: Encodable, Sendable {
    var description: String? = nil
    var name: String? = nil
    var trackTodolist: Bool? = nil
}

/// The `TodolistsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TodolistsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.todolists` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TodolistsServiceProtocol: Sendable {
    func create(todosetId: Int, req: CreateTodolistRequest, requestOptions: RequestOptions) async throws -> Todolist
    func get(id: Int, options: GetTodolistOptions?, requestOptions: RequestOptions) async throws -> Todolist
    func list(todosetId: Int, options: ListTodolistOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todolist>
    func listPage(todosetId: Int, options: ListPageTodolistOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist>
    func reposition(todolistId: Int, req: RepositionTodolistRequest, requestOptions: RequestOptions) async throws
    func replace(id: Int, req: UpdateTodolistOrGroupRequest, requestOptions: RequestOptions) async throws -> Todolist
}

extension TodolistsServiceProtocol {
    @_alwaysEmitIntoClient public func create(todosetId: Int, req: CreateTodolistRequest) async throws -> Todolist {
        return try await create(todosetId: todosetId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(id: Int) async throws -> Todolist {
        return try await get(id: id, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(id: Int, options: GetTodolistOptions?) async throws -> Todolist {
        return try await get(id: id, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(id: Int, requestOptions: RequestOptions) async throws -> Todolist {
        return try await get(id: id, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func list(todosetId: Int) async throws -> ListResult<Todolist> {
        return try await list(todosetId: todosetId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todosetId: Int, options: ListTodolistOptions?) async throws -> ListResult<Todolist> {
        return try await list(todosetId: todosetId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todosetId: Int, requestOptions: RequestOptions) async throws -> ListResult<Todolist> {
        return try await list(todosetId: todosetId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, options: ListPageTodolistOptions?) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, continuation: String?) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, options: ListPageTodolistOptions?, continuation: String?) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, options: ListPageTodolistOptions?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todosetId: todosetId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func reposition(todolistId: Int, req: RepositionTodolistRequest) async throws {
        try await reposition(todolistId: todolistId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func replace(id: Int, req: UpdateTodolistOrGroupRequest) async throws -> Todolist {
        return try await replace(id: id, req: req, requestOptions: .init())
    }
}

extension TodolistsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(todosetId: Int, req: CreateTodolistRequest, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TodolistsService", method: "create", requirement: "create(todosetId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(id: Int, options: GetTodolistOptions?, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TodolistsService", method: "get", requirement: "get(id:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(todosetId: Int, options: ListTodolistOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todolist> {
        throw NotFakedError(service: "TodolistsService", method: "list", requirement: "list(todosetId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(todosetId: Int, options: ListPageTodolistOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        throw NotFakedError(service: "TodolistsService", method: "listPage", requirement: "listPage(todosetId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(todolistId: Int, req: RepositionTodolistRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodolistsService", method: "reposition", requirement: "reposition(todolistId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func replace(id: Int, req: UpdateTodolistOrGroupRequest, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TodolistsService", method: "replace", requirement: "replace(id:req:requestOptions:)")
    }
}

public final class TodolistsService: BaseService, @unchecked Sendable {
    /// Create a new todolist in a todoset
    public func create(todosetId: Int, req: CreateTodolistRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "Todolists", operation: "CreateTodolist", resourceType: "todolist", isMutation: true, resourceId: todosetId),
            method: "POST",
            path: "/todosets/\(todosetId)/todolists.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodolist"),
            requestOptions: requestOptions
        )
    }

    /// Get a single todolist or todolist group by id
    public func get(id: Int, options: GetTodolistOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        var queryItems: [URLQueryItem] = []
        if let expanded = options?.expanded {
            queryItems.append(URLQueryItem(name: "expanded", value: String(expanded)))
        }
        return try await request(
            OperationInfo(service: "Todolists", operation: "GetTodolistOrGroup", resourceType: "todolist_or_group", isMutation: false, resourceId: id),
            method: "GET",
            path: "/todolists/\(id).json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetTodolistOrGroup"),
            requestOptions: requestOptions
        )
    }

    /// List todolists in a todoset
    public func list(todosetId: Int, options: ListTodolistOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Todolist> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodolists"),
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
    public func listPage(todosetId: Int, options: ListPageTodolistOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Todolist> {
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
            retryConfig: Metadata.retryConfig(for: "ListTodolists"),
            requestOptions: requestOptions
        )
    }

    /// Reposition a to-do list within its to-do set, or move it under another parent in the same project.
    public func reposition(todolistId: Int, req: RepositionTodolistRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Todolists", operation: "RepositionTodolist", resourceType: "todolist", isMutation: true, resourceId: todolistId),
            method: "PUT",
            path: "/todosets/todolists/\(todolistId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTodolist"),
            requestOptions: requestOptions
        )
    }

    /// Replace a todolist (or todolist group) with a new complete representation.
    ///
    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `description` as `""`.
    public func replace(id: Int, req: UpdateTodolistOrGroupRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        // Explicit clears (SPEC §18): an unset `description`
        // is sent cleared, never left off the wire.
        var body = req
        if body.description == nil { body.description = "" }
        return try await request(
            OperationInfo(service: "Todolists", operation: "UpdateTodolistOrGroup", resourceType: "todolist_or_group", isMutation: true, resourceId: id),
            method: "PUT",
            path: "/todolists/\(id).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "UpdateTodolistOrGroup"),
            requestOptions: requestOptions
        )
    }

    /// `replace` sending exactly the members `req` sets: no explicit
    /// clears and no required member (SPEC §18, Explicit Clears). Basecamp keeps
    /// what the body leaves out. Internal: the service's composites send through it.
    func replacePartial(id: Int, req: PartialUpdateTodolistOrGroupRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "Todolists", operation: "UpdateTodolistOrGroup", resourceType: "todolist_or_group", isMutation: true, resourceId: id),
            method: "PUT",
            path: "/todolists/\(id).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTodolistOrGroup"),
            requestOptions: requestOptions
        )
    }
}

extension TodolistsService: TodolistsServiceProtocol {}
