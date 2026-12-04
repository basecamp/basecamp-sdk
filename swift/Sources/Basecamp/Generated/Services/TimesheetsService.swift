// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ForProjectTimesheetOptions: Sendable {
    public var from: String?
    public var to: String?
    public var personId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        from: String? = nil,
        to: String? = nil,
        personId: Int? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.from = from
        self.to = to
        self.personId = personId
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ForProjectPageTimesheetOptions: Sendable {
    public var from: String?
    public var to: String?
    public var personId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        from: String? = nil,
        to: String? = nil,
        personId: Int? = nil,
        page: Int? = nil
    ) {
        self.from = from
        self.to = to
        self.personId = personId
        self.page = page
    }
}

public struct ForRecordingTimesheetOptions: Sendable {
    public var from: String?
    public var to: String?
    public var personId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        from: String? = nil,
        to: String? = nil,
        personId: Int? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.from = from
        self.to = to
        self.personId = personId
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ForRecordingPageTimesheetOptions: Sendable {
    public var from: String?
    public var to: String?
    public var personId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        from: String? = nil,
        to: String? = nil,
        personId: Int? = nil,
        page: Int? = nil
    ) {
        self.from = from
        self.to = to
        self.personId = personId
        self.page = page
    }
}

public struct ReportTimesheetOptions: Sendable {
    public var from: String?
    public var to: String?
    public var personId: Int?

    public init(from: String? = nil, to: String? = nil, personId: Int? = nil) {
        self.from = from
        self.to = to
        self.personId = personId
    }
}


public final class TimesheetsService: BaseService, @unchecked Sendable {
    public func create(recordingId: Int, req: CreateTimesheetEntryRequest, requestOptions: RequestOptions = .init()) async throws -> TimesheetEntry {
        return try await request(
            OperationInfo(service: "Timesheets", operation: "CreateTimesheetEntry", resourceType: "timesheet_entry", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/timesheet/entries.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTimesheetEntry"),
            requestOptions: requestOptions
        )
    }

    public func destroy(entryId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Timesheets", operation: "DestroyTimesheetEntry", resourceType: "timesheet_entry", isMutation: true, resourceId: entryId),
            method: "DELETE",
            path: "/timesheet_entries/\(entryId)",
            retryConfig: Metadata.retryConfig(for: "DestroyTimesheetEntry"),
            requestOptions: requestOptions
        )
    }

    public func forProject(projectId: Int, options: ForProjectTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let personId = options?.personId {
            queryItems.append(URLQueryItem(name: "person_id", value: String(personId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Timesheets", operation: "GetProjectTimesheet", resourceType: "project_timesheet", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/timesheet.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetProjectTimesheet"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `forProject` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let personId = options?.personId {
            queryItems.append(URLQueryItem(name: "person_id", value: String(personId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Timesheets", operation: "GetProjectTimesheet", resourceType: "project_timesheet", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/timesheet.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetProjectTimesheet"),
            requestOptions: requestOptions
        )
    }

    public func forRecording(recordingId: Int, options: ForRecordingTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let personId = options?.personId {
            queryItems.append(URLQueryItem(name: "person_id", value: String(personId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Timesheets", operation: "GetRecordingTimesheet", resourceType: "recording_timesheet", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/timesheet.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetRecordingTimesheet"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `forRecording` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let personId = options?.personId {
            queryItems.append(URLQueryItem(name: "person_id", value: String(personId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Timesheets", operation: "GetRecordingTimesheet", resourceType: "recording_timesheet", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/timesheet.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetRecordingTimesheet"),
            requestOptions: requestOptions
        )
    }

    public func get(entryId: Int, requestOptions: RequestOptions = .init()) async throws -> TimesheetEntry {
        return try await request(
            OperationInfo(service: "Timesheets", operation: "GetTimesheetEntry", resourceType: "timesheet_entry", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/timesheet_entries/\(entryId)",
            retryConfig: Metadata.retryConfig(for: "GetTimesheetEntry"),
            requestOptions: requestOptions
        )
    }

    public func report(options: ReportTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [TimesheetEntry] {
        var queryItems: [URLQueryItem] = []
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let personId = options?.personId {
            queryItems.append(URLQueryItem(name: "person_id", value: String(personId)))
        }
        return try await request(
            OperationInfo(service: "Timesheets", operation: "GetTimesheetReport", resourceType: "timesheet_report", isMutation: false),
            method: "GET",
            path: "/reports/timesheet.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetTimesheetReport"),
            requestOptions: requestOptions
        )
    }

    public func update(entryId: Int, req: UpdateTimesheetEntryRequest, requestOptions: RequestOptions = .init()) async throws -> TimesheetEntry {
        return try await request(
            OperationInfo(service: "Timesheets", operation: "UpdateTimesheetEntry", resourceType: "timesheet_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/timesheet_entries/\(entryId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTimesheetEntry"),
            requestOptions: requestOptions
        )
    }
}
