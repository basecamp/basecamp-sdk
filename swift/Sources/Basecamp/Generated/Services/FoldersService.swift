// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class FoldersService: BaseService, @unchecked Sendable {
    public func createFolder(req: CreateFolderRequest, requestOptions: RequestOptions = .init()) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "CreateFolder", resourceType: "folder", isMutation: true),
            method: "POST",
            path: "/stacks.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateFolder"),
            requestOptions: requestOptions
        )
    }

    public func deleteFolder(folderId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Folders", operation: "DeleteFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "DELETE",
            path: "/stacks/\(folderId)",
            retryConfig: Metadata.retryConfig(for: "DeleteFolder"),
            requestOptions: requestOptions
        )
    }

    public func getFolder(folderId: Int, requestOptions: RequestOptions = .init()) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "GetFolder", resourceType: "folder", isMutation: false, resourceId: folderId),
            method: "GET",
            path: "/stacks/\(folderId)",
            retryConfig: Metadata.retryConfig(for: "GetFolder"),
            requestOptions: requestOptions
        )
    }

    public func listFolders(requestOptions: RequestOptions = .init()) async throws -> [Folder] {
        return try await request(
            OperationInfo(service: "Folders", operation: "ListFolders", resourceType: "folder", isMutation: false),
            method: "GET",
            path: "/stacks.json",
            retryConfig: Metadata.retryConfig(for: "ListFolders"),
            requestOptions: requestOptions
        )
    }

    public func updateFolder(folderId: Int, req: UpdateFolderRequest, requestOptions: RequestOptions = .init()) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "UpdateFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "PUT",
            path: "/stacks/\(folderId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateFolder"),
            requestOptions: requestOptions
        )
    }
}
