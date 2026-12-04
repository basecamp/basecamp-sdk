// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `CalendarsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CalendarsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.calendars` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CalendarsServiceProtocol: Sendable {
    func getCalendar(calendarId: Int) async throws -> Calendar
    func updateCalendar(calendarId: Int, req: UpdateCalendarRequest) async throws -> Calendar
}

extension CalendarsServiceProtocol where Self: BasecampFake {
    public func getCalendar(calendarId: Int) async throws -> Calendar {
        throw NotFakedError(service: "CalendarsService", method: "getCalendar")
    }
    public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest) async throws -> Calendar {
        throw NotFakedError(service: "CalendarsService", method: "updateCalendar")
    }
}

public final class CalendarsService: BaseService, @unchecked Sendable {
    public func getCalendar(calendarId: Int) async throws -> Calendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "GetCalendar", resourceType: "calendar", isMutation: false, resourceId: calendarId),
            method: "GET",
            path: "/calendars/\(calendarId)",
            retryConfig: Metadata.retryConfig(for: "GetCalendar")
        )
    }

    public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest) async throws -> Calendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "UpdateCalendar", resourceType: "calendar", isMutation: true, resourceId: calendarId),
            method: "PUT",
            path: "/calendars/\(calendarId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCalendar")
        )
    }
}

extension CalendarsService: CalendarsServiceProtocol {}
