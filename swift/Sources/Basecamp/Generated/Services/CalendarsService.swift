// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class CalendarsService: BaseService, @unchecked Sendable {
    public func getCalendar(calendarId: Int, requestOptions: RequestOptions = .init()) async throws -> BasecampCalendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "GetCalendar", resourceType: "calendar", isMutation: false, resourceId: calendarId),
            method: "GET",
            path: "/calendars/\(calendarId)",
            retryConfig: Metadata.retryConfig(for: "GetCalendar"),
            requestOptions: requestOptions
        )
    }

    public func updateCalendar(calendarId: Int, req: UpdateCalendarRequest, requestOptions: RequestOptions = .init()) async throws -> BasecampCalendar {
        return try await request(
            OperationInfo(service: "Calendars", operation: "UpdateCalendar", resourceType: "calendar", isMutation: true, resourceId: calendarId),
            method: "PUT",
            path: "/calendars/\(calendarId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCalendar"),
            requestOptions: requestOptions
        )
    }
}
