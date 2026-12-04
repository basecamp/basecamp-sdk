// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `ClientVisibilityService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ClientVisibilityServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.clientVisibility` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ClientVisibilityServiceProtocol: Sendable {
    func setVisibility(recordingId: Int, req: SetClientVisibilityRequest) async throws -> Recording
}

extension ClientVisibilityServiceProtocol where Self: BasecampFake {
    public func setVisibility(recordingId: Int, req: SetClientVisibilityRequest) async throws -> Recording {
        throw NotFakedError(service: "ClientVisibilityService", method: "setVisibility")
    }
}

public final class ClientVisibilityService: BaseService, @unchecked Sendable {
    public func setVisibility(recordingId: Int, req: SetClientVisibilityRequest) async throws -> Recording {
        return try await request(
            OperationInfo(service: "ClientVisibility", operation: "SetClientVisibility", resourceType: "client_visibility", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/client_visibility.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetClientVisibility")
        )
    }
}

extension ClientVisibilityService: ClientVisibilityServiceProtocol {}
