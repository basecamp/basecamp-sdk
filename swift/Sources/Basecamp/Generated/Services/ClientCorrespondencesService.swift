// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListClientCorrespondenceOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageClientCorrespondenceOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}


public final class ClientCorrespondencesService: BaseService, @unchecked Sendable {
    public func get(correspondenceId: Int, requestOptions: RequestOptions = .init()) async throws -> ClientCorrespondence {
        return try await request(
            OperationInfo(service: "ClientCorrespondences", operation: "GetClientCorrespondence", resourceType: "client_correspondence", isMutation: false, resourceId: correspondenceId),
            method: "GET",
            path: "/client/correspondences/\(correspondenceId)",
            retryConfig: Metadata.retryConfig(for: "GetClientCorrespondence"),
            requestOptions: requestOptions
        )
    }

    public func list(bucketId: Int, options: ListClientCorrespondenceOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ClientCorrespondence> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "ClientCorrespondences", operation: "ListClientCorrespondences", resourceType: "client_correspondence", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/client/correspondences.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListClientCorrespondences"),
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
    public func listPage(bucketId: Int, options: ListPageClientCorrespondenceOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ClientCorrespondence> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "ClientCorrespondences", operation: "ListClientCorrespondences", resourceType: "client_correspondence", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/client/correspondences.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListClientCorrespondences"),
            requestOptions: requestOptions
        )
    }
}
