// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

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
    func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest, requestOptions: RequestOptions) async throws -> GaugeNeedle
    func destroyGaugeNeedle(needleId: Int, requestOptions: RequestOptions) async throws
    func gaugeNeedle(needleId: Int, requestOptions: RequestOptions) async throws -> GaugeNeedle
    func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions?, requestOptions: RequestOptions) async throws -> ListResult<GaugeNeedle>
    func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GaugeNeedle>
    func listGauges(options: ListGaugesGaugeOptions?, requestOptions: RequestOptions) async throws -> ListResult<Gauge>
    func listGaugesPage(options: ListGaugesPageGaugeOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Gauge>
    func toggleGauge(projectId: Int, req: ToggleGaugeRequest, requestOptions: RequestOptions) async throws
    func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest, requestOptions: RequestOptions) async throws -> GaugeNeedle
}

extension GaugesServiceProtocol {
    @_alwaysEmitIntoClient public func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest) async throws -> GaugeNeedle {
        return try await createGaugeNeedle(projectId: projectId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func destroyGaugeNeedle(needleId: Int) async throws {
        try await destroyGaugeNeedle(needleId: needleId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func gaugeNeedle(needleId: Int) async throws -> GaugeNeedle {
        return try await gaugeNeedle(needleId: needleId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedles(projectId: Int) async throws -> ListResult<GaugeNeedle> {
        return try await listGaugeNeedles(projectId: projectId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions?) async throws -> ListResult<GaugeNeedle> {
        return try await listGaugeNeedles(projectId: projectId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedles(projectId: Int, requestOptions: RequestOptions) async throws -> ListResult<GaugeNeedle> {
        return try await listGaugeNeedles(projectId: projectId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, continuation: String?) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, continuation: String?) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, requestOptions: RequestOptions) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, requestOptions: RequestOptions) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GaugeNeedle> {
        return try await listGaugeNeedlesPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGauges() async throws -> ListResult<Gauge> {
        return try await listGauges(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGauges(options: ListGaugesGaugeOptions?) async throws -> ListResult<Gauge> {
        return try await listGauges(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGauges(requestOptions: RequestOptions) async throws -> ListResult<Gauge> {
        return try await listGauges(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugesPage() async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugesPage(options: ListGaugesPageGaugeOptions?) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugesPage(continuation: String?) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugesPage(options: ListGaugesPageGaugeOptions?, continuation: String?) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGaugesPage(requestOptions: RequestOptions) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugesPage(options: ListGaugesPageGaugeOptions?, requestOptions: RequestOptions) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGaugesPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Gauge> {
        return try await listGaugesPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func toggleGauge(projectId: Int, req: ToggleGaugeRequest) async throws {
        try await toggleGauge(projectId: projectId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest) async throws -> GaugeNeedle {
        return try await updateGaugeNeedle(needleId: needleId, req: req, requestOptions: .init())
    }
}

extension GaugesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createGaugeNeedle(projectId: Int, req: CreateGaugeNeedleRequest, requestOptions: RequestOptions) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "createGaugeNeedle", requirement: "createGaugeNeedle(projectId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func destroyGaugeNeedle(needleId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "GaugesService", method: "destroyGaugeNeedle", requirement: "destroyGaugeNeedle(needleId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func gaugeNeedle(needleId: Int, requestOptions: RequestOptions) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "gaugeNeedle", requirement: "gaugeNeedle(needleId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGaugeNeedles(projectId: Int, options: ListGaugeNeedlesGaugeOptions?, requestOptions: RequestOptions) async throws -> ListResult<GaugeNeedle> {
        throw NotFakedError(service: "GaugesService", method: "listGaugeNeedles", requirement: "listGaugeNeedles(projectId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGaugeNeedlesPage(projectId: Int, options: ListGaugeNeedlesPageGaugeOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GaugeNeedle> {
        throw NotFakedError(service: "GaugesService", method: "listGaugeNeedlesPage", requirement: "listGaugeNeedlesPage(projectId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGauges(options: ListGaugesGaugeOptions?, requestOptions: RequestOptions) async throws -> ListResult<Gauge> {
        throw NotFakedError(service: "GaugesService", method: "listGauges", requirement: "listGauges(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGaugesPage(options: ListGaugesPageGaugeOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Gauge> {
        throw NotFakedError(service: "GaugesService", method: "listGaugesPage", requirement: "listGaugesPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func toggleGauge(projectId: Int, req: ToggleGaugeRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "GaugesService", method: "toggleGauge", requirement: "toggleGauge(projectId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest, requestOptions: RequestOptions) async throws -> GaugeNeedle {
        throw NotFakedError(service: "GaugesService", method: "updateGaugeNeedle", requirement: "updateGaugeNeedle(needleId:req:requestOptions:)")
    }
}

public final class GaugesService: BaseService, @unchecked Sendable {
    /// Create a gauge needle (progress update) for a project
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

    /// Destroy a gauge needle
    public func destroyGaugeNeedle(needleId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Gauges", operation: "DestroyGaugeNeedle", resourceType: "resource", isMutation: true, resourceId: needleId),
            method: "DELETE",
            path: "/gauge_needles/\(needleId).json",
            retryConfig: Metadata.retryConfig(for: "DestroyGaugeNeedle"),
            requestOptions: requestOptions
        )
    }

    /// Get a gauge needle by ID
    public func gaugeNeedle(needleId: Int, requestOptions: RequestOptions = .init()) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "GetGaugeNeedle", resourceType: "gauge_needle", isMutation: false, resourceId: needleId),
            method: "GET",
            path: "/gauge_needles/\(needleId).json",
            retryConfig: Metadata.retryConfig(for: "GetGaugeNeedle"),
            requestOptions: requestOptions
        )
    }

    /// List gauge needles for a project, ordered newest first.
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

    /// List gauges across all projects the authenticated user has access to.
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

    /// Enable or disable the gauge for a project. Only project admins can toggle gauges.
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

    /// Update a gauge needle's description. Position and color are immutable.
    public func updateGaugeNeedle(needleId: Int, req: UpdateGaugeNeedleRequest, requestOptions: RequestOptions = .init()) async throws -> GaugeNeedle {
        return try await request(
            OperationInfo(service: "Gauges", operation: "UpdateGaugeNeedle", resourceType: "gauge_needle", isMutation: true, resourceId: needleId),
            method: "PUT",
            path: "/gauge_needles/\(needleId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateGaugeNeedle"),
            requestOptions: requestOptions
        )
    }
}

extension GaugesService: GaugesServiceProtocol {}
