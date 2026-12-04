// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `CardStepsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardStepsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cardSteps` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardStepsServiceProtocol: Sendable {
    func create(cardId: Int, req: CreateCardStepRequest) async throws -> Subtask
    func get(stepId: Int) async throws -> Subtask
    func reposition(cardId: Int, req: RepositionCardStepRequest) async throws
    func setCompletion(stepId: Int, req: SetCardStepCompletionRequest) async throws -> Subtask
    func update(stepId: Int, req: UpdateCardStepRequest) async throws -> Subtask
}

extension CardStepsServiceProtocol where Self: BasecampFake {
    public func create(cardId: Int, req: CreateCardStepRequest) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "create")
    }
    public func get(stepId: Int) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "get")
    }
    public func reposition(cardId: Int, req: RepositionCardStepRequest) async throws {
        throw NotFakedError(service: "CardStepsService", method: "reposition")
    }
    public func setCompletion(stepId: Int, req: SetCardStepCompletionRequest) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "setCompletion")
    }
    public func update(stepId: Int, req: UpdateCardStepRequest) async throws -> Subtask {
        throw NotFakedError(service: "CardStepsService", method: "update")
    }
}

public final class CardStepsService: BaseService, @unchecked Sendable {
    public func create(cardId: Int, req: CreateCardStepRequest) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "CreateCardStep", resourceType: "card_step", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/steps.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCardStep")
        )
    }

    public func get(stepId: Int) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "GetCardStep", resourceType: "card_step", isMutation: false, resourceId: stepId),
            method: "GET",
            path: "/card_tables/steps/\(stepId)",
            retryConfig: Metadata.retryConfig(for: "GetCardStep")
        )
    }

    public func reposition(cardId: Int, req: RepositionCardStepRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "CardSteps", operation: "RepositionCardStep", resourceType: "card_step", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/positions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "RepositionCardStep")
        )
    }

    public func setCompletion(stepId: Int, req: SetCardStepCompletionRequest) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "SetCardStepCompletion", resourceType: "card_step_completion", isMutation: true, resourceId: stepId),
            method: "PUT",
            path: "/card_tables/steps/\(stepId)/completions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetCardStepCompletion")
        )
    }

    public func update(stepId: Int, req: UpdateCardStepRequest) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "UpdateCardStep", resourceType: "card_step", isMutation: true, resourceId: stepId),
            method: "PUT",
            path: "/card_tables/steps/\(stepId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCardStep")
        )
    }
}

extension CardStepsService: CardStepsServiceProtocol {}
