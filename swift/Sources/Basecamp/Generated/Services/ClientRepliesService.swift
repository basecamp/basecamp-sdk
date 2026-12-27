// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct ListClientReplyOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageClientReplyOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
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
    func get(bucketId: Int, recordingId: Int, replyId: Int, requestOptions: RequestOptions) async throws -> ClientReply
    func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions?, requestOptions: RequestOptions) async throws -> ListResult<ClientReply>
    func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientReply>
}

extension ClientRepliesServiceProtocol {
    @_alwaysEmitIntoClient public func get(bucketId: Int, recordingId: Int, replyId: Int) async throws -> ClientReply {
        return try await get(bucketId: bucketId, recordingId: recordingId, replyId: replyId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, recordingId: Int) async throws -> ListResult<ClientReply> {
        return try await list(bucketId: bucketId, recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions?) async throws -> ListResult<ClientReply> {
        return try await list(bucketId: bucketId, recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, recordingId: Int, requestOptions: RequestOptions) async throws -> ListResult<ClientReply> {
        return try await list(bucketId: bucketId, recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions?) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, continuation: String?) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions?, continuation: String?) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, requestOptions: RequestOptions) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions?, requestOptions: RequestOptions) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientReply> {
        return try await listPage(bucketId: bucketId, recordingId: recordingId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension ClientRepliesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(bucketId: Int, recordingId: Int, replyId: Int, requestOptions: RequestOptions) async throws -> ClientReply {
        throw NotFakedError(service: "ClientRepliesService", method: "get", requirement: "get(bucketId:recordingId:replyId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions?, requestOptions: RequestOptions) async throws -> ListResult<ClientReply> {
        throw NotFakedError(service: "ClientRepliesService", method: "list", requirement: "list(bucketId:recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ClientReply> {
        throw NotFakedError(service: "ClientRepliesService", method: "listPage", requirement: "listPage(bucketId:recordingId:options:continuation:requestOptions:)")
    }
}

public final class ClientRepliesService: BaseService, @unchecked Sendable {
    /// Get a single client reply by id
    public func get(bucketId: Int, recordingId: Int, replyId: Int, requestOptions: RequestOptions = .init()) async throws -> ClientReply {
        return try await request(
            OperationInfo(service: "ClientReplies", operation: "GetClientReply", resourceType: "client_reply", isMutation: false, projectId: bucketId, resourceId: replyId),
            method: "GET",
            path: "/buckets/\(bucketId)/client/recordings/\(recordingId)/replies/\(replyId).json",
            retryConfig: Metadata.retryConfig(for: "GetClientReply"),
            requestOptions: requestOptions
        )
    }

    /// List all client replies for a recording (correspondence or approval)
    public func list(bucketId: Int, recordingId: Int, options: ListClientReplyOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ClientReply> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "ClientReplies", operation: "ListClientReplies", resourceType: "client_reply", isMutation: false, projectId: bucketId, resourceId: recordingId),
            path: "/buckets/\(bucketId)/client/recordings/\(recordingId)/replies.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListClientReplies"),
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
    public func listPage(bucketId: Int, recordingId: Int, options: ListPageClientReplyOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ClientReply> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "ClientReplies", operation: "ListClientReplies", resourceType: "client_reply", isMutation: false, projectId: bucketId, resourceId: recordingId),
            path: "/buckets/\(bucketId)/client/recordings/\(recordingId)/replies.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListClientReplies"),
            requestOptions: requestOptions
        )
    }
}

extension ClientRepliesService: ClientRepliesServiceProtocol {}
