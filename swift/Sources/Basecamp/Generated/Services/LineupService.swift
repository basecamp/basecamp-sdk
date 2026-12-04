// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `LineupService` surface as a protocol, for injecting a test double.
///
/// Depend on `any LineupServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.lineup` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol LineupServiceProtocol: Sendable {
    func create(req: CreateLineupMarkerRequest) async throws -> LineupMarker
    func delete(markerId: Int) async throws
    func listLineupMarkers() async throws -> [LineupMarker]
    func update(markerId: Int, req: UpdateLineupMarkerRequest) async throws -> LineupMarker
}

extension LineupServiceProtocol where Self: BasecampFake {
    public func create(req: CreateLineupMarkerRequest) async throws -> LineupMarker {
        throw NotFakedError(service: "LineupService", method: "create")
    }
    public func delete(markerId: Int) async throws {
        throw NotFakedError(service: "LineupService", method: "delete")
    }
    public func listLineupMarkers() async throws -> [LineupMarker] {
        throw NotFakedError(service: "LineupService", method: "listLineupMarkers")
    }
    public func update(markerId: Int, req: UpdateLineupMarkerRequest) async throws -> LineupMarker {
        throw NotFakedError(service: "LineupService", method: "update")
    }
}

public final class LineupService: BaseService, @unchecked Sendable {
    public func create(req: CreateLineupMarkerRequest) async throws -> LineupMarker {
        return try await request(
            OperationInfo(service: "Lineup", operation: "CreateLineupMarker", resourceType: "lineup_marker", isMutation: true),
            method: "POST",
            path: "/lineup/markers.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateLineupMarker")
        )
    }

    public func delete(markerId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Lineup", operation: "DeleteLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "DELETE",
            path: "/lineup/markers/\(markerId)",
            retryConfig: Metadata.retryConfig(for: "DeleteLineupMarker")
        )
    }

    public func listLineupMarkers() async throws -> [LineupMarker] {
        return try await request(
            OperationInfo(service: "Lineup", operation: "ListLineupMarkers", resourceType: "lineup_marker", isMutation: false),
            method: "GET",
            path: "/lineup/markers.json",
            retryConfig: Metadata.retryConfig(for: "ListLineupMarkers")
        )
    }

    public func update(markerId: Int, req: UpdateLineupMarkerRequest) async throws -> LineupMarker {
        return try await request(
            OperationInfo(service: "Lineup", operation: "UpdateLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "PUT",
            path: "/lineup/markers/\(markerId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateLineupMarker")
        )
    }
}

extension LineupService: LineupServiceProtocol {}
