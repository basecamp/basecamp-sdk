// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// The `ClientVisibilityService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ClientVisibilityServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.clientVisibility` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ClientVisibilityServiceProtocol: Sendable {
    func setVisibility(recordingId: Int, req: SetClientVisibilityRequest, requestOptions: RequestOptions) async throws -> Recording
}

extension ClientVisibilityServiceProtocol {
    @_alwaysEmitIntoClient public func setVisibility(recordingId: Int, req: SetClientVisibilityRequest) async throws -> Recording {
        return try await setVisibility(recordingId: recordingId, req: req, requestOptions: .init())
    }
}

extension ClientVisibilityServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func setVisibility(recordingId: Int, req: SetClientVisibilityRequest, requestOptions: RequestOptions) async throws -> Recording {
        throw NotFakedError(service: "ClientVisibilityService", method: "setVisibility", requirement: "setVisibility(recordingId:req:requestOptions:)")
    }
}

public final class ClientVisibilityService: BaseService, @unchecked Sendable {
    /// Set client visibility for a recording
    public func setVisibility(recordingId: Int, req: SetClientVisibilityRequest, requestOptions: RequestOptions = .init()) async throws -> Recording {
        return try await request(
            OperationInfo(service: "ClientVisibility", operation: "SetClientVisibility", resourceType: "client_visibility", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/client_visibility.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SetClientVisibility"),
            requestOptions: requestOptions
        )
    }
}

extension ClientVisibilityService: ClientVisibilityServiceProtocol {}
