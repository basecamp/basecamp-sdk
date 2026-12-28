// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct ForProjectTimesheetOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ForProjectPageTimesheetOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ForRecordingTimesheetOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ForRecordingPageTimesheetOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ReportTimesheetOptions: Sendable {
    /// First day of the report, `YYYY-MM-DD`; requires end_date, and BC3 answers 400 without it or for a date it can't parse. Omit both for the last month.
    public var startDate: String?
    /// Last day of the report, `YYYY-MM-DD`; read only with start_date, and ignored without it.
    public var endDate: String?
    /// Only entries for these people: team members (not clients) the caller can see. Other ids are dropped, and if none remain the report is not filtered by person.
    public var peopleIds: [Int]?
    /// Only entries in these projects. Ids the caller can't see are dropped, and if none remain the report is not filtered by project.
    public var bucketIds: [Int]?

    public init(
        startDate: String? = nil,
        endDate: String? = nil,
        peopleIds: [Int]? = nil,
        bucketIds: [Int]? = nil
    ) {
        self.startDate = startDate
        self.endDate = endDate
        self.peopleIds = peopleIds
        self.bucketIds = bucketIds
    }
}


/// The `TimesheetsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TimesheetsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.timesheets` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TimesheetsServiceProtocol: Sendable {
    func create(recordingId: Int, req: CreateTimesheetEntryRequest, requestOptions: RequestOptions) async throws -> TimesheetEntry
    func destroy(entryId: Int, requestOptions: RequestOptions) async throws
    func forProject(projectId: Int, options: ForProjectTimesheetOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry>
    func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry>
    func forRecording(recordingId: Int, options: ForRecordingTimesheetOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry>
    func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry>
    func get(entryId: Int, requestOptions: RequestOptions) async throws -> TimesheetEntry
    func report(options: ReportTimesheetOptions?, requestOptions: RequestOptions) async throws -> [TimesheetEntry]
    func update(entryId: Int, req: UpdateTimesheetEntryRequest, requestOptions: RequestOptions) async throws -> TimesheetEntry
}

extension TimesheetsServiceProtocol {
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateTimesheetEntryRequest) async throws -> TimesheetEntry {
        return try await create(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func destroy(entryId: Int) async throws {
        try await destroy(entryId: entryId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProject(projectId: Int) async throws -> ListResult<TimesheetEntry> {
        return try await forProject(projectId: projectId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProject(projectId: Int, options: ForProjectTimesheetOptions?) async throws -> ListResult<TimesheetEntry> {
        return try await forProject(projectId: projectId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProject(projectId: Int, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry> {
        return try await forProject(projectId: projectId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions?) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, continuation: String?) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions?, continuation: String?) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forProjectPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forRecording(recordingId: Int) async throws -> ListResult<TimesheetEntry> {
        return try await forRecording(recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecording(recordingId: Int, options: ForRecordingTimesheetOptions?) async throws -> ListResult<TimesheetEntry> {
        return try await forRecording(recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecording(recordingId: Int, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry> {
        return try await forRecording(recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions?) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, continuation: String?) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions?, continuation: String?) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        return try await forRecordingPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func get(entryId: Int) async throws -> TimesheetEntry {
        return try await get(entryId: entryId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func report() async throws -> [TimesheetEntry] {
        return try await report(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func report(options: ReportTimesheetOptions?) async throws -> [TimesheetEntry] {
        return try await report(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func report(requestOptions: RequestOptions) async throws -> [TimesheetEntry] {
        return try await report(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(entryId: Int, req: UpdateTimesheetEntryRequest) async throws -> TimesheetEntry {
        return try await update(entryId: entryId, req: req, requestOptions: .init())
    }
}

extension TimesheetsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateTimesheetEntryRequest, requestOptions: RequestOptions) async throws -> TimesheetEntry {
        throw NotFakedError(service: "TimesheetsService", method: "create", requirement: "create(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func destroy(entryId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TimesheetsService", method: "destroy", requirement: "destroy(entryId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func forProject(projectId: Int, options: ForProjectTimesheetOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry> {
        throw NotFakedError(service: "TimesheetsService", method: "forProject", requirement: "forProject(projectId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func forProjectPage(projectId: Int, options: ForProjectPageTimesheetOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        throw NotFakedError(service: "TimesheetsService", method: "forProjectPage", requirement: "forProjectPage(projectId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func forRecording(recordingId: Int, options: ForRecordingTimesheetOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimesheetEntry> {
        throw NotFakedError(service: "TimesheetsService", method: "forRecording", requirement: "forRecording(recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func forRecordingPage(recordingId: Int, options: ForRecordingPageTimesheetOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimesheetEntry> {
        throw NotFakedError(service: "TimesheetsService", method: "forRecordingPage", requirement: "forRecordingPage(recordingId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(entryId: Int, requestOptions: RequestOptions) async throws -> TimesheetEntry {
        throw NotFakedError(service: "TimesheetsService", method: "get", requirement: "get(entryId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func report(options: ReportTimesheetOptions?, requestOptions: RequestOptions) async throws -> [TimesheetEntry] {
        throw NotFakedError(service: "TimesheetsService", method: "report", requirement: "report(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(entryId: Int, req: UpdateTimesheetEntryRequest, requestOptions: RequestOptions) async throws -> TimesheetEntry {
        throw NotFakedError(service: "TimesheetsService", method: "update", requirement: "update(entryId:req:requestOptions:)")
    }
}

public final class TimesheetsService: BaseService, @unchecked Sendable {
    /// Create a timesheet entry on a recording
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

    /// Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
    public func destroy(entryId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Timesheets", operation: "DestroyTimesheetEntry", resourceType: "timesheet_entry", isMutation: true, resourceId: entryId),
            method: "DELETE",
            path: "/timesheet_entries/\(entryId).json",
            retryConfig: Metadata.retryConfig(for: "DestroyTimesheetEntry"),
            requestOptions: requestOptions
        )
    }

    /// Get timesheet for a specific project
    public func forProject(projectId: Int, options: ForProjectTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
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

    /// Get timesheet for a specific recording
    public func forRecording(recordingId: Int, options: ForRecordingTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimesheetEntry> {
        var queryItems: [URLQueryItem] = []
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

    /// Get a single timesheet entry
    public func get(entryId: Int, requestOptions: RequestOptions = .init()) async throws -> TimesheetEntry {
        return try await request(
            OperationInfo(service: "Timesheets", operation: "GetTimesheetEntry", resourceType: "timesheet_entry", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/timesheet_entries/\(entryId).json",
            retryConfig: Metadata.retryConfig(for: "GetTimesheetEntry"),
            requestOptions: requestOptions
        )
    }

    /// Get account-wide timesheet report
    public func report(options: ReportTimesheetOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [TimesheetEntry] {
        var queryItems: [URLQueryItem] = []
        if let startDate = options?.startDate {
            queryItems.append(URLQueryItem(name: "start_date", value: startDate))
        }
        if let endDate = options?.endDate {
            queryItems.append(URLQueryItem(name: "end_date", value: endDate))
        }
        if let peopleIds = options?.peopleIds {
            for item in peopleIds {
                queryItems.append(URLQueryItem(name: "people_ids[]", value: String(item)))
            }
        }
        if let bucketIds = options?.bucketIds {
            for item in bucketIds {
                queryItems.append(URLQueryItem(name: "bucket_ids[]", value: String(item)))
            }
        }
        return try await request(
            OperationInfo(service: "Timesheets", operation: "GetTimesheetReport", resourceType: "timesheet_report", isMutation: false),
            method: "GET",
            path: "/reports/timesheet.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetTimesheetReport"),
            requestOptions: requestOptions
        )
    }

    /// Update a timesheet entry
    public func update(entryId: Int, req: UpdateTimesheetEntryRequest, requestOptions: RequestOptions = .init()) async throws -> TimesheetEntry {
        return try await request(
            OperationInfo(service: "Timesheets", operation: "UpdateTimesheetEntry", resourceType: "timesheet_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/timesheet_entries/\(entryId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTimesheetEntry"),
            requestOptions: requestOptions
        )
    }
}

extension TimesheetsService: TimesheetsServiceProtocol {}
