// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListCommentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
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
    func create(recordingId: Int, req: CreateCommentRequest) async throws -> Comment
    func get(commentId: Int) async throws -> Comment
    func list(recordingId: Int, options: ListCommentOptions?) async throws -> ListResult<Comment>
    func update(commentId: Int, req: UpdateCommentRequest) async throws -> Comment
}

extension CommentsServiceProtocol {
    public func list(recordingId: Int) async throws -> ListResult<Comment> {
        return try await list(recordingId: recordingId, options: nil)
    }
}

extension CommentsServiceProtocol where Self: BasecampFake {
    public func create(recordingId: Int, req: CreateCommentRequest) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "create")
    }
    public func get(commentId: Int) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "get")
    }
    public func list(recordingId: Int, options: ListCommentOptions?) async throws -> ListResult<Comment> {
        throw NotFakedError(service: "CommentsService", method: "list")
    }
    public func update(commentId: Int, req: UpdateCommentRequest) async throws -> Comment {
        throw NotFakedError(service: "CommentsService", method: "update")
    }
}

public final class CommentsService: BaseService, @unchecked Sendable {
    public func create(recordingId: Int, req: CreateCommentRequest) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "CreateComment", resourceType: "comment", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/comments.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateComment")
        )
    }

    public func get(commentId: Int) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "GetComment", resourceType: "comment", isMutation: false, resourceId: commentId),
            method: "GET",
            path: "/comments/\(commentId)",
            retryConfig: Metadata.retryConfig(for: "GetComment")
        )
    }

    public func list(recordingId: Int, options: ListCommentOptions? = nil) async throws -> ListResult<Comment> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Comments", operation: "ListComments", resourceType: "comment", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListComments")
        )
    }

    public func update(commentId: Int, req: UpdateCommentRequest) async throws -> Comment {
        return try await request(
            OperationInfo(service: "Comments", operation: "UpdateComment", resourceType: "comment", isMutation: true, resourceId: commentId),
            method: "PUT",
            path: "/comments/\(commentId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateComment")
        )
    }
}

extension CommentsService: CommentsServiceProtocol {}
