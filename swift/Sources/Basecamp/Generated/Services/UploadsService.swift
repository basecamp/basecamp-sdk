// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct ListVersionsUploadOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListUploadOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageUploadOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `UploadsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any UploadsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.uploads` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol UploadsServiceProtocol: Sendable {
    func create(vaultId: Int, req: CreateUploadRequest, requestOptions: RequestOptions) async throws -> Upload
    func createVersion(uploadId: Int, req: CreateUploadVersionRequest, requestOptions: RequestOptions) async throws -> Upload
    func get(uploadId: Int, requestOptions: RequestOptions) async throws -> Upload
    func listVersions(uploadId: Int, options: ListVersionsUploadOptions?, requestOptions: RequestOptions) async throws -> ListResult<UploadVersion>
    func listVersionsPage(uploadId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<UploadVersion>
    func list(vaultId: Int, options: ListUploadOptions?, requestOptions: RequestOptions) async throws -> ListResult<Upload>
    func listPage(vaultId: Int, options: ListPageUploadOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Upload>
    func update(uploadId: Int, req: UpdateUploadRequest, requestOptions: RequestOptions) async throws -> Upload
}

extension UploadsServiceProtocol {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateUploadRequest) async throws -> Upload {
        return try await create(vaultId: vaultId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createVersion(uploadId: Int, req: CreateUploadVersionRequest) async throws -> Upload {
        return try await createVersion(uploadId: uploadId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(uploadId: Int) async throws -> Upload {
        return try await get(uploadId: uploadId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(uploadId: Int) async throws -> ListResult<UploadVersion> {
        return try await listVersions(uploadId: uploadId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(uploadId: Int, options: ListVersionsUploadOptions?) async throws -> ListResult<UploadVersion> {
        return try await listVersions(uploadId: uploadId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(uploadId: Int, requestOptions: RequestOptions) async throws -> ListResult<UploadVersion> {
        return try await listVersions(uploadId: uploadId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listVersionsPage(uploadId: Int) async throws -> Page<UploadVersion> {
        return try await listVersionsPage(uploadId: uploadId, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(uploadId: Int, continuation: String?) async throws -> Page<UploadVersion> {
        return try await listVersionsPage(uploadId: uploadId, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(uploadId: Int, requestOptions: RequestOptions) async throws -> Page<UploadVersion> {
        return try await listVersionsPage(uploadId: uploadId, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int) async throws -> ListResult<Upload> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListUploadOptions?) async throws -> ListResult<Upload> {
        return try await list(vaultId: vaultId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, requestOptions: RequestOptions) async throws -> ListResult<Upload> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageUploadOptions?) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageUploadOptions?, continuation: String?) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, requestOptions: RequestOptions) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageUploadOptions?, requestOptions: RequestOptions) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Upload> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(uploadId: Int, req: UpdateUploadRequest) async throws -> Upload {
        return try await update(uploadId: uploadId, req: req, requestOptions: .init())
    }
}

extension UploadsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateUploadRequest, requestOptions: RequestOptions) async throws -> Upload {
        throw NotFakedError(service: "UploadsService", method: "create", requirement: "create(vaultId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createVersion(uploadId: Int, req: CreateUploadVersionRequest, requestOptions: RequestOptions) async throws -> Upload {
        throw NotFakedError(service: "UploadsService", method: "createVersion", requirement: "createVersion(uploadId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(uploadId: Int, requestOptions: RequestOptions) async throws -> Upload {
        throw NotFakedError(service: "UploadsService", method: "get", requirement: "get(uploadId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listVersions(uploadId: Int, options: ListVersionsUploadOptions?, requestOptions: RequestOptions) async throws -> ListResult<UploadVersion> {
        throw NotFakedError(service: "UploadsService", method: "listVersions", requirement: "listVersions(uploadId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listVersionsPage(uploadId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<UploadVersion> {
        throw NotFakedError(service: "UploadsService", method: "listVersionsPage", requirement: "listVersionsPage(uploadId:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListUploadOptions?, requestOptions: RequestOptions) async throws -> ListResult<Upload> {
        throw NotFakedError(service: "UploadsService", method: "list", requirement: "list(vaultId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageUploadOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Upload> {
        throw NotFakedError(service: "UploadsService", method: "listPage", requirement: "listPage(vaultId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(uploadId: Int, req: UpdateUploadRequest, requestOptions: RequestOptions) async throws -> Upload {
        throw NotFakedError(service: "UploadsService", method: "update", requirement: "update(uploadId:req:requestOptions:)")
    }
}

public final class UploadsService: BaseService, @unchecked Sendable {
    /// Create a new upload in a vault
    public func create(vaultId: Int, req: CreateUploadRequest, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "CreateUpload", resourceType: "upload", isMutation: true, resourceId: vaultId),
            method: "POST",
            path: "/vaults/\(vaultId)/uploads.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateUpload"),
            requestOptions: requestOptions
        )
    }

    /// Replace an upload's file with a new version
    public func createVersion(uploadId: Int, req: CreateUploadVersionRequest, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "CreateUploadVersion", resourceType: "upload_version", isMutation: true, resourceId: uploadId),
            method: "POST",
            path: "/uploads/\(uploadId)/versions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateUploadVersion"),
            requestOptions: requestOptions
        )
    }

    /// Get a single upload by id
    public func get(uploadId: Int, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "GetUpload", resourceType: "upload", isMutation: false, resourceId: uploadId),
            method: "GET",
            path: "/uploads/\(uploadId).json",
            retryConfig: Metadata.retryConfig(for: "GetUpload"),
            requestOptions: requestOptions
        )
    }

    /// List versions of an upload
    public func listVersions(uploadId: Int, options: ListVersionsUploadOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<UploadVersion> {
        return try await requestPaginated(
            OperationInfo(service: "Uploads", operation: "ListUploadVersions", resourceType: "upload_version", isMutation: false, resourceId: uploadId),
            path: "/uploads/\(uploadId)/versions.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListUploadVersions"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listVersions` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listVersionsPage(uploadId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<UploadVersion> {
        return try await requestPage(
            OperationInfo(service: "Uploads", operation: "ListUploadVersions", resourceType: "upload_version", isMutation: false, resourceId: uploadId),
            path: "/uploads/\(uploadId)/versions.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListUploadVersions"),
            requestOptions: requestOptions
        )
    }

    /// List uploads in a vault
    public func list(vaultId: Int, options: ListUploadOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Upload> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Uploads", operation: "ListUploads", resourceType: "upload", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListUploads"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(vaultId: Int, options: ListPageUploadOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Upload> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Uploads", operation: "ListUploads", resourceType: "upload", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListUploads"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing upload
    public func update(uploadId: Int, req: UpdateUploadRequest, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "UpdateUpload", resourceType: "upload", isMutation: true, resourceId: uploadId),
            method: "PUT",
            path: "/uploads/\(uploadId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateUpload"),
            requestOptions: requestOptions
        )
    }
}

extension UploadsService: UploadsServiceProtocol {}
