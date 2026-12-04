// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `FoldersService` surface as a protocol, for injecting a test double.
///
/// Depend on `any FoldersServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.folders` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol FoldersServiceProtocol: Sendable {
    func createFolder(req: CreateFolderRequest) async throws -> FolderWithProjects
    func deleteFolder(folderId: Int) async throws
    func getFolder(folderId: Int) async throws -> FolderWithProjects
    func listFolders() async throws -> [Folder]
    func updateFolder(folderId: Int, req: UpdateFolderRequest) async throws -> FolderWithProjects
}

extension FoldersServiceProtocol where Self: BasecampFake {
    public func createFolder(req: CreateFolderRequest) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "createFolder")
    }
    public func deleteFolder(folderId: Int) async throws {
        throw NotFakedError(service: "FoldersService", method: "deleteFolder")
    }
    public func getFolder(folderId: Int) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "getFolder")
    }
    public func listFolders() async throws -> [Folder] {
        throw NotFakedError(service: "FoldersService", method: "listFolders")
    }
    public func updateFolder(folderId: Int, req: UpdateFolderRequest) async throws -> FolderWithProjects {
        throw NotFakedError(service: "FoldersService", method: "updateFolder")
    }
}

public final class FoldersService: BaseService, @unchecked Sendable {
    public func createFolder(req: CreateFolderRequest) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "CreateFolder", resourceType: "folder", isMutation: true),
            method: "POST",
            path: "/stacks.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateFolder")
        )
    }

    public func deleteFolder(folderId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Folders", operation: "DeleteFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "DELETE",
            path: "/stacks/\(folderId)",
            retryConfig: Metadata.retryConfig(for: "DeleteFolder")
        )
    }

    public func getFolder(folderId: Int) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "GetFolder", resourceType: "folder", isMutation: false, resourceId: folderId),
            method: "GET",
            path: "/stacks/\(folderId)",
            retryConfig: Metadata.retryConfig(for: "GetFolder")
        )
    }

    public func listFolders() async throws -> [Folder] {
        return try await request(
            OperationInfo(service: "Folders", operation: "ListFolders", resourceType: "folder", isMutation: false),
            method: "GET",
            path: "/stacks.json",
            retryConfig: Metadata.retryConfig(for: "ListFolders")
        )
    }

    public func updateFolder(folderId: Int, req: UpdateFolderRequest) async throws -> FolderWithProjects {
        return try await request(
            OperationInfo(service: "Folders", operation: "UpdateFolder", resourceType: "folder", isMutation: true, resourceId: folderId),
            method: "PUT",
            path: "/stacks/\(folderId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateFolder")
        )
    }
}

extension FoldersService: FoldersServiceProtocol {}
