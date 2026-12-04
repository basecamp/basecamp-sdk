// @generated from OpenAPI spec — do not edit directly
import Foundation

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


/// The `BookmarksService` surface as a protocol, for injecting a test double.
///
/// Depend on `any BookmarksServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.bookmarks` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol BookmarksServiceProtocol: Sendable {
    func createBookmark(recordingId: Int) async throws -> Bookmark
    func deleteBookmark(recordingId: Int) async throws
    func getBookmark(recordingId: Int) async throws -> BookmarkStatus
    func listMyBookmarks(options: ListMyBookmarksBookmarkOptions?) async throws -> ListResult<Bookmark>
    func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, continuation: String?) async throws -> Page<Bookmark>
}

extension BookmarksServiceProtocol {
    public func listMyBookmarks() async throws -> ListResult<Bookmark> {
        return try await listMyBookmarks(options: nil)
    }
    public func listMyBookmarksPage() async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: nil)
    }
    public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: options, continuation: nil)
    }
    public func listMyBookmarksPage(continuation: String?) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: continuation)
    }
}

extension BookmarksServiceProtocol where Self: BasecampFake {
    public func createBookmark(recordingId: Int) async throws -> Bookmark {
        throw NotFakedError(service: "BookmarksService", method: "createBookmark")
    }
    public func deleteBookmark(recordingId: Int) async throws {
        throw NotFakedError(service: "BookmarksService", method: "deleteBookmark")
    }
    public func getBookmark(recordingId: Int) async throws -> BookmarkStatus {
        throw NotFakedError(service: "BookmarksService", method: "getBookmark")
    }
    public func listMyBookmarks(options: ListMyBookmarksBookmarkOptions?) async throws -> ListResult<Bookmark> {
        throw NotFakedError(service: "BookmarksService", method: "listMyBookmarks")
    }
    public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, continuation: String?) async throws -> Page<Bookmark> {
        throw NotFakedError(service: "BookmarksService", method: "listMyBookmarksPage")
    }
}

public final class BookmarksService: BaseService, @unchecked Sendable {
    public func createBookmark(recordingId: Int) async throws -> Bookmark {
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "CreateBookmark", resourceType: "bookmark", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "CreateBookmark")
        )
    }

    public func deleteBookmark(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "DeleteBookmark", resourceType: "bookmark", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "DeleteBookmark")
        )
    }

    public func getBookmark(recordingId: Int) async throws -> BookmarkStatus {
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "GetBookmark", resourceType: "bookmark", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "GetBookmark")
        )
    }

    public func listMyBookmarks(options: ListMyBookmarksBookmarkOptions? = nil) async throws -> ListResult<Bookmark> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Bookmarks", operation: "ListMyBookmarks", resourceType: "bookmark", isMutation: false),
            path: "/my/bookmarks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMyBookmarks")
        )
    }

    /// Reads one page of `listMyBookmarks` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions? = nil, continuation: String? = nil) async throws -> Page<Bookmark> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Bookmarks", operation: "ListMyBookmarks", resourceType: "bookmark", isMutation: false),
            path: "/my/bookmarks.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMyBookmarks")
        )
    }
}

extension BookmarksService: BookmarksServiceProtocol {}
