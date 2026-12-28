// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct ListRepliesForwardOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListRepliesPageForwardOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListForwardOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageForwardOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}


/// The `ForwardsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ForwardsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.forwards` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ForwardsServiceProtocol: Sendable {
    func get(forwardId: Int, requestOptions: RequestOptions) async throws -> Forward
    func getReply(forwardId: Int, replyId: Int, requestOptions: RequestOptions) async throws -> ForwardReply
    func getInbox(inboxId: Int, requestOptions: RequestOptions) async throws -> Inbox
    func listReplies(forwardId: Int, options: ListRepliesForwardOptions?, requestOptions: RequestOptions) async throws -> ListResult<ForwardReply>
    func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ForwardReply>
    func list(inboxId: Int, options: ListForwardOptions?, requestOptions: RequestOptions) async throws -> ListResult<Forward>
    func listPage(inboxId: Int, options: ListPageForwardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Forward>
}

extension ForwardsServiceProtocol {
    @_alwaysEmitIntoClient public func get(forwardId: Int) async throws -> Forward {
        return try await get(forwardId: forwardId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getReply(forwardId: Int, replyId: Int) async throws -> ForwardReply {
        return try await getReply(forwardId: forwardId, replyId: replyId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getInbox(inboxId: Int) async throws -> Inbox {
        return try await getInbox(inboxId: inboxId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listReplies(forwardId: Int) async throws -> ListResult<ForwardReply> {
        return try await listReplies(forwardId: forwardId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listReplies(forwardId: Int, options: ListRepliesForwardOptions?) async throws -> ListResult<ForwardReply> {
        return try await listReplies(forwardId: forwardId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listReplies(forwardId: Int, requestOptions: RequestOptions) async throws -> ListResult<ForwardReply> {
        return try await listReplies(forwardId: forwardId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions?) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, continuation: String?) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions?, continuation: String?) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, requestOptions: RequestOptions) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions?, requestOptions: RequestOptions) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ForwardReply> {
        return try await listRepliesPage(forwardId: forwardId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func list(inboxId: Int) async throws -> ListResult<Forward> {
        return try await list(inboxId: inboxId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(inboxId: Int, options: ListForwardOptions?) async throws -> ListResult<Forward> {
        return try await list(inboxId: inboxId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(inboxId: Int, requestOptions: RequestOptions) async throws -> ListResult<Forward> {
        return try await list(inboxId: inboxId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, options: ListPageForwardOptions?) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, continuation: String?) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, options: ListPageForwardOptions?, continuation: String?) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, requestOptions: RequestOptions) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, options: ListPageForwardOptions?, requestOptions: RequestOptions) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Forward> {
        return try await listPage(inboxId: inboxId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension ForwardsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(forwardId: Int, requestOptions: RequestOptions) async throws -> Forward {
        throw NotFakedError(service: "ForwardsService", method: "get", requirement: "get(forwardId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getReply(forwardId: Int, replyId: Int, requestOptions: RequestOptions) async throws -> ForwardReply {
        throw NotFakedError(service: "ForwardsService", method: "getReply", requirement: "getReply(forwardId:replyId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getInbox(inboxId: Int, requestOptions: RequestOptions) async throws -> Inbox {
        throw NotFakedError(service: "ForwardsService", method: "getInbox", requirement: "getInbox(inboxId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listReplies(forwardId: Int, options: ListRepliesForwardOptions?, requestOptions: RequestOptions) async throws -> ListResult<ForwardReply> {
        throw NotFakedError(service: "ForwardsService", method: "listReplies", requirement: "listReplies(forwardId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ForwardReply> {
        throw NotFakedError(service: "ForwardsService", method: "listRepliesPage", requirement: "listRepliesPage(forwardId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(inboxId: Int, options: ListForwardOptions?, requestOptions: RequestOptions) async throws -> ListResult<Forward> {
        throw NotFakedError(service: "ForwardsService", method: "list", requirement: "list(inboxId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(inboxId: Int, options: ListPageForwardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Forward> {
        throw NotFakedError(service: "ForwardsService", method: "listPage", requirement: "listPage(inboxId:options:continuation:requestOptions:)")
    }
}

public final class ForwardsService: BaseService, @unchecked Sendable {
    /// Get a forward by ID
    public func get(forwardId: Int, requestOptions: RequestOptions = .init()) async throws -> Forward {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetForward", resourceType: "forward", isMutation: false, resourceId: forwardId),
            method: "GET",
            path: "/inbox_forwards/\(forwardId).json",
            retryConfig: Metadata.retryConfig(for: "GetForward"),
            requestOptions: requestOptions
        )
    }

    /// Get a forward reply by ID
    public func getReply(forwardId: Int, replyId: Int, requestOptions: RequestOptions = .init()) async throws -> ForwardReply {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetForwardReply", resourceType: "forward_reply", isMutation: false, resourceId: replyId),
            method: "GET",
            path: "/inbox_forwards/\(forwardId)/replies/\(replyId).json",
            retryConfig: Metadata.retryConfig(for: "GetForwardReply"),
            requestOptions: requestOptions
        )
    }

    /// Get an inbox by ID
    public func getInbox(inboxId: Int, requestOptions: RequestOptions = .init()) async throws -> Inbox {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetInbox", resourceType: "inbox", isMutation: false, resourceId: inboxId),
            method: "GET",
            path: "/inboxes/\(inboxId).json",
            retryConfig: Metadata.retryConfig(for: "GetInbox"),
            requestOptions: requestOptions
        )
    }

    /// List all replies to a forward
    public func listReplies(forwardId: Int, options: ListRepliesForwardOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ForwardReply> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Forwards", operation: "ListForwardReplies", resourceType: "forward_reply", isMutation: false, resourceId: forwardId),
            path: "/inbox_forwards/\(forwardId)/replies.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListForwardReplies"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listReplies` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listRepliesPage(forwardId: Int, options: ListRepliesPageForwardOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ForwardReply> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Forwards", operation: "ListForwardReplies", resourceType: "forward_reply", isMutation: false, resourceId: forwardId),
            path: "/inbox_forwards/\(forwardId)/replies.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListForwardReplies"),
            requestOptions: requestOptions
        )
    }

    /// List all forwards in an inbox
    public func list(inboxId: Int, options: ListForwardOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Forward> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Forwards", operation: "ListForwards", resourceType: "forward", isMutation: false, resourceId: inboxId),
            path: "/inboxes/\(inboxId)/inbox_forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListForwards"),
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
    public func listPage(inboxId: Int, options: ListPageForwardOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Forward> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Forwards", operation: "ListForwards", resourceType: "forward", isMutation: false, resourceId: inboxId),
            path: "/inboxes/\(inboxId)/inbox_forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListForwards"),
            requestOptions: requestOptions
        )
    }
}

extension ForwardsService: ForwardsServiceProtocol {}
