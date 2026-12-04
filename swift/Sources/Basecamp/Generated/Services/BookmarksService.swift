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
}

extension BookmarksServiceProtocol {
    public func listMyBookmarks() async throws -> ListResult<Bookmark> {
        return try await listMyBookmarks(options: nil)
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
        if let page = options?.page {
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
}

extension BookmarksService: BookmarksServiceProtocol {}
