// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedCardTable
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket
import BasecampSharedWormhole

/// The `CardTablesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardTablesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cardTables` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardTablesServiceProtocol: Sendable {
    func get(cardTableId: Int, requestOptions: RequestOptions) async throws -> CardTable
}

extension CardTablesServiceProtocol {
    @_alwaysEmitIntoClient public func get(cardTableId: Int) async throws -> CardTable {
        return try await get(cardTableId: cardTableId, requestOptions: .init())
    }
}

extension CardTablesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(cardTableId: Int, requestOptions: RequestOptions) async throws -> CardTable {
        throw NotFakedError(service: "CardTablesService", method: "get", requirement: "get(cardTableId:requestOptions:)")
    }
}

public final class CardTablesService: BaseService, @unchecked Sendable {
    /// Get a card table by ID
    public func get(cardTableId: Int, requestOptions: RequestOptions = .init()) async throws -> CardTable {
        return try await request(
            OperationInfo(service: "CardTables", operation: "GetCardTable", resourceType: "card_table", isMutation: false, resourceId: cardTableId),
            method: "GET",
            path: "/card_tables/\(cardTableId).json",
            retryConfig: Metadata.retryConfig(for: "GetCardTable"),
            requestOptions: requestOptions
        )
    }
}

extension CardTablesService: CardTablesServiceProtocol {}
