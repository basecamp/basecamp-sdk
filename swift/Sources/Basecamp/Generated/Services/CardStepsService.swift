// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedSubtask
import BasecampSharedTodoBucket

/// The `CardStepsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardStepsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cardSteps` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardStepsServiceProtocol: Sendable {
    func create(cardId: Int, req: CreateCardStepRequest, requestOptions: RequestOptions) async throws -> Subtask
    func get(stepId: Int, requestOptions: RequestOptions) async throws -> Subtask
    func reposition(cardId: Int, req: RepositionCardStepRequest, requestOptions: RequestOptions) async throws
    func setCompletion(stepId: Int, req: SetCardStepCompletionRequest, requestOptions: RequestOptions) async throws -> Subtask
    func update(stepId: Int, req: UpdateCardStepRequest, requestOptions: RequestOptions) async throws -> Subtask
}

extension CardStepsServiceProtocol {
    @_alwaysEmitIntoClient public func create(cardId: Int, req: CreateCardStepRequest) async throws -> Subtask {
        return try await create(cardId: cardId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(stepId: Int) async throws -> Subtask {
        return try await get(stepId: stepId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reposition(cardId: Int, req: RepositionCardStepRequest) async throws {
        try await reposition(cardId: cardId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func setCompletion(stepId: Int, req: SetCardStepCompletionRequest) async throws -> Subtask {
        return try await setCompletion(stepId: stepId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(stepId: Int, req: UpdateCardStepRequest) async throws -> Subtask {
        return try await update(stepId: stepId, req: req, requestOptions: .init())
    }
}

extension CardStepsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(cardId: Int, req: CreateCardStepRequest, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "create", requirement: "create(cardId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(stepId: Int, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "get", requirement: "get(stepId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reposition(cardId: Int, req: RepositionCardStepRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CardStepsService", method: "reposition", requirement: "reposition(cardId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func setCompletion(stepId: Int, req: SetCardStepCompletionRequest, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "setCompletion", requirement: "setCompletion(stepId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(stepId: Int, req: UpdateCardStepRequest, requestOptions: RequestOptions) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "update", requirement: "update(stepId:req:requestOptions:)")
    }
}

public final class CardStepsService: BaseService, @unchecked Sendable {
    /// Create a step on a card
    public func create(cardId: Int, req: CreateCardStepRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "CreateCardStep", resourceType: "card_step", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/steps.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCardStep"),
            requestOptions: requestOptions
        )
    }

    /// Get a step by ID
    public func get(stepId: Int, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "GetCardStep", resourceType: "card_step", isMutation: false, resourceId: stepId),
            method: "GET",
            path: "/card_tables/steps/\(stepId).json",
            retryConfig: Metadata.retryConfig(for: "GetCardStep"),
            requestOptions: requestOptions
        )
    }

    /// Reposition a step within a card
    public func reposition(cardId: Int, req: RepositionCardStepRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "CardSteps", operation: "RepositionCardStep", resourceType: "card_step", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/positions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionCardStep"),
            requestOptions: requestOptions
        )
    }

    /// Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
    public func setCompletion(stepId: Int, req: SetCardStepCompletionRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "SetCardStepCompletion", resourceType: "card_step_completion", isMutation: true, resourceId: stepId),
            method: "PUT",
            path: "/card_tables/steps/\(stepId)/completions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetCardStepCompletion"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing step
    public func update(stepId: Int, req: UpdateCardStepRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "UpdateCardStep", resourceType: "card_step", isMutation: true, resourceId: stepId),
            method: "PUT",
            path: "/card_tables/steps/\(stepId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCardStep"),
            requestOptions: requestOptions
        )
    }
}

extension CardStepsService: CardStepsServiceProtocol {}
