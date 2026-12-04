// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct NavigationPingsInternalOptions: Sendable {
    /// How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range.
    public var limit: Int?

    public init(limit: Int? = nil) {
        self.limit = limit
    }
}


/// Service for Internal operations.
///
/// Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
public final class InternalService: BaseService, @unchecked Sendable {
    /// Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
    public func navigationAssignments() async throws -> GetNavigationAssignmentsResponseContent {
        return try await request(
            OperationInfo(service: "Internal", operation: "GetNavigationAssignments", resourceType: "navigation_assignment", isMutation: false),
            method: "GET",
            path: "/my/navigation/assignment.json",
            retryConfig: Metadata.retryConfig(for: "GetNavigationAssignments")
        )
    }

    /// Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
    public func navigationPings(options: NavigationPingsInternalOptions? = nil) async throws -> GetNavigationPingsResponseContent {
        var queryItems: [URLQueryItem] = []
        if let limit = options?.limit {
            queryItems.append(URLQueryItem(name: "limit", value: String(limit)))
        }
        return try await request(
            OperationInfo(service: "Internal", operation: "GetNavigationPings", resourceType: "navigation_ping", isMutation: false),
            method: "GET",
            path: "/my/navigation/pings.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetNavigationPings")
        )
    }
}
