// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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
}

/// One page of `PersonProgressResult`'s paginated member, with the wrapper
/// fields from the same response (SPEC section 8, Single-Page Reads).
public struct PersonProgressPageResult: Sendable {
    public let events: Page<TimelineEvent>
    public let person: Person
}


public final class ReportsService: BaseService, @unchecked Sendable {
    public func assigned(personId: Int, options: AssignedReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetAssignedTodosResponseContent {
        var queryItems: [URLQueryItem] = []
        if let groupBy = options?.groupBy {
            queryItems.append(URLQueryItem(name: "group_by", value: groupBy))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetAssignedTodos", resourceType: "assigned_todo", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/reports/todos/assigned/\(personId)" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetAssignedTodos"),
            requestOptions: requestOptions
        )
    }

    public func overdue(options: OverdueReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetOverdueTodosResponseContent {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetOverdueTodos", resourceType: "overdue_todo", isMutation: false),
            method: "GET",
            path: "/reports/todos/overdue.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetOverdueTodos"),
            requestOptions: requestOptions
        )
    }

    public func personProgress(personId: Int, options: PersonProgressReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> PersonProgressResult {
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
            retryConfig: Metadata.retryConfig(for: "GetPersonProgress"),
            requestOptions: requestOptions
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
    public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> PersonProgressPageResult {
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
            retryConfig: Metadata.retryConfig(for: "GetPersonProgress"),
            requestOptions: requestOptions
        ) { (wrapperData: Data, items: Page<TimelineEvent>) -> PersonProgressPageResult in
            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)
            return PersonProgressPageResult(events: items, person: wrapper.person)
        }
    }

    public func progress(options: ProgressReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Reports", operation: "GetProgressReport", resourceType: "progress_report", isMutation: false),
            path: "/reports/progress.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetProgressReport"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `progress` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func progressPage(options: ProgressPageReportOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Reports", operation: "GetProgressReport", resourceType: "progress_report", isMutation: false),
            path: "/reports/progress.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetProgressReport"),
            requestOptions: requestOptions
        )
    }

    public func upcoming(windowStartsOn: String, windowEndsOn: String, requestOptions: RequestOptions = .init()) async throws -> GetUpcomingScheduleResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "window_starts_on", value: windowStartsOn))
        queryItems.append(URLQueryItem(name: "window_ends_on", value: windowEndsOn))
        return try await request(
            OperationInfo(service: "Reports", operation: "GetUpcomingSchedule", resourceType: "upcoming_schedule", isMutation: false),
            method: "GET",
            path: "/reports/schedules/upcoming.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetUpcomingSchedule"),
            requestOptions: requestOptions
        )
    }
}
