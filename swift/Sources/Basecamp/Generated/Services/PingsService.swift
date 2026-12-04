// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListPingAutocompletablesPingOptions: Sendable {
    /// Leave out existing Pings; groups of the offered people stay. BC3 treats any value as true, so pass true or omit it.
    public var peopleOnly: Bool?
    /// Offer existing group Pings as `circle` entries and add `rank` to every entry.
    public var includeCircleEntries: Bool?
    /// With include_circle_entries, also offer group Pings nobody has named.
    public var includeUnnamedCircles: Bool?

    public init(peopleOnly: Bool? = nil, includeCircleEntries: Bool? = nil, includeUnnamedCircles: Bool? = nil) {
        self.peopleOnly = peopleOnly
        self.includeCircleEntries = includeCircleEntries
        self.includeUnnamedCircles = includeUnnamedCircles
    }
}


public final class PingsService: BaseService, @unchecked Sendable {
    public func create(req: CreatePingRequest) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "CreatePing", resourceType: "ping", isMutation: true),
            method: "POST",
            path: "/circles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreatePing")
        )
    }

    public func get(pingId: Int) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "GetPing", resourceType: "ping", isMutation: false, resourceId: pingId),
            method: "GET",
            path: "/circles/\(pingId)",
            retryConfig: Metadata.retryConfig(for: "GetPing")
        )
    }

    public func listPingAutocompletables(options: ListPingAutocompletablesPingOptions? = nil) async throws -> [PingAutocompletable] {
        var queryItems: [URLQueryItem] = []
        if let peopleOnly = options?.peopleOnly {
            queryItems.append(URLQueryItem(name: "people_only", value: String(peopleOnly)))
        }
        if let includeCircleEntries = options?.includeCircleEntries {
            queryItems.append(URLQueryItem(name: "include_circle_entries", value: String(includeCircleEntries)))
        }
        if let includeUnnamedCircles = options?.includeUnnamedCircles {
            queryItems.append(URLQueryItem(name: "include_unnamed_circles", value: String(includeUnnamedCircles)))
        }
        return try await request(
            OperationInfo(service: "Pings", operation: "ListPingAutocompletables", resourceType: "ping_autocompletable", isMutation: false),
            method: "GET",
            path: "/autocompletables/circles/people.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "ListPingAutocompletables")
        )
    }

    public func list() async throws -> [Ping] {
        return try await request(
            OperationInfo(service: "Pings", operation: "ListPings", resourceType: "ping", isMutation: false),
            method: "GET",
            path: "/circles.json",
            retryConfig: Metadata.retryConfig(for: "ListPings")
        )
    }
}
