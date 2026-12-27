// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct ListMyDraftsDraftOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListMyDraftsPageDraftOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `DraftsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any DraftsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.drafts` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol DraftsServiceProtocol: Sendable {
    func listMyDrafts(options: ListMyDraftsDraftOptions?, requestOptions: RequestOptions) async throws -> ListResult<Draft>
    func listMyDraftsPage(options: ListMyDraftsPageDraftOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Draft>
}

extension DraftsServiceProtocol {
    @_alwaysEmitIntoClient public func listMyDrafts() async throws -> ListResult<Draft> {
        return try await listMyDrafts(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDrafts(options: ListMyDraftsDraftOptions?) async throws -> ListResult<Draft> {
        return try await listMyDrafts(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDrafts(requestOptions: RequestOptions) async throws -> ListResult<Draft> {
        return try await listMyDrafts(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage() async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(options: ListMyDraftsPageDraftOptions?) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(continuation: String?) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(options: ListMyDraftsPageDraftOptions?, continuation: String?) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(requestOptions: RequestOptions) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(options: ListMyDraftsPageDraftOptions?, requestOptions: RequestOptions) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Draft> {
        return try await listMyDraftsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension DraftsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func listMyDrafts(options: ListMyDraftsDraftOptions?, requestOptions: RequestOptions) async throws -> ListResult<Draft> {
        throw NotFakedError(service: "DraftsService", method: "listMyDrafts", requirement: "listMyDrafts(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyDraftsPage(options: ListMyDraftsPageDraftOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Draft> {
        throw NotFakedError(service: "DraftsService", method: "listMyDraftsPage", requirement: "listMyDraftsPage(options:continuation:requestOptions:)")
    }
}

public final class DraftsService: BaseService, @unchecked Sendable {
    /// List the current user's drafts across their active projects, most recently updated first (paginated, capped at 250 like /my/assignments).
    public func listMyDrafts(options: ListMyDraftsDraftOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Draft> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Drafts", operation: "ListMyDrafts", resourceType: "my_draft", isMutation: false),
            path: "/my/drafts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMyDrafts"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyDrafts` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyDraftsPage(options: ListMyDraftsPageDraftOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Draft> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Drafts", operation: "ListMyDrafts", resourceType: "my_draft", isMutation: false),
            path: "/my/drafts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyDrafts"),
            requestOptions: requestOptions
        )
    }
}

extension DraftsService: DraftsServiceProtocol {}
