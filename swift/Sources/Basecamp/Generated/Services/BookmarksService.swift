// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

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
    func bookmarkReadable(readableSgid: String, requestOptions: RequestOptions) async throws
    func bookmarkReadableByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws
    func createBookmark(recordingId: Int, requestOptions: RequestOptions) async throws -> Bookmark
    func deleteBookmark(recordingId: Int, requestOptions: RequestOptions) async throws
    func deleteBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws
    func getBookmark(recordingId: Int, requestOptions: RequestOptions) async throws -> BookmarkStatus
    func getBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws -> BookmarkStatus
    func listMyBookmarks(options: ListMyBookmarksBookmarkOptions?, requestOptions: RequestOptions) async throws -> ListResult<Bookmark>
    func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Bookmark>
}

extension BookmarksServiceProtocol {
    @_alwaysEmitIntoClient public func bookmarkReadable(readableSgid: String) async throws {
        try await bookmarkReadable(readableSgid: readableSgid, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bookmarkReadableByLink(_ link: BookmarkLink) async throws {
        try await bookmarkReadableByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createBookmark(recordingId: Int) async throws -> Bookmark {
        return try await createBookmark(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteBookmark(recordingId: Int) async throws {
        try await deleteBookmark(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteBookmarkByLink(_ link: BookmarkLink) async throws {
        try await deleteBookmarkByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getBookmark(recordingId: Int) async throws -> BookmarkStatus {
        return try await getBookmark(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getBookmarkByLink(_ link: BookmarkLink) async throws -> BookmarkStatus {
        return try await getBookmarkByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarks() async throws -> ListResult<Bookmark> {
        return try await listMyBookmarks(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarks(options: ListMyBookmarksBookmarkOptions?) async throws -> ListResult<Bookmark> {
        return try await listMyBookmarks(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarks(requestOptions: RequestOptions) async throws -> ListResult<Bookmark> {
        return try await listMyBookmarks(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage() async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(continuation: String?) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, continuation: String?) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(requestOptions: RequestOptions) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, requestOptions: RequestOptions) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Bookmark> {
        return try await listMyBookmarksPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension BookmarksServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func bookmarkReadable(readableSgid: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BookmarksService", method: "bookmarkReadable", requirement: "bookmarkReadable(readableSgid:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func bookmarkReadableByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BookmarksService", method: "bookmarkReadableByLink", requirement: "bookmarkReadableByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createBookmark(recordingId: Int, requestOptions: RequestOptions) async throws -> Bookmark {
        throw NotFakedError(service: "BookmarksService", method: "createBookmark", requirement: "createBookmark(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteBookmark(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BookmarksService", method: "deleteBookmark", requirement: "deleteBookmark(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BookmarksService", method: "deleteBookmarkByLink", requirement: "deleteBookmarkByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getBookmark(recordingId: Int, requestOptions: RequestOptions) async throws -> BookmarkStatus {
        throw NotFakedError(service: "BookmarksService", method: "getBookmark", requirement: "getBookmark(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getBookmarkByLink(_ link: BookmarkLink, requestOptions: RequestOptions) async throws -> BookmarkStatus {
        throw NotFakedError(service: "BookmarksService", method: "getBookmarkByLink", requirement: "getBookmarkByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyBookmarks(options: ListMyBookmarksBookmarkOptions?, requestOptions: RequestOptions) async throws -> ListResult<Bookmark> {
        throw NotFakedError(service: "BookmarksService", method: "listMyBookmarks", requirement: "listMyBookmarks(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listMyBookmarksPage(options: ListMyBookmarksPageBookmarkOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Bookmark> {
        throw NotFakedError(service: "BookmarksService", method: "listMyBookmarksPage", requirement: "listMyBookmarksPage(options:continuation:requestOptions:)")
    }
}

public final class BookmarksService: BaseService, @unchecked Sendable {
    /// Bookmark a readable (a recording or a project) for the current user, by its `readable_sgid`.
    public func bookmarkReadable(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Bookmarks", operation: "BookmarkReadable", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/my/bookmarks/\(pathSegment(readableSgid)).json",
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

    /// Bookmark a recording for the current user.
    public func createBookmark(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Bookmark {
        return try await request(
            OperationInfo(service: "Bookmarks", operation: "CreateBookmark", resourceType: "bookmark", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/bookmark.json",
            retryConfig: Metadata.retryConfig(for: "CreateBookmark"),
            requestOptions: requestOptions
        )
    }

    /// Remove the current user's bookmark from a recording (returns 204 No Content).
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

    /// Report whether the current user has bookmarked the recording.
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

    /// List the current user's bookmarks, most recently bookmarked first (paginated).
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

extension BookmarksService: BookmarksServiceProtocol {}
