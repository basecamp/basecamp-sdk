// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

/// The `FoldersService` surface as a protocol, for injecting a test double.
///
/// Depend on `any FoldersServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.folders` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol FoldersServiceProtocol: Sendable {
    func createFolder(req: CreateFolderRequest, requestOptions: RequestOptions) async throws -> FolderWithProjects
    func deleteFolder(folderId: Int, requestOptions: RequestOptions) async throws
    func getFolder(folderId: Int, requestOptions: RequestOptions) async throws -> FolderWithProjects
    func listFolders(requestOptions: RequestOptions) async throws -> [Folder]
    func updateFolder(folderId: Int, req: UpdateFolderRequest, requestOptions: RequestOptions) async throws -> FolderWithProjects
}

extension FoldersServiceProtocol {
    @_alwaysEmitIntoClient public func createFolder(req: CreateFolderRequest) async throws -> FolderWithProjects {
        return try await createFolder(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteFolder(folderId: Int) async throws {
        try await deleteFolder(folderId: folderId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getFolder(folderId: Int) async throws -> FolderWithProjects {
        return try await getFolder(folderId: folderId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listFolders() async throws -> [Folder] {
        return try await listFolders(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateFolder(folderId: Int, req: UpdateFolderRequest) async throws -> FolderWithProjects {
        return try await updateFolder(folderId: folderId, req: req, requestOptions: .init())
    }
}

extension FoldersServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createFolder(req: CreateFolderRequest, requestOptions: RequestOptions) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "createFolder", requirement: "createFolder(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteFolder(folderId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "FoldersService", method: "deleteFolder", requirement: "deleteFolder(folderId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getFolder(folderId: Int, requestOptions: RequestOptions) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "getFolder", requirement: "getFolder(folderId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listFolders(requestOptions: RequestOptions) async throws -> [Folder] {
        throw NotFakedError(service: "FoldersService", method: "listFolders", requirement: "listFolders(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateFolder(folderId: Int, req: UpdateFolderRequest, requestOptions: RequestOptions) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "updateFolder", requirement: "updateFolder(folderId:req:requestOptions:)")
    }
}

public final class FoldersService: BaseService, @unchecked Sendable {
    /// Create a folder for the authenticated user and file the given projects into it.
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

    /// Delete a folder and unpin its projects from the home screen (returns 204 No Content).
    public func deleteFolder(folderId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Folders", operation: "DeleteFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "DELETE",
            path: "/stacks/\(folderId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteFolder"),
            requestOptions: requestOptions
        )
    }

    /// Get one folder, with the projects grouped inside it expanded under `projects`.
    public func getFolder(folderId: Int, requestOptions: RequestOptions = .init()) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "GetFolder", resourceType: "folder", isMutation: false, resourceId: folderId),
            method: "GET",
            path: "/stacks/\(folderId).json",
            retryConfig: Metadata.retryConfig(for: "GetFolder"),
            requestOptions: requestOptions
        )
    }

    /// List the authenticated user's folders in home-screen order.
    public func listFolders(requestOptions: RequestOptions = .init()) async throws -> [Folder] {
        return try await request(
            OperationInfo(service: "Folders", operation: "ListFolders", resourceType: "folder", isMutation: false),
            method: "GET",
            path: "/stacks.json",
            retryConfig: Metadata.retryConfig(for: "ListFolders"),
            requestOptions: requestOptions
        )
    }

    /// Rename a folder.
    public func updateFolder(folderId: Int, req: UpdateFolderRequest, requestOptions: RequestOptions = .init()) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "UpdateFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "PUT",
            path: "/stacks/\(folderId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateFolder"),
            requestOptions: requestOptions
        )
    }
}

extension FoldersService: FoldersServiceProtocol {}
