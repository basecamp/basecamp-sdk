// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The `CalendarsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CalendarsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.calendars` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CalendarsServiceProtocol: Sendable {
    func getCalendar(calendarId: Int, requestOptions: RequestOptions) async throws -> BasecampCalendar
    func updateCalendar(calendarId: Int, req: UpdateCalendarRequest, requestOptions: RequestOptions) async throws -> BasecampCalendar
}

extension CalendarsServiceProtocol {
    @_alwaysEmitIntoClient public func getCalendar(calendarId: Int) async throws -> BasecampCalendar {
        return try await getCalendar(calendarId: calendarId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest) async throws -> BasecampCalendar {
        return try await updateCalendar(calendarId: calendarId, req: req, requestOptions: .init())
    }
}

extension CalendarsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func getCalendar(calendarId: Int, requestOptions: RequestOptions) async throws -> BasecampCalendar {
        throw NotFakedError(service: "CalendarsService", method: "getCalendar", requirement: "getCalendar(calendarId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest, requestOptions: RequestOptions) async throws -> BasecampCalendar {
        throw NotFakedError(service: "CalendarsService", method: "updateCalendar", requirement: "updateCalendar(calendarId:req:requestOptions:)")
    }
}

public final class CalendarsService: BaseService, @unchecked Sendable {
    /// Get a calendar by its bucket id.
    public func getCalendar(calendarId: Int, requestOptions: RequestOptions = .init()) async throws -> BasecampCalendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "GetCalendar", resourceType: "calendar", isMutation: false, resourceId: calendarId),
            method: "GET",
            path: "/calendars/\(calendarId).json",
            retryConfig: Metadata.retryConfig(for: "GetCalendar"),
            requestOptions: requestOptions
        )
    }

    /// Update a calendar's display color.
    public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest, requestOptions: RequestOptions = .init()) async throws -> BasecampCalendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "UpdateCalendar", resourceType: "calendar", isMutation: true, resourceId: calendarId),
            method: "PUT",
            path: "/calendars/\(calendarId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCalendar"),
            requestOptions: requestOptions
        )
    }
}

extension CalendarsService: CalendarsServiceProtocol {}
