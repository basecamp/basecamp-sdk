// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

/// The `CardColumnsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardColumnsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cardColumns` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardColumnsServiceProtocol: Sendable {
    func create(cardTableId: Int, req: CreateCardColumnRequest, requestOptions: RequestOptions) async throws -> CardColumn
    func disableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn
    func enableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn
    func get(columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn
    func move(cardTableId: Int, req: MoveCardColumnRequest, requestOptions: RequestOptions) async throws
    func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest, requestOptions: RequestOptions) async throws -> CardColumn
    func subscribeToColumn(columnId: Int, requestOptions: RequestOptions) async throws
    func unsubscribeFromColumn(columnId: Int, requestOptions: RequestOptions) async throws
    func update(columnId: Int, req: UpdateCardColumnRequest, requestOptions: RequestOptions) async throws -> CardColumn
}

extension CardColumnsServiceProtocol {
    @_alwaysEmitIntoClient public func create(cardTableId: Int, req: CreateCardColumnRequest) async throws -> CardColumn {
        return try await create(cardTableId: cardTableId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func disableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        return try await disableOnHold(bucketId: bucketId, columnId: columnId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func enableOnHold(bucketId: Int, columnId: Int) async throws -> CardColumn {
        return try await enableOnHold(bucketId: bucketId, columnId: columnId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(columnId: Int) async throws -> CardColumn {
        return try await get(columnId: columnId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func move(cardTableId: Int, req: MoveCardColumnRequest) async throws {
        try await move(cardTableId: cardTableId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest) async throws -> CardColumn {
        return try await setColor(bucketId: bucketId, columnId: columnId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func subscribeToColumn(columnId: Int) async throws {
        try await subscribeToColumn(columnId: columnId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unsubscribeFromColumn(columnId: Int) async throws {
        try await unsubscribeFromColumn(columnId: columnId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(columnId: Int, req: UpdateCardColumnRequest) async throws -> CardColumn {
        return try await update(columnId: columnId, req: req, requestOptions: .init())
    }
}

extension CardColumnsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(cardTableId: Int, req: CreateCardColumnRequest, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "create", requirement: "create(cardTableId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func disableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "disableOnHold", requirement: "disableOnHold(bucketId:columnId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func enableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "enableOnHold", requirement: "enableOnHold(bucketId:columnId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(columnId: Int, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "get", requirement: "get(columnId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func move(cardTableId: Int, req: MoveCardColumnRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "move", requirement: "move(cardTableId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "setColor", requirement: "setColor(bucketId:columnId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func subscribeToColumn(columnId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "subscribeToColumn", requirement: "subscribeToColumn(columnId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unsubscribeFromColumn(columnId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CardColumnsService", method: "unsubscribeFromColumn", requirement: "unsubscribeFromColumn(columnId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(columnId: Int, req: UpdateCardColumnRequest, requestOptions: RequestOptions) async throws -> CardColumn {
        throw NotFakedError(service: "CardColumnsService", method: "update", requirement: "update(columnId:req:requestOptions:)")
    }
}

public final class CardColumnsService: BaseService, @unchecked Sendable {
    /// Create a column in a card table
    public func create(cardTableId: Int, req: CreateCardColumnRequest, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "CreateCardColumn", resourceType: "card_column", isMutation: true, resourceId: cardTableId),
            method: "POST",
            path: "/card_tables/\(cardTableId)/columns.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCardColumn"),
            requestOptions: requestOptions
        )
    }

    /// Disable on-hold section in a column
    public func disableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "DisableCardColumnOnHold", resourceType: "card_column_on_hold", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/on_hold.json",
            retryConfig: Metadata.retryConfig(for: "DisableCardColumnOnHold"),
            requestOptions: requestOptions
        )
    }

    /// Enable on-hold section in a column
    public func enableOnHold(bucketId: Int, columnId: Int, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "EnableCardColumnOnHold", resourceType: "card_column_on_hold", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "POST",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/on_hold.json",
            retryConfig: Metadata.retryConfig(for: "EnableCardColumnOnHold"),
            requestOptions: requestOptions
        )
    }

    /// Get a card column by ID
    public func get(columnId: Int, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "GetCardColumn", resourceType: "card_column", isMutation: false, resourceId: columnId),
            method: "GET",
            path: "/card_tables/columns/\(columnId).json",
            retryConfig: Metadata.retryConfig(for: "GetCardColumn"),
            requestOptions: requestOptions
        )
    }

    /// Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.
    public func move(cardTableId: Int, req: MoveCardColumnRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "MoveCardColumn", resourceType: "card_column", isMutation: true, resourceId: cardTableId),
            method: "POST",
            path: "/card_tables/\(cardTableId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveCardColumn"),
            requestOptions: requestOptions
        )
    }

    /// Set the color of a column
    public func setColor(bucketId: Int, columnId: Int, req: SetCardColumnColorRequest, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "SetCardColumnColor", resourceType: "card_column_color", isMutation: true, projectId: bucketId, resourceId: columnId),
            method: "PUT",
            path: "/buckets/\(bucketId)/card_tables/columns/\(columnId)/color.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetCardColumnColor"),
            requestOptions: requestOptions
        )
    }

    /// Subscribe to a card column (watch for changes)
    public func subscribeToColumn(columnId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "SubscribeToCardColumn", resourceType: "to_card_column", isMutation: true, resourceId: columnId),
            method: "POST",
            path: "/card_tables/lists/\(columnId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "SubscribeToCardColumn"),
            requestOptions: requestOptions
        )
    }

    /// Unsubscribe from a card column (stop watching for changes)
    public func unsubscribeFromColumn(columnId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "CardColumns", operation: "UnsubscribeFromCardColumn", resourceType: "from_card_column", isMutation: true, resourceId: columnId),
            method: "DELETE",
            path: "/card_tables/lists/\(columnId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "UnsubscribeFromCardColumn"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing column
    public func update(columnId: Int, req: UpdateCardColumnRequest, requestOptions: RequestOptions = .init()) async throws -> CardColumn {
        return try await request(
            OperationInfo(service: "CardColumns", operation: "UpdateCardColumn", resourceType: "card_column", isMutation: true, resourceId: columnId),
            method: "PUT",
            path: "/card_tables/columns/\(columnId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCardColumn"),
            requestOptions: requestOptions
        )
    }
}

extension CardColumnsService: CardColumnsServiceProtocol {}
