// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// The `CloudFilesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CloudFilesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cloudFiles` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CloudFilesServiceProtocol: Sendable {
    func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile
    func cloudFile(cloudFileId: Int, requestOptions: RequestOptions) async throws -> CloudFile
    func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile
}

extension CloudFilesServiceProtocol {
    public func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest) async throws -> CloudFile {
        return try await createCloudFile(bucketId: bucketId, vaultId: vaultId, req: req, requestOptions: .init())
    }
    public func cloudFile(cloudFileId: Int) async throws -> CloudFile {
        return try await cloudFile(cloudFileId: cloudFileId, requestOptions: .init())
    }
    public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest) async throws -> CloudFile {
        return try await updateCloudFile(cloudFileId: cloudFileId, req: req, requestOptions: .init())
    }
}

extension CloudFilesServiceProtocol where Self: BasecampFake {
    public func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "createCloudFile", requirement: "createCloudFile(bucketId:vaultId:req:requestOptions:)")
    }
    public func cloudFile(cloudFileId: Int, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "cloudFile", requirement: "cloudFile(cloudFileId:requestOptions:)")
    }
    public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "updateCloudFile", requirement: "updateCloudFile(cloudFileId:req:requestOptions:)")
    }
}

public final class CloudFilesService: BaseService, @unchecked Sendable {
    public func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "CreateCloudFile", resourceType: "cloud_file", isMutation: true, projectId: bucketId, resourceId: vaultId),
            method: "POST",
            path: "/buckets/\(bucketId)/vaults/\(vaultId)/cloud_files.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCloudFile"),
            requestOptions: requestOptions
        )
    }

    public func cloudFile(cloudFileId: Int, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "GetCloudFile", resourceType: "cloud_file", isMutation: false, resourceId: cloudFileId),
            method: "GET",
            path: "/cloud_files/\(cloudFileId).json",
            retryConfig: Metadata.retryConfig(for: "GetCloudFile"),
            requestOptions: requestOptions
        )
    }

    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `title` as `""`, `description` as `""`.
    public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        // Explicit clears (SPEC §18): an unset `title`, `description`
        // is sent cleared, never left off the wire.
        var body = req
        if body.title == nil { body.title = "" }
        if body.description == nil { body.description = "" }
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "UpdateCloudFile", resourceType: "cloud_file", isMutation: true, resourceId: cloudFileId),
            method: "PUT",
            path: "/cloud_files/\(cloudFileId).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "UpdateCloudFile"),
            requestOptions: requestOptions
        )
    }
}

extension CloudFilesService: CloudFilesServiceProtocol {}
