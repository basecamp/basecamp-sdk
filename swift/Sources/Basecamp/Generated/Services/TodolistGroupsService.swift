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

public struct ListTodolistGroupOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageTodolistGroupOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct UngroupTodolistGroupTodolistGroupOptions: Sendable {
    /// Another to-do list, or a group, in the same project to move the to-dos into instead of the list that holds the group. BC3 looks it up among the project's to-do lists, groups included, and answers 404 when it isn't one.
    public var parentId: Int?

    public init(parentId: Int? = nil) {
        self.parentId = parentId
    }
}


/// The `TodolistGroupsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TodolistGroupsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.todolistGroups` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TodolistGroupsServiceProtocol: Sendable {
    func create(todolistId: Int, req: CreateTodolistGroupRequest, requestOptions: RequestOptions) async throws -> Todolist
    func list(todolistId: Int, options: ListTodolistGroupOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todolist>
    func listPage(todolistId: Int, options: ListPageTodolistGroupOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist>
    func reposition(groupId: Int, req: RepositionTodolistGroupRequest, requestOptions: RequestOptions) async throws
    func ungroupTodolistGroup(todolistId: Int, groupId: Int, options: UngroupTodolistGroupTodolistGroupOptions?, requestOptions: RequestOptions) async throws
    func update(bucketId: Int, todolistId: Int, groupId: Int, req: UpdateTodolistGroupRequest, requestOptions: RequestOptions) async throws -> Todolist
}

extension TodolistGroupsServiceProtocol {
    @_alwaysEmitIntoClient public func create(todolistId: Int, req: CreateTodolistGroupRequest) async throws -> Todolist {
        return try await create(todolistId: todolistId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int) async throws -> ListResult<Todolist> {
        return try await list(todolistId: todolistId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, options: ListTodolistGroupOptions?) async throws -> ListResult<Todolist> {
        return try await list(todolistId: todolistId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, requestOptions: RequestOptions) async throws -> ListResult<Todolist> {
        return try await list(todolistId: todolistId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodolistGroupOptions?) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, continuation: String?) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodolistGroupOptions?, continuation: String?) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodolistGroupOptions?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        return try await listPage(todolistId: todolistId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func reposition(groupId: Int, req: RepositionTodolistGroupRequest) async throws {
        try await reposition(groupId: groupId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func ungroupTodolistGroup(todolistId: Int, groupId: Int) async throws {
        try await ungroupTodolistGroup(todolistId: todolistId, groupId: groupId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func ungroupTodolistGroup(todolistId: Int, groupId: Int, options: UngroupTodolistGroupTodolistGroupOptions?) async throws {
        try await ungroupTodolistGroup(todolistId: todolistId, groupId: groupId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func ungroupTodolistGroup(todolistId: Int, groupId: Int, requestOptions: RequestOptions) async throws {
        try await ungroupTodolistGroup(todolistId: todolistId, groupId: groupId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(bucketId: Int, todolistId: Int, groupId: Int, req: UpdateTodolistGroupRequest) async throws -> Todolist {
        return try await update(bucketId: bucketId, todolistId: todolistId, groupId: groupId, req: req, requestOptions: .init())
    }
}

extension TodolistGroupsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(todolistId: Int, req: CreateTodolistGroupRequest, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TodolistGroupsService", method: "create", requirement: "create(todolistId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(todolistId: Int, options: ListTodolistGroupOptions?, requestOptions: RequestOptions) async throws -> ListResult<Todolist> {
        throw NotFakedError(service: "TodolistGroupsService", method: "list", requirement: "list(todolistId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(todolistId: Int, options: ListPageTodolistGroupOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Todolist> {
        throw NotFakedError(service: "TodolistGroupsService", method: "listPage", requirement: "listPage(todolistId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(groupId: Int, req: RepositionTodolistGroupRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodolistGroupsService", method: "reposition", requirement: "reposition(groupId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func ungroupTodolistGroup(todolistId: Int, groupId: Int, options: UngroupTodolistGroupTodolistGroupOptions?, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TodolistGroupsService", method: "ungroupTodolistGroup", requirement: "ungroupTodolistGroup(todolistId:groupId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(bucketId: Int, todolistId: Int, groupId: Int, req: UpdateTodolistGroupRequest, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TodolistGroupsService", method: "update", requirement: "update(bucketId:todolistId:groupId:req:requestOptions:)")
    }
}

public final class TodolistGroupsService: BaseService, @unchecked Sendable {
    /// Create a new group in a todolist
    public func create(todolistId: Int, req: CreateTodolistGroupRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "TodolistGroups", operation: "CreateTodolistGroup", resourceType: "todolist_group", isMutation: true, resourceId: todolistId),
            method: "POST",
            path: "/todolists/\(todolistId)/groups.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTodolistGroup"),
            requestOptions: requestOptions
        )
    }

    /// List groups in a todolist
    public func list(todolistId: Int, options: ListTodolistGroupOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Todolist> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "TodolistGroups", operation: "ListTodolistGroups", resourceType: "todolist_group", isMutation: false, resourceId: todolistId),
            path: "/todolists/\(todolistId)/groups.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListTodolistGroups"),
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
    public func listPage(todolistId: Int, options: ListPageTodolistGroupOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Todolist> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "TodolistGroups", operation: "ListTodolistGroups", resourceType: "todolist_group", isMutation: false, resourceId: todolistId),
            path: "/todolists/\(todolistId)/groups.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListTodolistGroups"),
            requestOptions: requestOptions
        )
    }

    /// Reposition a to-do list group within its list, or move it to another list in the same project with `parent_id`
    public func reposition(groupId: Int, req: RepositionTodolistGroupRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "TodolistGroups", operation: "RepositionTodolistGroup", resourceType: "todolist_group", isMutation: true, resourceId: groupId),
            method: "PUT",
            path: "/todolists/groups/\(groupId)/position.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionTodolistGroup"),
            requestOptions: requestOptions
        )
    }

    /// Ungroup a to-do list group: move its to-dos into the list that holds it and trash the now-empty group (returns 204 No Content).
    public func ungroupTodolistGroup(todolistId: Int, groupId: Int, options: UngroupTodolistGroupTodolistGroupOptions? = nil, requestOptions: RequestOptions = .init()) async throws {
        var queryItems: [URLQueryItem] = []
        if let parentId = options?.parentId {
            queryItems.append(URLQueryItem(name: "parent_id", value: String(parentId)))
        }
        try await requestVoid(
            OperationInfo(service: "TodolistGroups", operation: "UngroupTodolistGroup", resourceType: "resource", isMutation: true, resourceId: groupId),
            method: "DELETE",
            path: "/todolists/\(todolistId)/groups/\(groupId).json?ungroup=true" + queryString(queryItems, separator: "&"),
            retryConfig: Metadata.retryConfig(for: "UngroupTodolistGroup"),
            requestOptions: requestOptions
        )
    }

    /// Set a to-do list group's color, and optionally its name, on the group's own route.
    public func update(bucketId: Int, todolistId: Int, groupId: Int, req: UpdateTodolistGroupRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "TodolistGroups", operation: "UpdateTodolistGroup", resourceType: "todolist_group", isMutation: true, projectId: bucketId, resourceId: groupId),
            method: "PUT",
            path: "/buckets/\(bucketId)/todolists/\(todolistId)/groups/\(groupId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTodolistGroup"),
            requestOptions: requestOptions
        )
    }
}

extension TodolistGroupsService: TodolistGroupsServiceProtocol {}
