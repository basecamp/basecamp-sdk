// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `WormholesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any WormholesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.wormholes` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol WormholesServiceProtocol: Sendable {
    func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest) async throws -> Wormhole
    func delete(bucketId: Int, wormholeId: Int) async throws
    func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest) async throws -> Wormhole
}

extension WormholesServiceProtocol where Self: BasecampFake {
    public func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest) async throws -> Wormhole {
        throw NotFakedError(service: "WormholesService", method: "create")
    }
    public func delete(bucketId: Int, wormholeId: Int) async throws {
        throw NotFakedError(service: "WormholesService", method: "delete")
    }
    public func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest) async throws -> Wormhole {
        throw NotFakedError(service: "WormholesService", method: "update")
    }
}

public final class WormholesService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, cardTableId: Int, req: CreateWormholeRequest) async throws -> Wormhole {
        return try await request(
            OperationInfo(service: "Wormholes", operation: "CreateWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: cardTableId),
            method: "POST",
            path: "/buckets/\(bucketId)/card_tables/\(cardTableId)/wormholes.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateWormhole")
        )
    }

    public func delete(bucketId: Int, wormholeId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Wormholes", operation: "DeleteWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: wormholeId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/card_tables/wormholes/\(wormholeId)",
            retryConfig: Metadata.retryConfig(for: "DeleteWormhole")
        )
    }

    public func update(bucketId: Int, wormholeId: Int, req: UpdateWormholeRequest) async throws -> Wormhole {
        return try await request(
            OperationInfo(service: "Wormholes", operation: "UpdateWormhole", resourceType: "wormhole", isMutation: true, projectId: bucketId, resourceId: wormholeId),
            method: "PUT",
            path: "/buckets/\(bucketId)/card_tables/wormholes/\(wormholeId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateWormhole")
        )
    }
}

extension WormholesService: WormholesServiceProtocol {}
