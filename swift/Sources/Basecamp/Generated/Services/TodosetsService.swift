// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

/// The `TodosetsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TodosetsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.todosets` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TodosetsServiceProtocol: Sendable {
    func get(todosetId: Int, requestOptions: RequestOptions) async throws -> Todoset
}

extension TodosetsServiceProtocol {
    @_alwaysEmitIntoClient public func get(todosetId: Int) async throws -> Todoset {
        return try await get(todosetId: todosetId, requestOptions: .init())
    }
}

extension TodosetsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(todosetId: Int, requestOptions: RequestOptions) async throws -> Todoset {
        throw NotFakedError(service: "TodosetsService", method: "get", requirement: "get(todosetId:requestOptions:)")
    }
}

public final class TodosetsService: BaseService, @unchecked Sendable {
    /// Get a todoset (container for todolists in a project)
    public func get(todosetId: Int, requestOptions: RequestOptions = .init()) async throws -> Todoset {
        return try await request(
            OperationInfo(service: "Todosets", operation: "GetTodoset", resourceType: "todoset", isMutation: false, resourceId: todosetId),
            method: "GET",
            path: "/todosets/\(todosetId).json",
            retryConfig: Metadata.retryConfig(for: "GetTodoset"),
            requestOptions: requestOptions
        )
    }
}

extension TodosetsService: TodosetsServiceProtocol {}
