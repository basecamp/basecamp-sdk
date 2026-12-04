// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class CardStepsService: BaseService, @unchecked Sendable {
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

    public func get(stepId: Int, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "GetCardStep", resourceType: "card_step", isMutation: false, resourceId: stepId),
            method: "GET",
            path: "/card_tables/steps/\(stepId)",
            retryConfig: Metadata.retryConfig(for: "GetCardStep"),
            requestOptions: requestOptions
        )
    }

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

    public func update(stepId: Int, req: UpdateCardStepRequest, requestOptions: RequestOptions = .init()) async throws -> Subtask {
        return try await request(
            OperationInfo(service: "CardSteps", operation: "UpdateCardStep", resourceType: "card_step", isMutation: true, resourceId: stepId),
            method: "PUT",
            path: "/card_tables/steps/\(stepId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCardStep"),
            requestOptions: requestOptions
        )
    }
}
