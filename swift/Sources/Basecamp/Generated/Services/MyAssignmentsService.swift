// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyDueAssignmentsMyAssignmentOptions: Sendable {
    /// Filter by due date range: overdue, due_today, due_tomorrow, due_later_this_week, due_next_week, due_later
    public var scope: String?

    public init(scope: String? = nil) {
        self.scope = scope
    }
}

public struct ListMyAssigningsByProjectMyAssignmentOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListMyAssignmentsByProjectMyAssignmentOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListMyCompletedAssigningsMyAssignmentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListMyCompletedAssigningsPageMyAssignmentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListMyCompletedAssignmentsMyAssignmentOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListMyOverdueAssigningsMyAssignmentOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


/// The `MyAssignmentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MyAssignmentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.myAssignments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MyAssignmentsServiceProtocol: Sendable {
    func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions) async throws
    func myAssignments(requestOptions: RequestOptions) async throws -> GetMyAssignmentsResponseContent
    func myCompletedAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment]
    func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> [MyAssignment]
    func listMyAssigningsByProject(options: ListMyAssigningsByProjectMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject>
    func listMyAssigningsByProjectPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject>
    func listMyAssignmentsByProject(options: ListMyAssignmentsByProjectMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject>
    func listMyAssignmentsByProjectPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject>
    func listMyCompletedAssignings(options: ListMyCompletedAssigningsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment>
    func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment>
    func listMyCompletedAssignments(options: ListMyCompletedAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment>
    func listMyCompletedAssignmentsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment>
    func listMyOverdueAssignings(options: ListMyOverdueAssigningsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment>
    func listMyOverdueAssigningsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment>
    func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions) async throws
    func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions) async throws
}

extension MyAssignmentsServiceProtocol {
    @_alwaysEmitIntoClient public func deprioritizeAssignment(recordingId: Int) async throws {
        try await deprioritizeAssignment(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myAssignments() async throws -> GetMyAssignmentsResponseContent {
        return try await myAssignments(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myCompletedAssignments() async throws -> [MyAssignment] {
        return try await myCompletedAssignments(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myDueAssignments() async throws -> [MyAssignment] {
        return try await myDueAssignments(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?) async throws -> [MyAssignment] {
        return try await myDueAssignments(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myDueAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment] {
        return try await myDueAssignments(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProject() async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssigningsByProject(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProject(options: ListMyAssigningsByProjectMyAssignmentOptions?) async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssigningsByProject(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProject(requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssigningsByProject(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProjectPage() async throws -> Page<MyAssignmentProject> {
        return try await listMyAssigningsByProjectPage(continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProjectPage(continuation: String?) async throws -> Page<MyAssignmentProject> {
        return try await listMyAssigningsByProjectPage(continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProjectPage(requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject> {
        return try await listMyAssigningsByProjectPage(continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProject() async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssignmentsByProject(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProject(options: ListMyAssignmentsByProjectMyAssignmentOptions?) async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssignmentsByProject(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProject(requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject> {
        return try await listMyAssignmentsByProject(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProjectPage() async throws -> Page<MyAssignmentProject> {
        return try await listMyAssignmentsByProjectPage(continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProjectPage(continuation: String?) async throws -> Page<MyAssignmentProject> {
        return try await listMyAssignmentsByProjectPage(continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProjectPage(requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject> {
        return try await listMyAssignmentsByProjectPage(continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignings() async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignings(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignings(options: ListMyCompletedAssigningsMyAssignmentOptions?) async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignings(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignings(requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignings(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage() async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions?) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(continuation: String?) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions?, continuation: String?) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssigningsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignments() async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignments(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignments(options: ListMyCompletedAssignmentsMyAssignmentOptions?) async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignments(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignments(requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        return try await listMyCompletedAssignments(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignmentsPage() async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssignmentsPage(continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignmentsPage(continuation: String?) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssignmentsPage(continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignmentsPage(requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        return try await listMyCompletedAssignmentsPage(continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssignings() async throws -> ListResult<MyAssignment> {
        return try await listMyOverdueAssignings(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssignings(options: ListMyOverdueAssigningsMyAssignmentOptions?) async throws -> ListResult<MyAssignment> {
        return try await listMyOverdueAssignings(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssignings(requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        return try await listMyOverdueAssignings(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssigningsPage() async throws -> Page<MyAssignment> {
        return try await listMyOverdueAssigningsPage(continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssigningsPage(continuation: String?) async throws -> Page<MyAssignment> {
        return try await listMyOverdueAssigningsPage(continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssigningsPage(requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        return try await listMyOverdueAssigningsPage(continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func prioritizeAssignment(req: PrioritizeAssignmentRequest) async throws {
        try await prioritizeAssignment(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reorderUpNext(req: ReorderUpNextRequest) async throws {
        try await reorderUpNext(req: req, requestOptions: .init())
    }
}

extension MyAssignmentsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "deprioritizeAssignment", requirement: "deprioritizeAssignment(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myAssignments(requestOptions: RequestOptions) async throws -> GetMyAssignmentsResponseContent {
        throw NotFakedError(service: "MyAssignmentsService", method: "myAssignments", requirement: "myAssignments(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myCompletedAssignments(requestOptions: RequestOptions) async throws -> [MyAssignment] {
        throw NotFakedError(service: "MyAssignmentsService", method: "myCompletedAssignments", requirement: "myCompletedAssignments(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> [MyAssignment] {
        throw NotFakedError(service: "MyAssignmentsService", method: "myDueAssignments", requirement: "myDueAssignments(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProject(options: ListMyAssigningsByProjectMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyAssigningsByProject", requirement: "listMyAssigningsByProject(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyAssigningsByProjectPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyAssigningsByProjectPage", requirement: "listMyAssigningsByProjectPage(continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProject(options: ListMyAssignmentsByProjectMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignmentProject> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyAssignmentsByProject", requirement: "listMyAssignmentsByProject(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyAssignmentsByProjectPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignmentProject> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyAssignmentsByProjectPage", requirement: "listMyAssignmentsByProjectPage(continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignings(options: ListMyCompletedAssigningsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyCompletedAssignings", requirement: "listMyCompletedAssignings(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyCompletedAssigningsPage", requirement: "listMyCompletedAssigningsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignments(options: ListMyCompletedAssignmentsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyCompletedAssignments", requirement: "listMyCompletedAssignments(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyCompletedAssignmentsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyCompletedAssignmentsPage", requirement: "listMyCompletedAssignmentsPage(continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssignings(options: ListMyOverdueAssigningsMyAssignmentOptions?, requestOptions: RequestOptions) async throws -> ListResult<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyOverdueAssignings", requirement: "listMyOverdueAssignings(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyOverdueAssigningsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<MyAssignment> {
        throw NotFakedError(service: "MyAssignmentsService", method: "listMyOverdueAssigningsPage", requirement: "listMyOverdueAssigningsPage(continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "prioritizeAssignment", requirement: "prioritizeAssignment(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyAssignmentsService", method: "reorderUpNext", requirement: "reorderUpNext(req:requestOptions:)")
    }
}

public final class MyAssignmentsService: BaseService, @unchecked Sendable {
    /// Remove a recording from Up Next (returns 204 No Content).
    public func deprioritizeAssignment(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "DeprioritizeAssignment", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/my/priorities/\(recordingId).json",
            retryConfig: Metadata.retryConfig(for: "DeprioritizeAssignment"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's active assignments grouped into priorities and non_priorities.
    public func myAssignments(requestOptions: RequestOptions = .init()) async throws -> GetMyAssignmentsResponseContent {
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyAssignments", resourceType: "my_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments.json",
            retryConfig: Metadata.retryConfig(for: "GetMyAssignments"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's completed assignments.
    public func myCompletedAssignments(requestOptions: RequestOptions = .init()) async throws -> [MyAssignment] {
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyCompletedAssignments", resourceType: "my_completed_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments/completed.json",
            retryConfig: Metadata.retryConfig(for: "GetMyCompletedAssignments"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's assignments filtered by due date scope.
    public func myDueAssignments(options: MyDueAssignmentsMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [MyAssignment] {
        var queryItems: [URLQueryItem] = []
        if let scope = options?.scope {
            queryItems.append(URLQueryItem(name: "scope", value: scope))
        }
        return try await request(
            OperationInfo(service: "MyAssignments", operation: "GetMyDueAssignments", resourceType: "my_due_assignment", isMutation: false),
            method: "GET",
            path: "/my/assignments/due.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetMyDueAssignments"),
            requestOptions: requestOptions
        )
    }

    /// List the to-dos and cards the current user assigned to other people that aren't completed or overdue, grouped by project and list in the same shape and order as ListMyAssignmentsByProject.
    public func listMyAssigningsByProject(options: ListMyAssigningsByProjectMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MyAssignmentProject> {
        return try await requestPaginated(
            OperationInfo(service: "MyAssignments", operation: "ListMyAssigningsByProject", resourceType: "my_assignings_by_project", isMutation: false),
            path: "/my/assignings/buckets.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMyAssigningsByProject"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyAssigningsByProject` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyAssigningsByProjectPage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MyAssignmentProject> {
        return try await requestPage(
            OperationInfo(service: "MyAssignments", operation: "ListMyAssigningsByProject", resourceType: "my_assignings_by_project", isMutation: false),
            path: "/my/assignings/buckets.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyAssigningsByProject"),
            requestOptions: requestOptions
        )
    }

    /// List the current user's active assignments that aren't in Up Next, grouped as the My Tasks page groups them: by project, then by list.
    public func listMyAssignmentsByProject(options: ListMyAssignmentsByProjectMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MyAssignmentProject> {
        return try await requestPaginated(
            OperationInfo(service: "MyAssignments", operation: "ListMyAssignmentsByProject", resourceType: "my_assignments_by_project", isMutation: false),
            path: "/my/assignments/buckets.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMyAssignmentsByProject"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyAssignmentsByProject` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyAssignmentsByProjectPage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MyAssignmentProject> {
        return try await requestPage(
            OperationInfo(service: "MyAssignments", operation: "ListMyAssignmentsByProject", resourceType: "my_assignments_by_project", isMutation: false),
            path: "/my/assignments/buckets.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyAssignmentsByProject"),
            requestOptions: requestOptions
        )
    }

    /// List the completed to-dos, cards and steps the current user assigned to other people, most recently completed first (paginated).
    public func listMyCompletedAssignings(options: ListMyCompletedAssigningsMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MyAssignment> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "MyAssignments", operation: "ListMyCompletedAssignings", resourceType: "my_completed_assigning", isMutation: false),
            path: "/my/assignings/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMyCompletedAssignings"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyCompletedAssignings` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageMyAssignmentOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MyAssignment> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "MyAssignments", operation: "ListMyCompletedAssignings", resourceType: "my_completed_assigning", isMutation: false),
            path: "/my/assignings/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyCompletedAssignings"),
            requestOptions: requestOptions
        )
    }

    /// List the current user's completed assignments, most recently completed first, a page at a time (paginated).
    public func listMyCompletedAssignments(options: ListMyCompletedAssignmentsMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MyAssignment> {
        return try await requestPaginated(
            OperationInfo(service: "MyAssignments", operation: "ListMyCompletedAssignments", resourceType: "my_completed_assignment", isMutation: false),
            path: "/my/assignments/completed.json?page=1",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMyCompletedAssignments"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyCompletedAssignments` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyCompletedAssignmentsPage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MyAssignment> {
        return try await requestPage(
            OperationInfo(service: "MyAssignments", operation: "ListMyCompletedAssignments", resourceType: "my_completed_assignment", isMutation: false),
            path: "/my/assignments/completed.json?page=1",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyCompletedAssignments"),
            requestOptions: requestOptions
        )
    }

    /// List the overdue to-dos, cards and steps the current user assigned to other people that aren't completed: oldest due date first, then by project name, with the assignments of one list together.
    public func listMyOverdueAssignings(options: ListMyOverdueAssigningsMyAssignmentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MyAssignment> {
        return try await requestPaginated(
            OperationInfo(service: "MyAssignments", operation: "ListMyOverdueAssignings", resourceType: "my_overdue_assigning", isMutation: false),
            path: "/my/assignings/overdue.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMyOverdueAssignings"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyOverdueAssignings` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyOverdueAssigningsPage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MyAssignment> {
        return try await requestPage(
            OperationInfo(service: "MyAssignments", operation: "ListMyOverdueAssignings", resourceType: "my_overdue_assigning", isMutation: false),
            path: "/my/assignings/overdue.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyOverdueAssignings"),
            requestOptions: requestOptions
        )
    }

    /// Add a recording to Up Next — the current user's ordered list of prioritized assignments (the priorities returned by GetMyAssignments).
    public func prioritizeAssignment(req: PrioritizeAssignmentRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "PrioritizeAssignment", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/priorities.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "PrioritizeAssignment"),
            requestOptions: requestOptions
        )
    }

    /// Move an already-prioritized recording to a new 1-based position in Up Next (returns 204 No Content).
    public func reorderUpNext(req: ReorderUpNextRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyAssignments", operation: "ReorderUpNext", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/priority_moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReorderUpNext"),
            requestOptions: requestOptions
        )
    }
}

extension MyAssignmentsService: MyAssignmentsServiceProtocol {}
