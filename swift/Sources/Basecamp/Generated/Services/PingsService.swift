// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct ListPingAutocompletablesPingOptions: Sendable {
    /// Leave out existing Pings; groups of the offered people stay. False or omitted includes them.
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


/// The `PingsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any PingsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.pings` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol PingsServiceProtocol: Sendable {
    func create(req: CreatePingRequest, requestOptions: RequestOptions) async throws -> Ping
    func matchingPingGroups(personIds: [Int], requestOptions: RequestOptions) async throws -> GetMatchingPingGroupsResponseContent
    func get(pingId: Int, requestOptions: RequestOptions) async throws -> Ping
    func listPingAutocompletables(options: ListPingAutocompletablesPingOptions?, requestOptions: RequestOptions) async throws -> [PingAutocompletable]
    func list(requestOptions: RequestOptions) async throws -> [Ping]
}

extension PingsServiceProtocol {
    @_alwaysEmitIntoClient public func create(req: CreatePingRequest) async throws -> Ping {
        return try await create(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func matchingPingGroups(personIds: [Int]) async throws -> GetMatchingPingGroupsResponseContent {
        return try await matchingPingGroups(personIds: personIds, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(pingId: Int) async throws -> Ping {
        return try await get(pingId: pingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingAutocompletables() async throws -> [PingAutocompletable] {
        return try await listPingAutocompletables(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingAutocompletables(options: ListPingAutocompletablesPingOptions?) async throws -> [PingAutocompletable] {
        return try await listPingAutocompletables(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingAutocompletables(requestOptions: RequestOptions) async throws -> [PingAutocompletable] {
        return try await listPingAutocompletables(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func list() async throws -> [Ping] {
        return try await list(requestOptions: .init())
    }
}

extension PingsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(req: CreatePingRequest, requestOptions: RequestOptions) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "create", requirement: "create(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func matchingPingGroups(personIds: [Int], requestOptions: RequestOptions) async throws -> GetMatchingPingGroupsResponseContent {
        throw NotFakedError(service: "PingsService", method: "matchingPingGroups", requirement: "matchingPingGroups(personIds:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(pingId: Int, requestOptions: RequestOptions) async throws -> Ping {
        throw NotFakedError(service: "PingsService", method: "get", requirement: "get(pingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPingAutocompletables(options: ListPingAutocompletablesPingOptions?, requestOptions: RequestOptions) async throws -> [PingAutocompletable] {
        throw NotFakedError(service: "PingsService", method: "listPingAutocompletables", requirement: "listPingAutocompletables(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(requestOptions: RequestOptions) async throws -> [Ping] {
        throw NotFakedError(service: "PingsService", method: "list", requirement: "list(requestOptions:)")
    }
}

public final class PingsService: BaseService, @unchecked Sendable {
    /// Create a Ping with people, or return the one that already holds exactly them.
    public func create(req: CreatePingRequest, requestOptions: RequestOptions = .init()) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "CreatePing", resourceType: "ping", isMutation: true),
            method: "POST",
            path: "/circles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreatePing"),
            requestOptions: requestOptions
        )
    }

    /// Find the group Pings that already hold everyone someone is about to ping, so they can pick one up instead of starting another.
    public func matchingPingGroups(personIds: [Int], requestOptions: RequestOptions = .init()) async throws -> GetMatchingPingGroupsResponseContent {
        var queryItems: [URLQueryItem] = []
        for item in personIds {
            queryItems.append(URLQueryItem(name: "person_ids[]", value: String(item)))
        }
        return try await request(
            OperationInfo(service: "Pings", operation: "GetMatchingPingGroups", resourceType: "matching_ping_group", isMutation: false),
            method: "GET",
            path: "/my/sidebar/circles/group_matches.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetMatchingPingGroups"),
            requestOptions: requestOptions
        )
    }

    /// Get a Ping by its id, which is its bucket's id.
    public func get(pingId: Int, requestOptions: RequestOptions = .init()) async throws -> Ping {
        return try await request(
            OperationInfo(service: "Pings", operation: "GetPing", resourceType: "ping", isMutation: false, resourceId: pingId),
            method: "GET",
            path: "/circles/\(pingId).json",
            retryConfig: Metadata.retryConfig(for: "GetPing"),
            requestOptions: requestOptions
        )
    }

    /// List the people, groups and Pings the current user can start a Ping with: the Pings people-picker.
    public func listPingAutocompletables(options: ListPingAutocompletablesPingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [PingAutocompletable] {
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
            retryConfig: Metadata.retryConfig(for: "ListPingAutocompletables"),
            requestOptions: requestOptions
        )
    }

    /// Get Pings: the caller's active Pings that have a line in them, most recently updated first, in one unpaginated response.
    public func list(requestOptions: RequestOptions = .init()) async throws -> [Ping] {
        return try await request(
            OperationInfo(service: "Pings", operation: "ListPings", resourceType: "ping", isMutation: false),
            method: "GET",
            path: "/circles.json",
            retryConfig: Metadata.retryConfig(for: "ListPings"),
            requestOptions: requestOptions
        )
    }
}

extension PingsService: PingsServiceProtocol {}
