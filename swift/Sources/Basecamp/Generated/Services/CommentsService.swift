// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedBoost
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct ListCommentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageCommentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `CommentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CommentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.comments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CommentsServiceProtocol: Sendable {
    func create(recordingId: Int, req: CreateCommentRequest, requestOptions: RequestOptions) async throws -> Comment
    func get(commentId: Int, requestOptions: RequestOptions) async throws -> Comment
    func list(recordingId: Int, options: ListCommentOptions?, requestOptions: RequestOptions) async throws -> ListResult<Comment>
    func listPage(recordingId: Int, options: ListPageCommentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Comment>
    func update(commentId: Int, req: UpdateCommentRequest, requestOptions: RequestOptions) async throws -> Comment
}

extension CommentsServiceProtocol {
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateCommentRequest) async throws -> Comment {
        return try await create(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(commentId: Int) async throws -> Comment {
        return try await get(commentId: commentId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int) async throws -> ListResult<Comment> {
        return try await list(recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, options: ListCommentOptions?) async throws -> ListResult<Comment> {
        return try await list(recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, requestOptions: RequestOptions) async throws -> ListResult<Comment> {
        return try await list(recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageCommentOptions?) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, continuation: String?) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageCommentOptions?, continuation: String?) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, requestOptions: RequestOptions) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageCommentOptions?, requestOptions: RequestOptions) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Comment> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(commentId: Int, req: UpdateCommentRequest) async throws -> Comment {
        return try await update(commentId: commentId, req: req, requestOptions: .init())
    }
}

extension CommentsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(recordingId: Int, req: CreateCommentRequest, requestOptions: RequestOptions) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "create", requirement: "create(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(commentId: Int, requestOptions: RequestOptions) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "get", requirement: "get(commentId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(recordingId: Int, options: ListCommentOptions?, requestOptions: RequestOptions) async throws -> ListResult<Comment> {
        throw NotFakedError(service: "CommentsService", method: "list", requirement: "list(recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(recordingId: Int, options: ListPageCommentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Comment> {
        throw NotFakedError(service: "CommentsService", method: "listPage", requirement: "listPage(recordingId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(commentId: Int, req: UpdateCommentRequest, requestOptions: RequestOptions) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "update", requirement: "update(commentId:req:requestOptions:)")
    }
}

public final class CommentsService: BaseService, @unchecked Sendable {
    /// Create a new comment on a recording, optionally as a reply to another one
    public func create(recordingId: Int, req: CreateCommentRequest, requestOptions: RequestOptions = .init()) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "CreateComment", resourceType: "comment", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/comments.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateComment"),
            requestOptions: requestOptions
        )
    }

    /// Get a single comment by id
    public func get(commentId: Int, requestOptions: RequestOptions = .init()) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "GetComment", resourceType: "comment", isMutation: false, resourceId: commentId),
            method: "GET",
            path: "/comments/\(commentId).json",
            retryConfig: Metadata.retryConfig(for: "GetComment"),
            requestOptions: requestOptions
        )
    }

    /// List comments on a recording
    public func list(recordingId: Int, options: ListCommentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Comment> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Comments", operation: "ListComments", resourceType: "comment", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListComments"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(recordingId: Int, options: ListPageCommentOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Comment> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Comments", operation: "ListComments", resourceType: "comment", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListComments"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing comment
    public func update(commentId: Int, req: UpdateCommentRequest, requestOptions: RequestOptions = .init()) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "UpdateComment", resourceType: "comment", isMutation: true, resourceId: commentId),
            method: "PUT",
            path: "/comments/\(commentId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateComment"),
            requestOptions: requestOptions
        )
    }
}

extension CommentsService: CommentsServiceProtocol {}
