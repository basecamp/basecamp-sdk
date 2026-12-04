// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListClientReplyOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}


/// The `ClientRepliesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ClientRepliesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.clientReplies` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ClientRepliesServiceProtocol: Sendable {
    func get(bucketId: Int, recordingId: Int, replyId: Int) async throws -> ClientReply
    func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions?) async throws -> ListResult<ClientReply>
}

extension ClientRepliesServiceProtocol {
    public func list(bucketId: Int, recordingId: Int) async throws -> ListResult<ClientReply> {
        return try await list(bucketId: bucketId, recordingId: recordingId, options: nil)
    }
}

extension ClientRepliesServiceProtocol where Self: BasecampFake {
    public func get(bucketId: Int, recordingId: Int, replyId: Int) async throws -> ClientReply {
        throw NotFakedError(service: "ClientRepliesService", method: "get")
    }
    public func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions?) async throws -> ListResult<ClientReply> {
        throw NotFakedError(service: "ClientRepliesService", method: "list")
    }
}

public final class ClientRepliesService: BaseService, @unchecked Sendable {
    public func get(bucketId: Int, recordingId: Int, replyId: Int) async throws -> ClientReply {
        return try await request(
            OperationInfo(service: "ClientReplies", operation: "GetClientReply", resourceType: "client_reply", isMutation: false, projectId: bucketId, resourceId: replyId),
            method: "GET",
            path: "/buckets/\(bucketId)/client/recordings/\(recordingId)/replies/\(replyId)",
            retryConfig: Metadata.retryConfig(for: "GetClientReply")
        )
    }

    public func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions? = nil) async throws -> ListResult<ClientReply> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "ClientReplies", operation: "ListClientReplies", resourceType: "client_reply", isMutation: false, projectId: bucketId, resourceId: recordingId),
            path: "/buckets/\(bucketId)/client/recordings/\(recordingId)/replies.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListClientReplies")
        )
    }
}

extension ClientRepliesService: ClientRepliesServiceProtocol {}
