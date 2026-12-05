// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListMyBookmarksBookmarkOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListMyBookmarksPageBookmarkOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


public final class BookmarksService: BaseService, @unchecked Sendable {
    public func bookmarkReadable(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "BookmarkReadable", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/my/bookmarks/\(pathSegment(readableSgid))",
            retryConfig: Metadata.retryConfig(for: "BookmarkReadable"),
            requestOptions: requestOptions
        )
    }

    /// `BookmarkReadable` sent to a server-provided `BookmarkLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func bookmarkReadableByLink(_ link: BookmarkLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "BookmarkReadable", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: url,
            retryConfig: Metadata.retryConfig(for: "BookmarkReadable"),
            requestOptions: requestOptions
        )
    }

    public func createBookmark(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Bookmark {
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "CreateBookmark", resourceType: "bookmark", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "CreateBookmark"),
            requestOptions: requestOptions
        )
    }

    public func deleteBookmark(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "DeleteBookmark", resourceType: "bookmark", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "DeleteBookmark"),
            requestOptions: requestOptions
        )
    }

    /// `DeleteBookmark` sent to a server-provided `BookmarkLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func deleteBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "DeleteBookmark", resourceType: "bookmark", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "DeleteBookmark"),
            requestOptions: requestOptions
        )
    }

    public func getBookmark(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> BookmarkStatus {
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "GetBookmark", resourceType: "bookmark", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "GetBookmark"),
            requestOptions: requestOptions
        )
    }

    /// `GetBookmark` sent to a server-provided `BookmarkLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func getBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions = .init()) async throws -> BookmarkStatus {
        let url = try linkTarget(link)
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "GetBookmark", resourceType: "bookmark", isMutation: false),
            method: "GET",
            path: url,
            retryConfig: Metadata.retryConfig(for: "GetBookmark"),
            requestOptions: requestOptions
        )
    }

    public func listMyBookmarks(options: ListMyBookmarksBookmarkOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Bookmark> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Bookmarks", operation: "ListMyBookmarks", resourceType: "bookmark", isMutation: false),
            path: "/my/bookmarks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMyBookmarks"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listMyBookmarks` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Bookmark> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Bookmarks", operation: "ListMyBookmarks", resourceType: "bookmark", isMutation: false),
            path: "/my/bookmarks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyBookmarks"),
            requestOptions: requestOptions
        )
    }
}
