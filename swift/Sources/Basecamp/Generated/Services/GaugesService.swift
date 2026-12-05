// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListGaugeNeedlesGaugeOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListGaugeNeedlesPageGaugeOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListGaugesGaugeOptions: Sendable {
    /// Comma-separated list of project IDs. When provided, results are returned in the order specified instead of by risk level.
    public var bucketIds: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(bucketIds: String? = nil, page: Int? = nil, maxItems: Int? = nil) {
        self.bucketIds = bucketIds
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListGaugesPageGaugeOptions: Sendable {
    /// Comma-separated list of project IDs. When provided, results are returned in the order specified instead of by risk level.
    public var bucketIds: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(bucketIds: String? = nil, page: Int? = nil) {
        self.bucketIds = bucketIds
        self.page = page
    }
}


public final class GaugesService: BaseService, @unchecked Sendable {
    public func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest, requestOptions: RequestOptions = .init()) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "CreateGaugeNeedle", resourceType: "gauge_needle", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/gauge/needles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateGaugeNeedle"),
            requestOptions: requestOptions
        )
    }

    public func destroyGaugeNeedle(needleId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Gauges", operation: "DestroyGaugeNeedle", resourceType: "resource", isMutation: true, resourceId: needleId),
            method: "DELETE",
            path: "/gauge_needles/\(needleId)",
            retryConfig: Metadata.retryConfig(for: "DestroyGaugeNeedle"),
            requestOptions: requestOptions
        )
    }

    public func gaugeNeedle(needleId: Int, requestOptions: RequestOptions = .init()) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "GetGaugeNeedle", resourceType: "gauge_needle", isMutation: false, resourceId: needleId),
            method: "GET",
            path: "/gauge_needles/\(needleId)",
            retryConfig: Metadata.retryConfig(for: "GetGaugeNeedle"),
            requestOptions: requestOptions
        )
    }

    public func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<GaugeNeedle> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Gauges", operation: "ListGaugeNeedles", resourceType: "gauge_needle", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/gauge/needles.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListGaugeNeedles"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listGaugeNeedles` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<GaugeNeedle> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Gauges", operation: "ListGaugeNeedles", resourceType: "gauge_needle", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/gauge/needles.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListGaugeNeedles"),
            requestOptions: requestOptions
        )
    }

    public func listGauges(options: ListGaugesGaugeOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Gauge> {
        var queryItems: [URLQueryItem] = []
        if let bucketIds = options?.bucketIds {
            queryItems.append(URLQueryItem(name: "bucket_ids", value: bucketIds))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Gauges", operation: "ListGauges", resourceType: "gauge", isMutation: false),
            path: "/reports/gauges.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListGauges"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listGauges` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listGaugesPage(options: ListGaugesPageGaugeOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Gauge> {
        var queryItems: [URLQueryItem] = []
        if let bucketIds = options?.bucketIds {
            queryItems.append(URLQueryItem(name: "bucket_ids", value: bucketIds))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Gauges", operation: "ListGauges", resourceType: "gauge", isMutation: false),
            path: "/reports/gauges.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListGauges"),
            requestOptions: requestOptions
        )
    }

    public func toggleGauge(projectId: Int, req: ToggleGaugeRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Gauges", operation: "ToggleGauge", resourceType: "resource", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/gauge.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ToggleGauge"),
            requestOptions: requestOptions
        )
    }

    public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest, requestOptions: RequestOptions = .init()) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "UpdateGaugeNeedle", resourceType: "gauge_needle", isMutation: true, resourceId: needleId),
            method: "PUT",
            path: "/gauge_needles/\(needleId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateGaugeNeedle"),
            requestOptions: requestOptions
        )
    }
}
