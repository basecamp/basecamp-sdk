// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct SearchSearchOptions: Sendable {
    /// Recording types to include. Use `key` values from the metadata endpoint's `recording_search_types`. Available since Basecamp 5.
    public var typeNames: [String]?
    /// Project IDs to filter by. Available since Basecamp 5.
    public var bucketIds: [Int]?
    /// Creator person IDs to filter by. Available since Basecamp 5.
    public var creatorIds: [Int]?
    /// Filter attachments by type. Use `key` values from the metadata endpoint's `file_search_types`.
    public var fileType: String?
    /// Set to true to exclude chat results.
    public var excludeChat: Bool?
    /// last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
    public var since: String?
    /// With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in full). The `since` presets match when a recording was last updated; `custom` matches when it was created, between `from` and `to`. If `from` or `to` is missing or unreadable, the search covers all time (BC3 #14236).
    public var from: String?
    /// With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in full). Reversed dates are swapped, and dates after today are treated as today.
    public var to: String?
    /// best_match|recency
    public var sort: String?
    /// Deprecated: prefer type_names[].
    public var type: String?
    /// Deprecated: prefer bucket_ids[].
    public var bucketId: Int?
    /// Deprecated: prefer creator_ids[].
    public var creatorId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        typeNames: [String]? = nil,
        bucketIds: [Int]? = nil,
        creatorIds: [Int]? = nil,
        fileType: String? = nil,
        excludeChat: Bool? = nil,
        since: String? = nil,
        from: String? = nil,
        to: String? = nil,
        sort: String? = nil,
        type: String? = nil,
        bucketId: Int? = nil,
        creatorId: Int? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.typeNames = typeNames
        self.bucketIds = bucketIds
        self.creatorIds = creatorIds
        self.fileType = fileType
        self.excludeChat = excludeChat
        self.since = since
        self.from = from
        self.to = to
        self.sort = sort
        self.type = type
        self.bucketId = bucketId
        self.creatorId = creatorId
        self.page = page
        self.maxItems = maxItems
    }
}

public struct SearchPageSearchOptions: Sendable {
    /// Recording types to include. Use `key` values from the metadata endpoint's `recording_search_types`. Available since Basecamp 5.
    public var typeNames: [String]?
    /// Project IDs to filter by. Available since Basecamp 5.
    public var bucketIds: [Int]?
    /// Creator person IDs to filter by. Available since Basecamp 5.
    public var creatorIds: [Int]?
    /// Filter attachments by type. Use `key` values from the metadata endpoint's `file_search_types`.
    public var fileType: String?
    /// Set to true to exclude chat results.
    public var excludeChat: Bool?
    /// last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
    public var since: String?
    /// With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in full). The `since` presets match when a recording was last updated; `custom` matches when it was created, between `from` and `to`. If `from` or `to` is missing or unreadable, the search covers all time (BC3 #14236).
    public var from: String?
    /// With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in full). Reversed dates are swapped, and dates after today are treated as today.
    public var to: String?
    /// best_match|recency
    public var sort: String?
    /// Deprecated: prefer type_names[].
    public var type: String?
    /// Deprecated: prefer bucket_ids[].
    public var bucketId: Int?
    /// Deprecated: prefer creator_ids[].
    public var creatorId: Int?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        typeNames: [String]? = nil,
        bucketIds: [Int]? = nil,
        creatorIds: [Int]? = nil,
        fileType: String? = nil,
        excludeChat: Bool? = nil,
        since: String? = nil,
        from: String? = nil,
        to: String? = nil,
        sort: String? = nil,
        type: String? = nil,
        bucketId: Int? = nil,
        creatorId: Int? = nil,
        page: Int? = nil
    ) {
        self.typeNames = typeNames
        self.bucketIds = bucketIds
        self.creatorIds = creatorIds
        self.fileType = fileType
        self.excludeChat = excludeChat
        self.since = since
        self.from = from
        self.to = to
        self.sort = sort
        self.type = type
        self.bucketId = bucketId
        self.creatorId = creatorId
        self.page = page
    }
}


/// The `SearchService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SearchServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.search` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SearchServiceProtocol: Sendable {
    func metadata(requestOptions: RequestOptions) async throws -> SearchMetadata
    func search(q: String, options: SearchSearchOptions?, requestOptions: RequestOptions) async throws -> ListResult<SearchResult>
    func searchPage(q: String?, options: SearchPageSearchOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult>
}

extension SearchServiceProtocol {
    @_alwaysEmitIntoClient public func metadata() async throws -> SearchMetadata {
        return try await metadata(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func search(q: String) async throws -> ListResult<SearchResult> {
        return try await search(q: q, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func search(q: String, options: SearchSearchOptions?) async throws -> ListResult<SearchResult> {
        return try await search(q: q, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func search(q: String, requestOptions: RequestOptions) async throws -> ListResult<SearchResult> {
        return try await search(q: q, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage() async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(options: SearchPageSearchOptions?) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, options: SearchPageSearchOptions?) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(continuation: String?) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, continuation: String?) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(options: SearchPageSearchOptions?, continuation: String?) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, options: SearchPageSearchOptions?, continuation: String?) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func searchPage(requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(options: SearchPageSearchOptions?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, options: SearchPageSearchOptions?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: q, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func searchPage(options: SearchPageSearchOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        return try await searchPage(q: nil, options: options, continuation: continuation, requestOptions: requestOptions)
    }
}

extension SearchServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func metadata(requestOptions: RequestOptions) async throws -> SearchMetadata {
        throw NotFakedError(service: "SearchService", method: "metadata", requirement: "metadata(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func search(q: String, options: SearchSearchOptions?, requestOptions: RequestOptions) async throws -> ListResult<SearchResult> {
        throw NotFakedError(service: "SearchService", method: "search", requirement: "search(q:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func searchPage(q: String?, options: SearchPageSearchOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<SearchResult> {
        throw NotFakedError(service: "SearchService", method: "searchPage", requirement: "searchPage(q:options:continuation:requestOptions:)")
    }
}

public final class SearchService: BaseService, @unchecked Sendable {
    /// Get search metadata (available filter options)
    public func metadata(requestOptions: RequestOptions = .init()) async throws -> SearchMetadata {
        return try await request(
            OperationInfo(service: "Search", operation: "GetSearchMetadata", resourceType: "search_metadata", isMutation: false),
            method: "GET",
            path: "/searches/metadata.json",
            retryConfig: Metadata.retryConfig(for: "GetSearchMetadata"),
            requestOptions: requestOptions
        )
    }

    /// Search for content across the account
    public func search(q: String, options: SearchSearchOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<SearchResult> {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "q", value: q))
        if let typeNames = options?.typeNames {
            for item in typeNames {
                queryItems.append(URLQueryItem(name: "type_names[]", value: item))
            }
        }
        if let bucketIds = options?.bucketIds {
            for item in bucketIds {
                queryItems.append(URLQueryItem(name: "bucket_ids[]", value: String(item)))
            }
        }
        if let creatorIds = options?.creatorIds {
            for item in creatorIds {
                queryItems.append(URLQueryItem(name: "creator_ids[]", value: String(item)))
            }
        }
        if let fileType = options?.fileType {
            queryItems.append(URLQueryItem(name: "file_type", value: fileType))
        }
        if let excludeChat = options?.excludeChat {
            queryItems.append(URLQueryItem(name: "exclude_chat", value: String(excludeChat)))
        }
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let type = options?.type {
            queryItems.append(URLQueryItem(name: "type", value: type))
        }
        if let bucketId = options?.bucketId {
            queryItems.append(URLQueryItem(name: "bucket_id", value: String(bucketId)))
        }
        if let creatorId = options?.creatorId {
            queryItems.append(URLQueryItem(name: "creator_id", value: String(creatorId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Search", operation: "Search", resourceType: "resource", isMutation: false),
            path: "/search.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "Search"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `search` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    /// `q` may be nil when a continuation is given: it carries the
    /// query. Nil with no continuation throws a usage error before any request.
    public func searchPage(q: String? = nil, options: SearchPageSearchOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<SearchResult> {
        var queryItems: [URLQueryItem] = []
        if let q {
            queryItems.append(URLQueryItem(name: "q", value: q))
        } else if continuation?.isEmpty ?? true {
            throw BasecampError.usage(message: "q is required unless a continuation is given", hint: nil)
        }
        if let typeNames = options?.typeNames {
            for item in typeNames {
                queryItems.append(URLQueryItem(name: "type_names[]", value: item))
            }
        }
        if let bucketIds = options?.bucketIds {
            for item in bucketIds {
                queryItems.append(URLQueryItem(name: "bucket_ids[]", value: String(item)))
            }
        }
        if let creatorIds = options?.creatorIds {
            for item in creatorIds {
                queryItems.append(URLQueryItem(name: "creator_ids[]", value: String(item)))
            }
        }
        if let fileType = options?.fileType {
            queryItems.append(URLQueryItem(name: "file_type", value: fileType))
        }
        if let excludeChat = options?.excludeChat {
            queryItems.append(URLQueryItem(name: "exclude_chat", value: String(excludeChat)))
        }
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let from = options?.from {
            queryItems.append(URLQueryItem(name: "from", value: from))
        }
        if let to = options?.to {
            queryItems.append(URLQueryItem(name: "to", value: to))
        }
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let type = options?.type {
            queryItems.append(URLQueryItem(name: "type", value: type))
        }
        if let bucketId = options?.bucketId {
            queryItems.append(URLQueryItem(name: "bucket_id", value: String(bucketId)))
        }
        if let creatorId = options?.creatorId {
            queryItems.append(URLQueryItem(name: "creator_id", value: String(creatorId)))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Search", operation: "Search", resourceType: "resource", isMutation: false),
            path: "/search.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "Search"),
            requestOptions: requestOptions
        )
    }
}

extension SearchService: SearchServiceProtocol {}
