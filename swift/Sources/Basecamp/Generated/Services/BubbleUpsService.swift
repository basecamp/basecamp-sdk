// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `BubbleUpsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any BubbleUpsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.bubbleUps` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol BubbleUpsServiceProtocol: Sendable {
    func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest) async throws
    func deleteBubbleUp(recordingId: Int) async throws
}

extension BubbleUpsServiceProtocol where Self: BasecampFake {
    public func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "createBubbleUp")
    }
    public func deleteBubbleUp(recordingId: Int) async throws {
        throw NotFakedError(service: "BubbleUpsService", method: "deleteBubbleUp")
    }
}

public final class BubbleUpsService: BaseService, @unchecked Sendable {
    public func createBubbleUp(recordingId: Int, req: CreateBubbleUpRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "CreateBubbleUp", resourceType: "bubble_up", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/bubble_up.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateBubbleUp")
        )
    }

    public func deleteBubbleUp(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "BubbleUps", operation: "DeleteBubbleUp", resourceType: "bubble_up", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/bubble_up.json",
            retryConfig: Metadata.retryConfig(for: "DeleteBubbleUp")
        )
    }
}

extension BubbleUpsService: BubbleUpsServiceProtocol {}
