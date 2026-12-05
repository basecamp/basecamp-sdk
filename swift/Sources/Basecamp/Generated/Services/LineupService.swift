// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class LineupService: BaseService, @unchecked Sendable {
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

    public func delete(markerId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Lineup", operation: "DeleteLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "DELETE",
            path: "/lineup/markers/\(markerId)",
            retryConfig: Metadata.retryConfig(for: "DeleteLineupMarker"),
            requestOptions: requestOptions
        )
    }

    public func listLineupMarkers(requestOptions: RequestOptions = .init()) async throws -> [LineupMarker] {
        return try await request(
            OperationInfo(service: "Lineup", operation: "ListLineupMarkers", resourceType: "lineup_marker", isMutation: false),
            method: "GET",
            path: "/lineup/markers.json",
            retryConfig: Metadata.retryConfig(for: "ListLineupMarkers"),
            requestOptions: requestOptions
        )
    }

    public func update(markerId: Int, req: UpdateLineupMarkerRequest, requestOptions: RequestOptions = .init()) async throws -> LineupMarker {
        return try await request(
            OperationInfo(service: "Lineup", operation: "UpdateLineupMarker", resourceType: "lineup_marker", isMutation: true, resourceId: markerId),
            method: "PUT",
            path: "/lineup/markers/\(markerId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateLineupMarker"),
            requestOptions: requestOptions
        )
    }
}
