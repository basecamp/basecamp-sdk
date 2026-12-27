// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTimelineEvent
import BasecampSharedTodoBucket

public struct ProjectTimelineTimelineOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ProjectTimelinePageTimelineOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `TimelineService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TimelineServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.timeline` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TimelineServiceProtocol: Sendable {
    func projectTimeline(projectId: Int, options: ProjectTimelineTimelineOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent>
    func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent>
}

extension TimelineServiceProtocol {
    @_alwaysEmitIntoClient public func projectTimeline(projectId: Int) async throws -> ListResult<TimelineEvent> {
        return try await projectTimeline(projectId: projectId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimeline(projectId: Int, options: ProjectTimelineTimelineOptions?) async throws -> ListResult<TimelineEvent> {
        return try await projectTimeline(projectId: projectId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimeline(projectId: Int, requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent> {
        return try await projectTimeline(projectId: projectId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions?) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, continuation: String?) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions?, continuation: String?) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        return try await projectTimelinePage(projectId: projectId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension TimelineServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func projectTimeline(projectId: Int, options: ProjectTimelineTimelineOptions?, requestOptions: RequestOptions) async throws -> ListResult<TimelineEvent> {
        throw NotFakedError(service: "TimelineService", method: "projectTimeline", requirement: "projectTimeline(projectId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<TimelineEvent> {
        throw NotFakedError(service: "TimelineService", method: "projectTimelinePage", requirement: "projectTimelinePage(projectId:options:continuation:requestOptions:)")
    }
}

public final class TimelineService: BaseService, @unchecked Sendable {
    /// Get project timeline
    public func projectTimeline(projectId: Int, options: ProjectTimelineTimelineOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Timeline", operation: "GetProjectTimeline", resourceType: "project_timeline", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/timeline.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetProjectTimeline"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `projectTimeline` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func projectTimelinePage(projectId: Int, options: ProjectTimelinePageTimelineOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<TimelineEvent> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Timeline", operation: "GetProjectTimeline", resourceType: "project_timeline", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/timeline.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetProjectTimeline"),
            requestOptions: requestOptions
        )
    }
}

extension TimelineService: TimelineServiceProtocol {}
