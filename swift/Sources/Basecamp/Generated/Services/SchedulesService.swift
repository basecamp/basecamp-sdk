// @generated from OpenAPI spec — do not edit directly
import Foundation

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


/// The `SchedulesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SchedulesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.schedules` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SchedulesServiceProtocol: Sendable {
    func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest) async throws -> ScheduleEntry
    func get(scheduleId: Int) async throws -> Schedule
    func getEntry(entryId: Int) async throws -> ScheduleEntry
    func getEntryOccurrence(entryId: Int, date: String) async throws -> ScheduleEntry
    func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions?) async throws -> ListResult<ScheduleEntry>
    func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest) async throws -> ScheduleEntry
    func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest) async throws -> Schedule
}

extension SchedulesServiceProtocol {
    public func listEntries(scheduleId: Int) async throws -> ListResult<ScheduleEntry> {
        return try await listEntries(scheduleId: scheduleId, options: nil)
    }
}

extension SchedulesServiceProtocol where Self: BasecampFake {
    public func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "createEntry")
    }
    public func get(scheduleId: Int) async throws -> Schedule {
        throw NotFakedError(service: "SchedulesService", method: "get")
    }
    public func getEntry(entryId: Int) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "getEntry")
    }
    public func getEntryOccurrence(entryId: Int, date: String) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "getEntryOccurrence")
    }
    public func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions?) async throws -> ListResult<ScheduleEntry> {
        throw NotFakedError(service: "SchedulesService", method: "listEntries")
    }
    public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest) async throws -> ScheduleEntry {
        throw NotFakedError(service: "SchedulesService", method: "replaceEntry")
    }
    public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest) async throws -> Schedule {
        throw NotFakedError(service: "SchedulesService", method: "updateSettings")
    }
}

public final class SchedulesService: BaseService, @unchecked Sendable {
    public func createEntry(scheduleId: Int, req: CreateScheduleEntryRequest) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "CreateScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: scheduleId),
            method: "POST",
            path: "/schedules/\(scheduleId)/entries.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateScheduleEntry")
        )
    }

    public func get(scheduleId: Int) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetSchedule", resourceType: "schedule", isMutation: false, resourceId: scheduleId),
            method: "GET",
            path: "/schedules/\(scheduleId)",
            retryConfig: Metadata.retryConfig(for: "GetSchedule")
        )
    }

    public func getEntry(entryId: Int) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntry", resourceType: "schedule_entry", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId)",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntry")
        )
    }

    public func getEntryOccurrence(entryId: Int, date: String) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "GetScheduleEntryOccurrence", resourceType: "schedule_entry_occurrence", isMutation: false, resourceId: entryId),
            method: "GET",
            path: "/schedule_entries/\(entryId)/occurrences/\(pathSegment(date))",
            retryConfig: Metadata.retryConfig(for: "GetScheduleEntryOccurrence")
        )
    }

    public func listEntries(scheduleId: Int, options: ListEntriesScheduleOptions? = nil) async throws -> ListResult<ScheduleEntry> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Schedules", operation: "ListScheduleEntries", resourceType: "schedule_entry", isMutation: false, resourceId: scheduleId),
            path: "/schedules/\(scheduleId)/entries.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListScheduleEntries")
        )
    }

    public func replaceEntry(entryId: Int, req: ReplaceScheduleEntryRequest) async throws -> ScheduleEntry {
        return try await request(
            OperationInfo(service: "Schedules", operation: "ReplaceScheduleEntry", resourceType: "schedule_entry", isMutation: true, resourceId: entryId),
            method: "PUT",
            path: "/schedule_entries/\(entryId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceScheduleEntry")
        )
    }

    public func updateSettings(scheduleId: Int, req: UpdateScheduleSettingsRequest) async throws -> Schedule {
        return try await request(
            OperationInfo(service: "Schedules", operation: "UpdateScheduleSettings", resourceType: "schedule_setting", isMutation: true, resourceId: scheduleId),
            method: "PUT",
            path: "/schedules/\(scheduleId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateScheduleSettings")
        )
    }
}

extension SchedulesService: SchedulesServiceProtocol {}
