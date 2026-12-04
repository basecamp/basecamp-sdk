// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct AssignedReportOptions: Sendable {
    /// Group by "bucket" or "date"
    public var groupBy: String?

    public init(groupBy: String? = nil) {
        self.groupBy = groupBy
    }
}

public struct OverdueReportOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. This operation is not auto-paginated in any SDK, so a page is returned as asked for and later pages are not followed.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct PersonProgressReportOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct PersonProgressPageReportOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ProgressReportOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ProgressPageReportOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


public struct PersonProgressResult: Sendable {
    public let events: ListResult<TimelineEvent>
    public let person: Person

    public init(events: ListResult<TimelineEvent>, person: Person) {
        self.events = events
        self.person = person
    }
}

/// One page of `PersonProgressResult`'s paginated member, with the wrapper
/// fields from the same response (SPEC section 8, Single-Page Reads).
public struct PersonProgressPageResult: Sendable {
    public let events: Page<TimelineEvent>
    public let person: Person

    public init(events: Page<TimelineEvent>, person: Person) {
        self.events = events
        self.person = person
    }
}


/// The `ReportsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ReportsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.reports` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ReportsServiceProtocol: Sendable {
    func assigned(personId: Int, options: AssignedReportOptions?) async throws -> GetAssignedTodosResponseContent
    func overdue(options: OverdueReportOptions?) async throws -> GetOverdueTodosResponseContent
    func personProgress(personId: Int, options: PersonProgressReportOptions?) async throws -> PersonProgressResult
    func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, continuation: String?) async throws -> PersonProgressPageResult
    func progress(options: ProgressReportOptions?) async throws -> ListResult<TimelineEvent>
    func progressPage(options: ProgressPageReportOptions?, continuation: String?) async throws -> Page<TimelineEvent>
    func upcoming(windowStartsOn: String, windowEndsOn: String) async throws -> GetUpcomingScheduleResponseContent
}

extension ReportsServiceProtocol {
    public func assigned(personId: Int) async throws -> GetAssignedTodosResponseContent {
        return try await assigned(personId: personId, options: nil)
    }
    public func overdue() async throws -> GetOverdueTodosResponseContent {
        return try await overdue(options: nil)
    }
    public func personProgress(personId: Int) async throws -> PersonProgressResult {
        return try await personProgress(personId: personId, options: nil)
    }
    public func personProgressPage(personId: Int) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: nil)
    }
    public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: options, continuation: nil)
    }
    public func personProgressPage(personId: Int, continuation: String?) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: continuation)
    }
    public func progress() async throws -> ListResult<TimelineEvent> {
        return try await progress(options: nil)
    }
    public func progressPage() async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: nil)
    }
    public func progressPage(options: ProgressPageReportOptions?) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: options, continuation: nil)
    }
    public func progressPage(continuation: String?) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: continuation)
    }
}

extension ReportsServiceProtocol where Self: BasecampFake {
    public func assigned(personId: Int, options: AssignedReportOptions?) async throws -> GetAssignedTodosResponseContent {
        throw NotFakedError(service: "ReportsService", method: "assigned")
    }
    public func overdue(options: OverdueReportOptions?) async throws -> GetOverdueTodosResponseContent {
        throw NotFakedError(service: "ReportsService", method: "overdue")
    }
    public func personProgress(personId: Int, options: PersonProgressReportOptions?) async throws -> PersonProgressResult {
        throw NotFakedError(service: "ReportsService", method: "personProgress")
    }
    public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, continuation: String?) async throws -> PersonProgressPageResult {
        throw NotFakedError(service: "ReportsService", method: "personProgressPage")
    }
    public func progress(options: ProgressReportOptions?) async throws -> ListResult<TimelineEvent> {
        throw NotFakedError(service: "ReportsService", method: "progress")
    }
    public func progressPage(options: ProgressPageReportOptions?, continuation: String?) async throws -> Page<TimelineEvent> {
        throw NotFakedError(service: "ReportsService", method: "progressPage")
    }
    public func upcoming(windowStartsOn: String, windowEndsOn: String) async throws -> GetUpcomingScheduleResponseContent {
        throw NotFakedError(service: "ReportsService", method: "upcoming")
    }
}

public final class ReportsService: BaseService, @unchecked Sendable {
    public func assigned(personId: Int, options: AssignedReportOptions? = nil) async throws -> GetAssignedTodosResponseContent {
        var queryItems: [URLQueryItem] = []
        if let groupBy = options?.groupBy {
            queryItems.append(URLQueryItem(name: "group_by", value: groupBy))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetAssignedTodos", resourceType: "assigned_todo", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/reports/todos/assigned/\(personId)" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetAssignedTodos")
        )
    }

    public func overdue(options: OverdueReportOptions? = nil) async throws -> GetOverdueTodosResponseContent {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetOverdueTodos", resourceType: "overdue_todo", isMutation: false),
            method: "GET",
            path: "/reports/todos/overdue.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetOverdueTodos")
        )
    }

    public func personProgress(personId: Int, options: PersonProgressReportOptions? = nil) async throws -> PersonProgressResult {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        struct Wrapper: Decodable {
            let person: Person
        }
        return try await requestPaginatedWrapped(
            OperationInfo(service: "Reports", operation: "GetPersonProgress", resourceType: "person_progress", isMutation: false, resourceId: personId),
            path: "/reports/users/progress/\(personId).json",
            itemsKey: "events",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetPersonProgress")
        ) { (wrapperData: Data, items: ListResult<TimelineEvent>) -> PersonProgressResult in
            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)
            return PersonProgressResult(events: items, person: wrapper.person)
        }
    }

    /// Reads one page of `personProgress` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions? = nil, continuation: String? = nil) async throws -> PersonProgressPageResult {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        struct Wrapper: Decodable {
            let person: Person
        }
        return try await requestPageWrapped(
            OperationInfo(service: "Reports", operation: "GetPersonProgress", resourceType: "person_progress", isMutation: false, resourceId: personId),
            path: "/reports/users/progress/\(personId).json",
            itemsKey: "events",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetPersonProgress")
        ) { (wrapperData: Data, items: Page<TimelineEvent>) -> PersonProgressPageResult in
            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)
            return PersonProgressPageResult(events: items, person: wrapper.person)
        }
    }

    public func progress(options: ProgressReportOptions? = nil) async throws -> ListResult<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Reports", operation: "GetProgressReport", resourceType: "progress_report", isMutation: false),
            path: "/reports/progress.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetProgressReport")
        )
    }

    /// Reads one page of `progress` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func progressPage(options: ProgressPageReportOptions? = nil, continuation: String? = nil) async throws -> Page<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Reports", operation: "GetProgressReport", resourceType: "progress_report", isMutation: false),
            path: "/reports/progress.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetProgressReport")
        )
    }

    public func upcoming(windowStartsOn: String, windowEndsOn: String) async throws -> GetUpcomingScheduleResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "window_starts_on", value: windowStartsOn))
        queryItems.append(URLQueryItem(name: "window_ends_on", value: windowEndsOn))
        return try await request(
            OperationInfo(service: "Reports", operation: "GetUpcomingSchedule", resourceType: "upcoming_schedule", isMutation: false),
            method: "GET",
            path: "/reports/schedules/upcoming.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetUpcomingSchedule")
        )
    }
}

extension ReportsService: ReportsServiceProtocol {}
