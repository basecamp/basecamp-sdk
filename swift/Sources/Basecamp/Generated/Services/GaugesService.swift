// @generated from OpenAPI spec — do not edit directly
import Foundation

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


/// The `GaugesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any GaugesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.gauges` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol GaugesServiceProtocol: Sendable {
    func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest) async throws -> GaugeNeedle
    func destroyGaugeNeedle(needleId: Int) async throws
    func gaugeNeedle(needleId: Int) async throws -> GaugeNeedle
    func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions?) async throws -> ListResult<GaugeNeedle>
    func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, continuation: String?) async throws -> Page<GaugeNeedle>
    func listGauges(options: ListGaugesGaugeOptions?) async throws -> ListResult<Gauge>
    func listGaugesPage(options: ListGaugesPageGaugeOptions?, continuation: String?) async throws -> Page<Gauge>
    func toggleGauge(projectId: Int, req: ToggleGaugeRequest) async throws
    func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest) async throws -> GaugeNeedle
}

extension GaugesServiceProtocol {
    public func listGaugeNeedles(projectId: Int) async throws -> ListResult<GaugeNeedle> {
        return try await listGaugeNeedles(projectId: projectId, options: nil)
    }
    public func listGaugeNeedlesPage(projectId: Int) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: nil)
    }
    public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: options, continuation: nil)
    }
    public func listGaugeNeedlesPage(projectId: Int, continuation: String?) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: continuation)
    }
    public func listGauges() async throws -> ListResult<Gauge> {
        return try await listGauges(options: nil)
    }
    public func listGaugesPage() async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: nil)
    }
    public func listGaugesPage(options: ListGaugesPageGaugeOptions?) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: options, continuation: nil)
    }
    public func listGaugesPage(continuation: String?) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: continuation)
    }
}

extension GaugesServiceProtocol where Self: BasecampFake {
    public func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "createGaugeNeedle")
    }
    public func destroyGaugeNeedle(needleId: Int) async throws {
        throw NotFakedError(service: "GaugesService", method: "destroyGaugeNeedle")
    }
    public func gaugeNeedle(needleId: Int) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "gaugeNeedle")
    }
    public func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions?) async throws -> ListResult<GaugeNeedle> {
        throw NotFakedError(service: "GaugesService", method: "listGaugeNeedles")
    }
    public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, continuation: String?) async throws -> Page<GaugeNeedle> {
        throw NotFakedError(service: "GaugesService", method: "listGaugeNeedlesPage")
    }
    public func listGauges(options: ListGaugesGaugeOptions?) async throws -> ListResult<Gauge> {
        throw NotFakedError(service: "GaugesService", method: "listGauges")
    }
    public func listGaugesPage(options: ListGaugesPageGaugeOptions?, continuation: String?) async throws -> Page<Gauge> {
        throw NotFakedError(service: "GaugesService", method: "listGaugesPage")
    }
    public func toggleGauge(projectId: Int, req: ToggleGaugeRequest) async throws {
        throw NotFakedError(service: "GaugesService", method: "toggleGauge")
    }
    public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "updateGaugeNeedle")
    }
}

public final class GaugesService: BaseService, @unchecked Sendable {
    public func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "CreateGaugeNeedle", resourceType: "gauge_needle", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/gauge/needles.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateGaugeNeedle")
        )
    }

    public func destroyGaugeNeedle(needleId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Gauges", operation: "DestroyGaugeNeedle", resourceType: "resource", isMutation: true, resourceId: needleId),
            method: "DELETE",
            path: "/gauge_needles/\(needleId)",
            retryConfig: Metadata.retryConfig(for: "DestroyGaugeNeedle")
        )
    }

    public func gaugeNeedle(needleId: Int) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "GetGaugeNeedle", resourceType: "gauge_needle", isMutation: false, resourceId: needleId),
            method: "GET",
            path: "/gauge_needles/\(needleId)",
            retryConfig: Metadata.retryConfig(for: "GetGaugeNeedle")
        )
    }

    public func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions? = nil) async throws -> ListResult<GaugeNeedle> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Gauges", operation: "ListGaugeNeedles", resourceType: "gauge_needle", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/gauge/needles.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListGaugeNeedles")
        )
    }

    /// Reads one page of `listGaugeNeedles` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions? = nil, continuation: String? = nil) async throws -> Page<GaugeNeedle> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Gauges", operation: "ListGaugeNeedles", resourceType: "gauge_needle", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/gauge/needles.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListGaugeNeedles")
        )
    }

    public func listGauges(options: ListGaugesGaugeOptions? = nil) async throws -> ListResult<Gauge> {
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
            retryConfig: Metadata.retryConfig(for: "ListGauges")
        )
    }

    /// Reads one page of `listGauges` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listGaugesPage(options: ListGaugesPageGaugeOptions? = nil, continuation: String? = nil) async throws -> Page<Gauge> {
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
            retryConfig: Metadata.retryConfig(for: "ListGauges")
        )
    }

    public func toggleGauge(projectId: Int, req: ToggleGaugeRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Gauges", operation: "ToggleGauge", resourceType: "resource", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/gauge.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ToggleGauge")
        )
    }

    public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "UpdateGaugeNeedle", resourceType: "gauge_needle", isMutation: true, resourceId: needleId),
            method: "PUT",
            path: "/gauge_needles/\(needleId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateGaugeNeedle")
        )
    }
}

extension GaugesService: GaugesServiceProtocol {}
