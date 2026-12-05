// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListVersionsHillChartOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListVersionsPageHillChartOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


public final class HillChartsService: BaseService, @unchecked Sendable {
    public func createVersion(todosetId: Int, req: CreateHillChartVersionRequest, requestOptions: RequestOptions = .init()) async throws -> HillChartVersion {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "CreateHillChartVersion", resourceType: "hill_chart_version", isMutation: true, resourceId: todosetId),
            method: "POST",
            path: "/todosets/\(todosetId)/hills/versions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateHillChartVersion"),
            requestOptions: requestOptions
        )
    }

    public func get(todosetId: Int, requestOptions: RequestOptions = .init()) async throws -> HillChart {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "GetHillChart", resourceType: "hill_chart", isMutation: false, resourceId: todosetId),
            method: "GET",
            path: "/todosets/\(todosetId)/hill.json",
            retryConfig: Metadata.retryConfig(for: "GetHillChart"),
            requestOptions: requestOptions
        )
    }

    public func getVersion(todosetId: Int, versionId: Int, requestOptions: RequestOptions = .init()) async throws -> HillChartVersion {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "GetHillChartVersion", resourceType: "hill_chart_version", isMutation: false, resourceId: versionId),
            method: "GET",
            path: "/todosets/\(todosetId)/hills/versions/\(versionId)",
            retryConfig: Metadata.retryConfig(for: "GetHillChartVersion"),
            requestOptions: requestOptions
        )
    }

    public func listVersions(todosetId: Int, options: ListVersionsHillChartOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<HillChartVersion> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "HillCharts", operation: "ListHillChartVersions", resourceType: "hill_chart_version", isMutation: false, resourceId: todosetId),
            path: "/todosets/\(todosetId)/hills/versions.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListHillChartVersions"),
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
    public func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<HillChartVersion> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "HillCharts", operation: "ListHillChartVersions", resourceType: "hill_chart_version", isMutation: false, resourceId: todosetId),
            path: "/todosets/\(todosetId)/hills/versions.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListHillChartVersions"),
            requestOptions: requestOptions
        )
    }

    public func updateSettings(todosetId: Int, req: UpdateHillChartSettingsRequest, requestOptions: RequestOptions = .init()) async throws -> HillChart {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "UpdateHillChartSettings", resourceType: "hill_chart", isMutation: true, resourceId: todosetId),
            method: "PUT",
            path: "/todosets/\(todosetId)/hills/settings.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateHillChartSettings"),
            requestOptions: requestOptions
        )
    }
}
