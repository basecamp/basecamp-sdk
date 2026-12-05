// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListEntriesScheduleOptions: Sendable {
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

public struct ListEntriesPageScheduleOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, page: Int? = nil) {
        self.status = status
        self.page = page
    }
}


public final class SchedulesService: BaseService, @unchecked Sendable {
    public func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "CreateScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: scheduleId),
            method: "POST",
            path: "/schedules/\(scheduleId)/entries.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    public func get(scheduleId: Int, requestOptions: RequestOptions = .init()) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetSchedule", resourceType: "schedule", isMutation: false, resourceId: scheduleId),
            method: "GET",
            path: "/schedules/\(scheduleId)",
            retryConfig: Metadata.retryConfig(for: "GetSchedule"),
            requestOptions: requestOptions
        )
    }

    public func getEntry(entryId: Int, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntry", resourceType: "schedule_entry", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId)",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    public func getEntryOccurrence(entryId: Int, date: String, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntryOccurrence", resourceType: "schedule_entry_occurrence", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId)/occurrences/\(pathSegment(date))",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntryOccurrence"),
            requestOptions: requestOptions
        )
    }

    public func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ScheduleEntry> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Schedules", operation: "ListScheduleEntries", resourceType: "schedule_entry", isMutation: false, resourceId: scheduleId),
            path: "/schedules/\(scheduleId)/entries.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListScheduleEntries"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listEntries` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ScheduleEntry> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Schedules", operation: "ListScheduleEntries", resourceType: "schedule_entry", isMutation: false, resourceId: scheduleId),
            path: "/schedules/\(scheduleId)/entries.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListScheduleEntries"),
            requestOptions: requestOptions
        )
    }

    public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "ReplaceScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/schedule_entries/\(entryId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest, requestOptions: RequestOptions = .init()) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "UpdateScheduleSettings", resourceType: "schedule_setting", isMutation: true, resourceId: scheduleId),
            method: "PUT",
            path: "/schedules/\(scheduleId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateScheduleSettings"),
            requestOptions: requestOptions
        )
    }
}
