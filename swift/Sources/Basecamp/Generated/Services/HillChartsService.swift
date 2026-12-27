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


/// The `HillChartsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any HillChartsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.hillCharts` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol HillChartsServiceProtocol: Sendable {
    func createVersion(todosetId: Int, req: CreateHillChartVersionRequest, requestOptions: RequestOptions) async throws -> HillChartVersion
    func get(todosetId: Int, requestOptions: RequestOptions) async throws -> HillChart
    func getVersion(todosetId: Int, versionId: Int, requestOptions: RequestOptions) async throws -> HillChartVersion
    func listVersions(todosetId: Int, options: ListVersionsHillChartOptions?, requestOptions: RequestOptions) async throws -> ListResult<HillChartVersion>
    func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<HillChartVersion>
    func updateSettings(todosetId: Int, req: UpdateHillChartSettingsRequest, requestOptions: RequestOptions) async throws -> HillChart
}

extension HillChartsServiceProtocol {
    @_alwaysEmitIntoClient public func createVersion(todosetId: Int, req: CreateHillChartVersionRequest) async throws -> HillChartVersion {
        return try await createVersion(todosetId: todosetId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(todosetId: Int) async throws -> HillChart {
        return try await get(todosetId: todosetId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getVersion(todosetId: Int, versionId: Int) async throws -> HillChartVersion {
        return try await getVersion(todosetId: todosetId, versionId: versionId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(todosetId: Int) async throws -> ListResult<HillChartVersion> {
        return try await listVersions(todosetId: todosetId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(todosetId: Int, options: ListVersionsHillChartOptions?) async throws -> ListResult<HillChartVersion> {
        return try await listVersions(todosetId: todosetId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersions(todosetId: Int, requestOptions: RequestOptions) async throws -> ListResult<HillChartVersion> {
        return try await listVersions(todosetId: todosetId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions?) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, continuation: String?) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions?, continuation: String?) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, requestOptions: RequestOptions) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions?, requestOptions: RequestOptions) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<HillChartVersion> {
        return try await listVersionsPage(todosetId: todosetId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func updateSettings(todosetId: Int, req: UpdateHillChartSettingsRequest) async throws -> HillChart {
        return try await updateSettings(todosetId: todosetId, req: req, requestOptions: .init())
    }
}

extension HillChartsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createVersion(todosetId: Int, req: CreateHillChartVersionRequest, requestOptions: RequestOptions) async throws -> HillChartVersion {
        throw NotFakedError(service: "HillChartsService", method: "createVersion", requirement: "createVersion(todosetId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(todosetId: Int, requestOptions: RequestOptions) async throws -> HillChart {
        throw NotFakedError(service: "HillChartsService", method: "get", requirement: "get(todosetId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getVersion(todosetId: Int, versionId: Int, requestOptions: RequestOptions) async throws -> HillChartVersion {
        throw NotFakedError(service: "HillChartsService", method: "getVersion", requirement: "getVersion(todosetId:versionId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listVersions(todosetId: Int, options: ListVersionsHillChartOptions?, requestOptions: RequestOptions) async throws -> ListResult<HillChartVersion> {
        throw NotFakedError(service: "HillChartsService", method: "listVersions", requirement: "listVersions(todosetId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listVersionsPage(todosetId: Int, options: ListVersionsPageHillChartOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<HillChartVersion> {
        throw NotFakedError(service: "HillChartsService", method: "listVersionsPage", requirement: "listVersionsPage(todosetId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateSettings(todosetId: Int, req: UpdateHillChartSettingsRequest, requestOptions: RequestOptions) async throws -> HillChart {
        throw NotFakedError(service: "HillChartsService", method: "updateSettings", requirement: "updateSettings(todosetId:req:requestOptions:)")
    }
}

public final class HillChartsService: BaseService, @unchecked Sendable {
    /// Post a progress update on a todoset's hill chart.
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

    /// Get the hill chart for a todoset
    public func get(todosetId: Int, requestOptions: RequestOptions = .init()) async throws -> HillChart {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "GetHillChart", resourceType: "hill_chart", isMutation: false, resourceId: todosetId),
            method: "GET",
            path: "/todosets/\(todosetId)/hill.json",
            retryConfig: Metadata.retryConfig(for: "GetHillChart"),
            requestOptions: requestOptions
        )
    }

    /// Get one progress update from a todoset's hill chart
    public func getVersion(todosetId: Int, versionId: Int, requestOptions: RequestOptions = .init()) async throws -> HillChartVersion {
        return try await request(
            OperationInfo(service: "HillCharts", operation: "GetHillChartVersion", resourceType: "hill_chart_version", isMutation: false, resourceId: versionId),
            method: "GET",
            path: "/todosets/\(todosetId)/hills/versions/\(versionId).json",
            retryConfig: Metadata.retryConfig(for: "GetHillChartVersion"),
            requestOptions: requestOptions
        )
    }

    /// List the progress updates on a todoset's hill chart, newest first.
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

    /// Track or untrack todolists on a hill chart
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

extension HillChartsService: HillChartsServiceProtocol {}
