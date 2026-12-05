// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class UploadsService: BaseService, @unchecked Sendable {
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

    public func get(uploadId: Int, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "GetUpload", resourceType: "upload", isMutation: false, resourceId: uploadId),
            method: "GET",
            path: "/uploads/\(uploadId)",
            retryConfig: Metadata.retryConfig(for: "GetUpload"),
            requestOptions: requestOptions
        )
    }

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

    public func update(uploadId: Int, req: UpdateUploadRequest, requestOptions: RequestOptions = .init()) async throws -> Upload {
        return try await request(
            OperationInfo(service: "Uploads", operation: "UpdateUpload", resourceType: "upload", isMutation: true, resourceId: uploadId),
            method: "PUT",
            path: "/uploads/\(uploadId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateUpload"),
            requestOptions: requestOptions
        )
    }
}
