// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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
            path: "/cloud_files/\(cloudFileId)",
            retryConfig: Metadata.retryConfig(for: "GetCloudFile"),
            requestOptions: requestOptions
        )
    }

    public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "UpdateCloudFile", resourceType: "cloud_file", isMutation: true, resourceId: cloudFileId),
            method: "PUT",
            path: "/cloud_files/\(cloudFileId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCloudFile"),
            requestOptions: requestOptions
        )
    }
}
