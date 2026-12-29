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

public struct ListCloudFilesCloudFileOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListCloudFilesPageCloudFileOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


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
    func listCloudFiles(vaultId: Int, options: ListCloudFilesCloudFileOptions?, requestOptions: RequestOptions) async throws -> ListResult<CloudFile>
    func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CloudFile>
    func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile
}

extension CloudFilesServiceProtocol {
    @_alwaysEmitIntoClient public func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest) async throws -> CloudFile {
        return try await createCloudFile(bucketId: bucketId, vaultId: vaultId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func cloudFile(cloudFileId: Int) async throws -> CloudFile {
        return try await cloudFile(cloudFileId: cloudFileId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFiles(vaultId: Int) async throws -> ListResult<CloudFile> {
        return try await listCloudFiles(vaultId: vaultId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFiles(vaultId: Int, options: ListCloudFilesCloudFileOptions?) async throws -> ListResult<CloudFile> {
        return try await listCloudFiles(vaultId: vaultId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFiles(vaultId: Int, requestOptions: RequestOptions) async throws -> ListResult<CloudFile> {
        return try await listCloudFiles(vaultId: vaultId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions?) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, continuation: String?) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions?, continuation: String?) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, requestOptions: RequestOptions) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions?, requestOptions: RequestOptions) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CloudFile> {
        return try await listCloudFilesPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest) async throws -> CloudFile {
        return try await updateCloudFile(cloudFileId: cloudFileId, req: req, requestOptions: .init())
    }
}

extension CloudFilesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createCloudFile(bucketId: Int, vaultId: Int, req: CreateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "createCloudFile", requirement: "createCloudFile(bucketId:vaultId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func cloudFile(cloudFileId: Int, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "cloudFile", requirement: "cloudFile(cloudFileId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listCloudFiles(vaultId: Int, options: ListCloudFilesCloudFileOptions?, requestOptions: RequestOptions) async throws -> ListResult<CloudFile> {
        throw NotFakedError(service: "CloudFilesService", method: "listCloudFiles", requirement: "listCloudFiles(vaultId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CloudFile> {
        throw NotFakedError(service: "CloudFilesService", method: "listCloudFilesPage", requirement: "listCloudFilesPage(vaultId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions) async throws -> CloudFile {
        throw NotFakedError(service: "CloudFilesService", method: "updateCloudFile", requirement: "updateCloudFile(cloudFileId:req:requestOptions:)")
    }
}

public final class CloudFilesService: BaseService, @unchecked Sendable {
    /// Create a new cloud file in a vault.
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

    /// Get a single cloud file by id
    public func cloudFile(cloudFileId: Int, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "GetCloudFile", resourceType: "cloud_file", isMutation: false, resourceId: cloudFileId),
            method: "GET",
            path: "/cloud_files/\(cloudFileId).json",
            retryConfig: Metadata.retryConfig(for: "GetCloudFile"),
            requestOptions: requestOptions
        )
    }

    /// List cloud files in a vault
    public func listCloudFiles(vaultId: Int, options: ListCloudFilesCloudFileOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<CloudFile> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "CloudFiles", operation: "ListCloudFiles", resourceType: "cloud_file", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/cloud_files.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCloudFiles"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listCloudFiles` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listCloudFilesPage(vaultId: Int, options: ListCloudFilesPageCloudFileOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<CloudFile> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "CloudFiles", operation: "ListCloudFiles", resourceType: "cloud_file", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/cloud_files.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCloudFiles"),
            requestOptions: requestOptions
        )
    }

    /// Update a cloud file.
    public func updateCloudFile(cloudFileId: Int, req: UpdateCloudFileRequest, requestOptions: RequestOptions = .init()) async throws -> CloudFile {
        return try await request(
            OperationInfo(service: "CloudFiles", operation: "UpdateCloudFile", resourceType: "cloud_file", isMutation: true, resourceId: cloudFileId),
            method: "PUT",
            path: "/cloud_files/\(cloudFileId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCloudFile"),
            requestOptions: requestOptions
        )
    }
}

extension CloudFilesService: CloudFilesServiceProtocol {}
