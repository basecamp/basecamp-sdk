// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket
import BasecampSharedWormhole

/// The `WormholesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any WormholesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.wormholes` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol WormholesServiceProtocol: Sendable {
    func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest, requestOptions: RequestOptions) async throws -> Wormhole
    func delete(bucketId: Int, wormholeId: Int, requestOptions: RequestOptions) async throws
    func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest, requestOptions: RequestOptions) async throws -> Wormhole
}

extension WormholesServiceProtocol {
    @_alwaysEmitIntoClient public func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest) async throws -> Wormhole {
        return try await create(bucketId: bucketId, cardTableId: cardTableId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(bucketId: Int, wormholeId: Int) async throws {
        try await delete(bucketId: bucketId, wormholeId: wormholeId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest) async throws -> Wormhole {
        return try await update(bucketId: bucketId, wormholeId: wormholeId, req: req, requestOptions: .init())
    }
}

extension WormholesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest, requestOptions: RequestOptions) async throws -> Wormhole {
        throw NotFakedError(service: "WormholesService", method: "create", requirement: "create(bucketId:cardTableId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(bucketId: Int, wormholeId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "WormholesService", method: "delete", requirement: "delete(bucketId:wormholeId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest, requestOptions: RequestOptions) async throws -> Wormhole {
        throw NotFakedError(service: "WormholesService", method: "update", requirement: "update(bucketId:wormholeId:req:requestOptions:)")
    }
}

public final class WormholesService: BaseService, @unchecked Sendable {
    /// Add a wormhole to a card table: a standing shortcut that sends cards to a column on another card table, usually in another project.
    public func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest, requestOptions: RequestOptions = .init()) async throws -> Wormhole {
        return try await request(
            OperationInfo(service: "Wormholes", operation: "CreateWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: cardTableId),
            method: "POST",
            path: "/buckets/\(bucketId)/card_tables/\(cardTableId)/wormholes.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateWormhole"),
            requestOptions: requestOptions
        )
    }

    /// Permanently delete a card table's wormhole, the shortcut that sends cards to another card table.
    public func delete(bucketId: Int, wormholeId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Wormholes", operation: "DeleteWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: wormholeId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/card_tables/wormholes/\(wormholeId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteWormhole"),
            requestOptions: requestOptions
        )
    }

    /// Point a card table's wormhole, its shortcut for sending cards to another card table, at a different destination column
    public func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest, requestOptions: RequestOptions = .init()) async throws -> Wormhole {
        return try await request(
            OperationInfo(service: "Wormholes", operation: "UpdateWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: wormholeId),
            method: "PUT",
            path: "/buckets/\(bucketId)/card_tables/wormholes/\(wormholeId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateWormhole"),
            requestOptions: requestOptions
        )
    }
}

extension WormholesService: WormholesServiceProtocol {}
