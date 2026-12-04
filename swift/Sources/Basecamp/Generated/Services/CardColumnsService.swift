// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `CardColumnsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardColumnsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cardColumns` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardColumnsServiceProtocol: Sendable {
    func create(cardTableId: Int, req: CreateCardColumnRequest) async throws -> CardColumn
    func disableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn
    func enableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn
    func get(columnId: Int) async throws -> CardColumn
    func move(cardTableId: Int, req: MoveCardColumnRequest) async throws
    func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest) async throws -> CardColumn
    func subscribeToColumn(columnId: Int) async throws
    func unsubscribeFromColumn(columnId: Int) async throws
    func update(columnId: Int, req: UpdateCardColumnRequest) async throws -> CardColumn
}

extension CardColumnsServiceProtocol where Self: BasecampFake {
    public func create(cardTableId: Int, req: CreateCardColumnRequest) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "create")
    }
    public func disableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "disableOnHold")
    }
    public func enableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "enableOnHold")
    }
    public func get(columnId: Int) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "get")
    }
    public func move(cardTableId: Int, req: MoveCardColumnRequest) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "move")
    }
    public func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "setColor")
    }
    public func subscribeToColumn(columnId: Int) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "subscribeToColumn")
    }
    public func unsubscribeFromColumn(columnId: Int) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "unsubscribeFromColumn")
    }
    public func update(columnId: Int, req: UpdateCardColumnRequest) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "update")
    }
}

public final class CardColumnsService: BaseService, @unchecked Sendable {
    public func create(cardTableId: Int, req: CreateCardColumnRequest) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "CreateCardColumn", resourceType: "card_column", isMutation: true, resourceId: cardTableId),
            method: "POST",
            path: "/card_tables/\(cardTableId)/columns.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCardColumn")
        )
    }

    public func disableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "DisableCardColumnOnHold", resourceType: "card_column_on_hold", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/on_hold.json",
            retryConfig: Metadata.retryConfig(for: "DisableCardColumnOnHold")
        )
    }

    public func enableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "EnableCardColumnOnHold", resourceType: "card_column_on_hold", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "POST",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/on_hold.json",
            retryConfig: Metadata.retryConfig(for: "EnableCardColumnOnHold")
        )
    }

    public func get(columnId: Int) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "GetCardColumn", resourceType: "card_column", isMutation: false, resourceId: columnId),
            method: "GET",
            path: "/card_tables/columns/\(columnId)",
            retryConfig: Metadata.retryConfig(for: "GetCardColumn")
        )
    }

    public func move(cardTableId: Int, req: MoveCardColumnRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "MoveCardColumn", resourceType: "card_column", isMutation: true, resourceId: cardTableId),
            method: "POST",
            path: "/card_tables/\(cardTableId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveCardColumn")
        )
    }

    public func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "SetCardColumnColor", resourceType: "card_column_color", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "PUT",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/color.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetCardColumnColor")
        )
    }

    public func subscribeToColumn(columnId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "SubscribeToCardColumn", resourceType: "to_card_column", isMutation: true, resourceId: columnId),
            method: "POST",
            path: "/card_tables/lists/\(columnId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "SubscribeToCardColumn")
        )
    }

    public func unsubscribeFromColumn(columnId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "UnsubscribeFromCardColumn", resourceType: "from_card_column", isMutation: true, resourceId: columnId),
            method: "DELETE",
            path: "/card_tables/lists/\(columnId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "UnsubscribeFromCardColumn")
        )
    }

    public func update(columnId: Int, req: UpdateCardColumnRequest) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "UpdateCardColumn", resourceType: "card_column", isMutation: true, resourceId: columnId),
            method: "PUT",
            path: "/card_tables/columns/\(columnId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCardColumn")
        )
    }
}

extension CardColumnsService: CardColumnsServiceProtocol {}
