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
import BasecampSharedTodoBucket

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


/// The body `replaceEntryPartial` sends: every member of `ReplaceScheduleEntryRequest`,
/// each optional, so the call sends exactly the members set. Internal: only
/// the service's own composites build one.
struct PartialReplaceScheduleEntryRequest: Encodable, Sendable {
    var allDay: Bool? = nil
    var description: String? = nil
    var endsAt: String? = nil
    var highlighted: Bool? = nil
    var notify: Bool? = nil
    var participantIds: [Int]? = nil
    var startsAt: String? = nil
    var summary: String? = nil
    var url: String? = nil
}

/// The `SchedulesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SchedulesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.schedules` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SchedulesServiceProtocol: Sendable {
    func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry
    func get(scheduleId: Int, requestOptions: RequestOptions) async throws -> Schedule
    func getEntry(entryId: Int, requestOptions: RequestOptions) async throws -> ScheduleEntry
    func getEntryOccurrence(entryId: Int, date: String, requestOptions: RequestOptions) async throws -> ScheduleEntry
    func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions?, requestOptions: RequestOptions) async throws -> ListResult<ScheduleEntry>
    func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ScheduleEntry>
    func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry
    func replaceEntryOccurrence(entryId: Int, date: String, req: ReplaceScheduleEntryOccurrenceRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry
    func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest, requestOptions: RequestOptions) async throws -> Schedule
}

extension SchedulesServiceProtocol {
    @_alwaysEmitIntoClient public func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest) async throws -> ScheduleEntry {
        return try await createEntry(scheduleId: scheduleId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(scheduleId: Int) async throws -> Schedule {
        return try await get(scheduleId: scheduleId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getEntry(entryId: Int) async throws -> ScheduleEntry {
        return try await getEntry(entryId: entryId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getEntryOccurrence(entryId: Int, date: String) async throws -> ScheduleEntry {
        return try await getEntryOccurrence(entryId: entryId, date: date, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntries(scheduleId: Int) async throws -> ListResult<ScheduleEntry> {
        return try await listEntries(scheduleId: scheduleId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions?) async throws -> ListResult<ScheduleEntry> {
        return try await listEntries(scheduleId: scheduleId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntries(scheduleId: Int, requestOptions: RequestOptions) async throws -> ListResult<ScheduleEntry> {
        return try await listEntries(scheduleId: scheduleId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions?) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, continuation: String?) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions?, continuation: String?) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, requestOptions: RequestOptions) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions?, requestOptions: RequestOptions) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ScheduleEntry> {
        return try await listEntriesPage(scheduleId: scheduleId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest) async throws -> ScheduleEntry {
        return try await replaceEntry(entryId: entryId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func replaceEntryOccurrence(entryId: Int, date: String, req: ReplaceScheduleEntryOccurrenceRequest) async throws -> ScheduleEntry {
        return try await replaceEntryOccurrence(entryId: entryId, date: date, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest) async throws -> Schedule {
        return try await updateSettings(scheduleId: scheduleId, req: req, requestOptions: .init())
    }
}

extension SchedulesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "createEntry", requirement: "createEntry(scheduleId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(scheduleId: Int, requestOptions: RequestOptions) async throws -> Schedule {
        throw NotFakedError(service: "SchedulesService", method: "get", requirement: "get(scheduleId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getEntry(entryId: Int, requestOptions: RequestOptions) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "getEntry", requirement: "getEntry(entryId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getEntryOccurrence(entryId: Int, date: String, requestOptions: RequestOptions) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "getEntryOccurrence", requirement: "getEntryOccurrence(entryId:date:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions?, requestOptions: RequestOptions) async throws -> ListResult<ScheduleEntry> {
        throw NotFakedError(service: "SchedulesService", method: "listEntries", requirement: "listEntries(scheduleId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listEntriesPage(scheduleId: Int, options: ListEntriesPageScheduleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ScheduleEntry> {
        throw NotFakedError(service: "SchedulesService", method: "listEntriesPage", requirement: "listEntriesPage(scheduleId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "replaceEntry", requirement: "replaceEntry(entryId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func replaceEntryOccurrence(entryId: Int, date: String, req: ReplaceScheduleEntryOccurrenceRequest, requestOptions: RequestOptions) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "replaceEntryOccurrence", requirement: "replaceEntryOccurrence(entryId:date:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest, requestOptions: RequestOptions) async throws -> Schedule {
        throw NotFakedError(service: "SchedulesService", method: "updateSettings", requirement: "updateSettings(scheduleId:req:requestOptions:)")
    }
}

public final class SchedulesService: BaseService, @unchecked Sendable {
    /// Create a new schedule entry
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

    /// Get a schedule
    public func get(scheduleId: Int, requestOptions: RequestOptions = .init()) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetSchedule", resourceType: "schedule", isMutation: false, resourceId: scheduleId),
            method: "GET",
            path: "/schedules/\(scheduleId).json",
            retryConfig: Metadata.retryConfig(for: "GetSchedule"),
            requestOptions: requestOptions
        )
    }

    /// Get a single schedule entry by id.
    public func getEntry(entryId: Int, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntry", resourceType: "schedule_entry", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId).json",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    /// Get a specific occurrence of a recurring schedule entry
    public func getEntryOccurrence(entryId: Int, date: String, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntryOccurrence", resourceType: "schedule_entry_occurrence", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId)/occurrences/\(pathSegment(date)).json",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntryOccurrence"),
            requestOptions: requestOptions
        )
    }

    /// List entries on a schedule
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

    /// Replace a schedule entry with a new complete representation.
    ///
    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `summary` as `""`, `description` as `""`, `allDay` as `false`.
    public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        // Explicit clears (SPEC §18): an unset `summary`, `description`, `all_day`
        // is sent cleared, never left off the wire.
        var body = req
        if body.summary == nil { body.summary = "" }
        if body.description == nil { body.description = "" }
        if body.allDay == nil { body.allDay = false }
        return try await request(
            OperationInfo(service: "Schedules", operation: "ReplaceScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/schedule_entries/\(entryId).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "ReplaceScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    /// `replaceEntry` sending exactly the members `req` sets: no explicit
    /// clears and no required member (SPEC §18, Explicit Clears). Basecamp keeps
    /// what the body leaves out. Internal: the service's composites send through it.
    func replaceEntryPartial(entryId: Int, req: PartialReplaceScheduleEntryRequest, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "ReplaceScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/schedule_entries/\(entryId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceScheduleEntry"),
            requestOptions: requestOptions
        )
    }

    /// Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
    public func replaceEntryOccurrence(entryId: Int, date: String, req: ReplaceScheduleEntryOccurrenceRequest, requestOptions: RequestOptions = .init()) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "ReplaceScheduleEntryOccurrence", resourceType: "schedule_entry_occurrence", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/schedule_entries/\(entryId)/occurrences/\(pathSegment(date)).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceScheduleEntryOccurrence"),
            requestOptions: requestOptions
        )
    }

    /// Update schedule settings
    public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest, requestOptions: RequestOptions = .init()) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "UpdateScheduleSettings", resourceType: "schedule_setting", isMutation: true, resourceId: scheduleId),
            method: "PUT",
            path: "/schedules/\(scheduleId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateScheduleSettings"),
            requestOptions: requestOptions
        )
    }
}

extension SchedulesService: SchedulesServiceProtocol {}
