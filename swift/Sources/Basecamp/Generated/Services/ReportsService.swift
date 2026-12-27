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
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct AssignedReportOptions: Sendable {
    /// Group by "bucket" or "date"
    public var groupBy: String?

    public init(groupBy: String? = nil) {
        self.groupBy = groupBy
    }
}

public struct MyUpcomingScheduleReportOptions: Sendable {
    /// IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
    public var timeZone: String?

    public init(timeZone: String? = nil) {
        self.timeZone = timeZone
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
    /// The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today.
    public var date: String?
    /// The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`.
    public var since: String?
    /// The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday.
    public var until: String?
    /// Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
    public var projectIds: [Int]?
    /// Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
    public var peopleIds: [Int]?
    /// The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`.
    public var filter: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        date: String? = nil,
        since: String? = nil,
        until: String? = nil,
        projectIds: [Int]? = nil,
        peopleIds: [Int]? = nil,
        filter: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.date = date
        self.since = since
        self.until = until
        self.projectIds = projectIds
        self.peopleIds = peopleIds
        self.filter = filter
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ProgressPageReportOptions: Sendable {
    /// The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today.
    public var date: String?
    /// The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`.
    public var since: String?
    /// The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday.
    public var until: String?
    /// Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
    public var projectIds: [Int]?
    /// Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
    public var peopleIds: [Int]?
    /// The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`.
    public var filter: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        date: String? = nil,
        since: String? = nil,
        until: String? = nil,
        projectIds: [Int]? = nil,
        peopleIds: [Int]? = nil,
        filter: String? = nil,
        page: Int? = nil
    ) {
        self.date = date
        self.since = since
        self.until = until
        self.projectIds = projectIds
        self.peopleIds = peopleIds
        self.filter = filter
        self.page = page
    }
}

public struct UpcomingReportOptions: Sendable {
    /// IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
    public var timeZone: String?

    public init(timeZone: String? = nil) {
        self.timeZone = timeZone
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
    func assigned(personId: Int, options: AssignedReportOptions?, requestOptions: RequestOptions) async throws -> GetAssignedTodosResponseContent
    func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String, options: MyUpcomingScheduleReportOptions?, requestOptions: RequestOptions) async throws -> GetMyUpcomingScheduleResponseContent
    func overdue(options: OverdueReportOptions?, requestOptions: RequestOptions) async throws -> GetOverdueTodosResponseContent
    func personProgress(personId: Int, options: PersonProgressReportOptions?, requestOptions: RequestOptions) async throws -> PersonProgressResult
    func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> PersonProgressPageResult
    func progress(options: ProgressReportOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent>
    func progressPage(options: ProgressPageReportOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent>
    func upcoming(windowStartsOn: String, windowEndsOn: String, options: UpcomingReportOptions?, requestOptions: RequestOptions) async throws -> GetUpcomingScheduleResponseContent
}

extension ReportsServiceProtocol {
    @_alwaysEmitIntoClient public func assigned(personId: Int) async throws -> GetAssignedTodosResponseContent {
        return try await assigned(personId: personId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func assigned(personId: Int, options: AssignedReportOptions?) async throws -> GetAssignedTodosResponseContent {
        return try await assigned(personId: personId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func assigned(personId: Int, requestOptions: RequestOptions) async throws -> GetAssignedTodosResponseContent {
        return try await assigned(personId: personId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String) async throws -> GetMyUpcomingScheduleResponseContent {
        return try await myUpcomingSchedule(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String, options: MyUpcomingScheduleReportOptions?) async throws -> GetMyUpcomingScheduleResponseContent {
        return try await myUpcomingSchedule(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String, requestOptions: RequestOptions) async throws -> GetMyUpcomingScheduleResponseContent {
        return try await myUpcomingSchedule(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func overdue() async throws -> GetOverdueTodosResponseContent {
        return try await overdue(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func overdue(options: OverdueReportOptions?) async throws -> GetOverdueTodosResponseContent {
        return try await overdue(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func overdue(requestOptions: RequestOptions) async throws -> GetOverdueTodosResponseContent {
        return try await overdue(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func personProgress(personId: Int) async throws -> PersonProgressResult {
        return try await personProgress(personId: personId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgress(personId: Int, options: PersonProgressReportOptions?) async throws -> PersonProgressResult {
        return try await personProgress(personId: personId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgress(personId: Int, requestOptions: RequestOptions) async throws -> PersonProgressResult {
        return try await personProgress(personId: personId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, continuation: String?) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, continuation: String?) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, requestOptions: RequestOptions) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, requestOptions: RequestOptions) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> PersonProgressPageResult {
        return try await personProgressPage(personId: personId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func progress() async throws -> ListResult<TimelineEvent> {
        return try await progress(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progress(options: ProgressReportOptions?) async throws -> ListResult<TimelineEvent> {
        return try await progress(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progress(requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent> {
        return try await progress(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func progressPage() async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progressPage(options: ProgressPageReportOptions?) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progressPage(continuation: String?) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progressPage(options: ProgressPageReportOptions?, continuation: String?) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func progressPage(requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func progressPage(options: ProgressPageReportOptions?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func progressPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await progressPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func upcoming(windowStartsOn: String, windowEndsOn: String) async throws -> GetUpcomingScheduleResponseContent {
        return try await upcoming(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func upcoming(windowStartsOn: String, windowEndsOn: String, options: UpcomingReportOptions?) async throws -> GetUpcomingScheduleResponseContent {
        return try await upcoming(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func upcoming(windowStartsOn: String, windowEndsOn: String, requestOptions: RequestOptions) async throws -> GetUpcomingScheduleResponseContent {
        return try await upcoming(windowStartsOn: windowStartsOn, windowEndsOn: windowEndsOn, options: nil, requestOptions: requestOptions)
    }
}

extension ReportsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func assigned(personId: Int, options: AssignedReportOptions?, requestOptions: RequestOptions) async throws -> GetAssignedTodosResponseContent {
        throw NotFakedError(service: "ReportsService", method: "assigned", requirement: "assigned(personId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String, options: MyUpcomingScheduleReportOptions?, requestOptions: RequestOptions) async throws -> GetMyUpcomingScheduleResponseContent {
        throw NotFakedError(service: "ReportsService", method: "myUpcomingSchedule", requirement: "myUpcomingSchedule(windowStartsOn:windowEndsOn:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func overdue(options: OverdueReportOptions?, requestOptions: RequestOptions) async throws -> GetOverdueTodosResponseContent {
        throw NotFakedError(service: "ReportsService", method: "overdue", requirement: "overdue(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func personProgress(personId: Int, options: PersonProgressReportOptions?, requestOptions: RequestOptions) async throws -> PersonProgressResult {
        throw NotFakedError(service: "ReportsService", method: "personProgress", requirement: "personProgress(personId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func personProgressPage(personId: Int, options: PersonProgressPageReportOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> PersonProgressPageResult {
        throw NotFakedError(service: "ReportsService", method: "personProgressPage", requirement: "personProgressPage(personId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func progress(options: ProgressReportOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent> {
        throw NotFakedError(service: "ReportsService", method: "progress", requirement: "progress(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func progressPage(options: ProgressPageReportOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        throw NotFakedError(service: "ReportsService", method: "progressPage", requirement: "progressPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func upcoming(windowStartsOn: String, windowEndsOn: String, options: UpcomingReportOptions?, requestOptions: RequestOptions) async throws -> GetUpcomingScheduleResponseContent {
        throw NotFakedError(service: "ReportsService", method: "upcoming", requirement: "upcoming(windowStartsOn:windowEndsOn:options:requestOptions:)")
    }
}

public final class ReportsService: BaseService, @unchecked Sendable {
    /// Get todos assigned to a specific person
    public func assigned(personId: Int, options: AssignedReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetAssignedTodosResponseContent {
        var queryItems: [URLQueryItem] = []
        if let groupBy = options?.groupBy {
            queryItems.append(URLQueryItem(name: "group_by", value: groupBy))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetAssignedTodos", resourceType: "assigned_todo", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/reports/todos/assigned/\(personId).json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetAssignedTodos"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's own upcoming schedule: the same report as GetUpcomingSchedule, scoped to what is on the current person's calendar (BC3's `Recording::Scheduled.for_person`) rather than to every active project they are on.
    public func myUpcomingSchedule(windowStartsOn: String, windowEndsOn: String, options: MyUpcomingScheduleReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetMyUpcomingScheduleResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "window_starts_on", value: windowStartsOn))
        queryItems.append(URLQueryItem(name: "window_ends_on", value: windowEndsOn))
        if let timeZone = options?.timeZone {
            queryItems.append(URLQueryItem(name: "time_zone", value: timeZone))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetMyUpcomingSchedule", resourceType: "my_upcoming_schedule", isMutation: false),
            method: "GET",
            path: "/my/schedules/upcoming.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetMyUpcomingSchedule"),
            requestOptions: requestOptions
        )
    }

    /// Get one page of overdue todos grouped by lateness, latest first.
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

    /// Get a person's activity timeline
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

    /// Get account-wide activity feed (progress report)
    public func progress(options: ProgressReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let date = options?.date {
            queryItems.append(URLQueryItem(name: "date", value: date))
        }
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let until = options?.until {
            queryItems.append(URLQueryItem(name: "until", value: until))
        }
        if let projectIds = options?.projectIds {
            for item in projectIds {
                queryItems.append(URLQueryItem(name: "project_ids[]", value: String(item)))
            }
        }
        if let peopleIds = options?.peopleIds {
            for item in peopleIds {
                queryItems.append(URLQueryItem(name: "people_ids[]", value: String(item)))
            }
        }
        if let filter = options?.filter {
            queryItems.append(URLQueryItem(name: "filter", value: filter))
        }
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
        if let date = options?.date {
            queryItems.append(URLQueryItem(name: "date", value: date))
        }
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let until = options?.until {
            queryItems.append(URLQueryItem(name: "until", value: until))
        }
        if let projectIds = options?.projectIds {
            for item in projectIds {
                queryItems.append(URLQueryItem(name: "project_ids[]", value: String(item)))
            }
        }
        if let peopleIds = options?.peopleIds {
            for item in peopleIds {
                queryItems.append(URLQueryItem(name: "people_ids[]", value: String(item)))
            }
        }
        if let filter = options?.filter {
            queryItems.append(URLQueryItem(name: "filter", value: filter))
        }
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

    /// Get upcoming schedule entries and assignable items within a date window.
    public func upcoming(windowStartsOn: String, windowEndsOn: String, options: UpcomingReportOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetUpcomingScheduleResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "window_starts_on", value: windowStartsOn))
        queryItems.append(URLQueryItem(name: "window_ends_on", value: windowEndsOn))
        if let timeZone = options?.timeZone {
            queryItems.append(URLQueryItem(name: "time_zone", value: timeZone))
        }
        return try await request(
            OperationInfo(service: "Reports", operation: "GetUpcomingSchedule", resourceType: "upcoming_schedule", isMutation: false),
            method: "GET",
            path: "/reports/schedules/upcoming.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetUpcomingSchedule"),
            requestOptions: requestOptions
        )
    }
}

extension ReportsService: ReportsServiceProtocol {}
