// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct NavigationPingsInternalOptions: Sendable {
    /// How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range.
    public var limit: Int?

    public init(limit: Int? = nil) {
        self.limit = limit
    }
}


/// The `InternalService` surface as a protocol, for injecting a test double.
///
/// Depend on `any InternalServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.internal` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol InternalServiceProtocol: Sendable {
    func createDevice(req: CreateDeviceRequest, requestOptions: RequestOptions) async throws -> Device
    func createReply(recordingId: Int, req: CreateReplyRequest, requestOptions: RequestOptions) async throws
    func deleteDevice(deviceId: Int, requestOptions: RequestOptions) async throws
    func device(deviceId: Int, requestOptions: RequestOptions) async throws -> Device
    func navigationAssignments(requestOptions: RequestOptions) async throws -> GetNavigationAssignmentsResponseContent
    func navigationPings(options: NavigationPingsInternalOptions?, requestOptions: RequestOptions) async throws -> GetNavigationPingsResponseContent
    func timeZoneSuggestion(deviceTimeZoneName: String, requestOptions: RequestOptions) async throws -> TimeZoneSuggestion?
    func updateDevice(deviceId: Int, req: UpdateDeviceRequest, requestOptions: RequestOptions) async throws
}

extension InternalServiceProtocol {
    @_alwaysEmitIntoClient public func createDevice(req: CreateDeviceRequest) async throws -> Device {
        return try await createDevice(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createReply(recordingId: Int, req: CreateReplyRequest) async throws {
        try await createReply(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteDevice(deviceId: Int) async throws {
        try await deleteDevice(deviceId: deviceId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func device(deviceId: Int) async throws -> Device {
        return try await device(deviceId: deviceId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func navigationAssignments() async throws -> GetNavigationAssignmentsResponseContent {
        return try await navigationAssignments(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func navigationPings() async throws -> GetNavigationPingsResponseContent {
        return try await navigationPings(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func navigationPings(options: NavigationPingsInternalOptions?) async throws -> GetNavigationPingsResponseContent {
        return try await navigationPings(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func navigationPings(requestOptions: RequestOptions) async throws -> GetNavigationPingsResponseContent {
        return try await navigationPings(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func timeZoneSuggestion(deviceTimeZoneName: String) async throws -> TimeZoneSuggestion? {
        return try await timeZoneSuggestion(deviceTimeZoneName: deviceTimeZoneName, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateDevice(deviceId: Int, req: UpdateDeviceRequest) async throws {
        try await updateDevice(deviceId: deviceId, req: req, requestOptions: .init())
    }
}

extension InternalServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createDevice(req: CreateDeviceRequest, requestOptions: RequestOptions) async throws -> Device {
        throw NotFakedError(service: "InternalService", method: "createDevice", requirement: "createDevice(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createReply(recordingId: Int, req: CreateReplyRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "InternalService", method: "createReply", requirement: "createReply(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteDevice(deviceId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "InternalService", method: "deleteDevice", requirement: "deleteDevice(deviceId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func device(deviceId: Int, requestOptions: RequestOptions) async throws -> Device {
        throw NotFakedError(service: "InternalService", method: "device", requirement: "device(deviceId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func navigationAssignments(requestOptions: RequestOptions) async throws -> GetNavigationAssignmentsResponseContent {
        throw NotFakedError(service: "InternalService", method: "navigationAssignments", requirement: "navigationAssignments(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func navigationPings(options: NavigationPingsInternalOptions?, requestOptions: RequestOptions) async throws -> GetNavigationPingsResponseContent {
        throw NotFakedError(service: "InternalService", method: "navigationPings", requirement: "navigationPings(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func timeZoneSuggestion(deviceTimeZoneName: String, requestOptions: RequestOptions) async throws -> TimeZoneSuggestion? {
        throw NotFakedError(service: "InternalService", method: "timeZoneSuggestion", requirement: "timeZoneSuggestion(deviceTimeZoneName:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateDevice(deviceId: Int, req: UpdateDeviceRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "InternalService", method: "updateDevice", requirement: "updateDevice(deviceId:req:requestOptions:)")
    }
}

/// Service for Internal operations.
///
/// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
public final class InternalService: BaseService, @unchecked Sendable {
    /// Register this device for push notifications on the current user in this account, or refresh its registration.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func createDevice(req: CreateDeviceRequest, requestOptions: RequestOptions = .init()) async throws -> Device {
        return try await request(
            OperationInfo(service: "Internal", operation: "CreateDevice", resourceType: "device", isMutation: true),
            method: "POST",
            path: "/internal/devices.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDevice"),
            requestOptions: requestOptions
        )
    }

    /// Reply to a recording from its push notification. 204 even when nothing is made.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func createReply(recordingId: Int, req: CreateReplyRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Internal", operation: "CreateReply", resourceType: "reply", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/internal/replies/\(recordingId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateReply"),
            requestOptions: requestOptions
        )
    }

    /// Unregister one of the current user's devices, so it gets no more push notifications from this account.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func deleteDevice(deviceId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Internal", operation: "DeleteDevice", resourceType: "device", isMutation: true, resourceId: deviceId),
            method: "DELETE",
            path: "/internal/devices/\(deviceId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteDevice"),
            requestOptions: requestOptions
        )
    }

    /// Get one of the current user's registered devices.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func device(deviceId: Int, requestOptions: RequestOptions = .init()) async throws -> Device {
        return try await request(
            OperationInfo(service: "Internal", operation: "GetDevice", resourceType: "device", isMutation: false, resourceId: deviceId),
            method: "GET",
            path: "/internal/devices/\(deviceId).json",
            retryConfig: Metadata.retryConfig(for: "GetDevice"),
            requestOptions: requestOptions
        )
    }

    /// Get the navigation menu's assignments: the current user's prioritized assignments and up to ten more that are due soon, recently due, or undated.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func navigationAssignments(requestOptions: RequestOptions = .init()) async throws -> GetNavigationAssignmentsResponseContent {
        return try await request(
            OperationInfo(service: "Internal", operation: "GetNavigationAssignments", resourceType: "navigation_assignment", isMutation: false),
            method: "GET",
            path: "/my/navigation/assignment.json",
            retryConfig: Metadata.retryConfig(for: "GetNavigationAssignments"),
            requestOptions: requestOptions
        )
    }

    /// Get the navigation menu's Pings: the current user's unread Pings and, when they have any, their most recently active Pings.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func navigationPings(options: NavigationPingsInternalOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetNavigationPingsResponseContent {
        var queryItems: [URLQueryItem] = []
        if let limit = options?.limit {
            queryItems.append(URLQueryItem(name: "limit", value: String(limit)))
        }
        return try await request(
            OperationInfo(service: "Internal", operation: "GetNavigationPings", resourceType: "navigation_ping", isMutation: false),
            method: "GET",
            path: "/my/navigation/pings.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetNavigationPings"),
            requestOptions: requestOptions
        )
    }

    /// Get the time zone to offer a device in another one, or nothing if none is.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func timeZoneSuggestion(deviceTimeZoneName: String, requestOptions: RequestOptions = .init()) async throws -> TimeZoneSuggestion? {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "device_time_zone_name", value: deviceTimeZoneName))
        return try await requestIfAny(
            OperationInfo(service: "Internal", operation: "GetTimeZoneSuggestion", resourceType: "time_zone_suggestion", isMutation: false),
            method: "GET",
            path: "/my/time_zone_suggestion.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetTimeZoneSuggestion"),
            requestOptions: requestOptions
        )
    }

    /// Update one of the current user's registered devices: only the members sent change.
    ///
    /// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    public func updateDevice(deviceId: Int, req: UpdateDeviceRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Internal", operation: "UpdateDevice", resourceType: "device", isMutation: true, resourceId: deviceId),
            method: "PUT",
            path: "/internal/devices/\(deviceId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateDevice"),
            requestOptions: requestOptions
        )
    }
}

extension InternalService: InternalServiceProtocol {}
