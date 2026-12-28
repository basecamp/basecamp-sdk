// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The `LineupService` surface as a protocol, for injecting a test double.
///
/// Depend on `any LineupServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.lineup` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol LineupServiceProtocol: Sendable {
    func create(req: CreateLineupMarkerRequest, requestOptions: RequestOptions) async throws -> LineupMarker
    func delete(markerId: Int, requestOptions: RequestOptions) async throws
    func listLineupMarkers(requestOptions: RequestOptions) async throws -> [LineupMarker]
    func update(markerId: Int, req: UpdateLineupMarkerRequest, requestOptions: RequestOptions) async throws -> LineupMarker
}

extension LineupServiceProtocol {
    @_alwaysEmitIntoClient public func create(req: CreateLineupMarkerRequest) async throws -> LineupMarker {
        return try await create(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(markerId: Int) async throws {
        try await delete(markerId: markerId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLineupMarkers() async throws -> [LineupMarker] {
        return try await listLineupMarkers(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(markerId: Int, req: UpdateLineupMarkerRequest) async throws -> LineupMarker {
        return try await update(markerId: markerId, req: req, requestOptions: .init())
    }
}

extension LineupServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(req: CreateLineupMarkerRequest, requestOptions: RequestOptions) async throws -> LineupMarker {
        throw NotFakedError(service: "LineupService", method: "create", requirement: "create(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(markerId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "LineupService", method: "delete", requirement: "delete(markerId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listLineupMarkers(requestOptions: RequestOptions) async throws -> [LineupMarker] {
        throw NotFakedError(service: "LineupService", method: "listLineupMarkers", requirement: "listLineupMarkers(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(markerId: Int, req: UpdateLineupMarkerRequest, requestOptions: RequestOptions) async throws -> LineupMarker {
        throw NotFakedError(service: "LineupService", method: "update", requirement: "update(markerId:req:requestOptions:)")
    }
}

public final class LineupService: BaseService, @unchecked Sendable {
    /// Create a new lineup marker. Returns the created marker.
    public func create(req: CreateLineupMarkerRequest, requestOptions: RequestOptions = .init()) async throws -> LineupMarker {
        return try await request(
            OperationInfo(service: "Lineup", operation: "CreateLineupMarker", resourceType: "lineup_marker", isMutation: true),
            method: "POST",
            path: "/lineup/markers.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateLineupMarker"),
            requestOptions: requestOptions
        )
    }

    /// Delete a lineup marker
    public func delete(markerId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Lineup", operation: "DeleteLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "DELETE",
            path: "/lineup/markers/\(markerId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteLineupMarker"),
            requestOptions: requestOptions
        )
    }

    /// List all lineup markers for the account
    public func listLineupMarkers(requestOptions: RequestOptions = .init()) async throws -> [LineupMarker] {
        return try await request(
            OperationInfo(service: "Lineup", operation: "ListLineupMarkers", resourceType: "lineup_marker", isMutation: false),
            method: "GET",
            path: "/lineup/markers.json",
            retryConfig: Metadata.retryConfig(for: "ListLineupMarkers"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing lineup marker. Returns the updated marker.
    public func update(markerId: Int, req: UpdateLineupMarkerRequest, requestOptions: RequestOptions = .init()) async throws -> LineupMarker {
        return try await request(
            OperationInfo(service: "Lineup", operation: "UpdateLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "PUT",
            path: "/lineup/markers/\(markerId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateLineupMarker"),
            requestOptions: requestOptions
        )
    }
}

extension LineupService: LineupServiceProtocol {}
