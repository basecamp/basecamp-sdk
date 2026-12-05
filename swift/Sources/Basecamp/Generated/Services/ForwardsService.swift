// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class ForwardsService: BaseService, @unchecked Sendable {
    public func get(forwardId: Int, requestOptions: RequestOptions = .init()) async throws -> Forward {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetForward", resourceType: "forward", isMutation: false, resourceId: forwardId),
            method: "GET",
            path: "/inbox_forwards/\(forwardId)",
            retryConfig: Metadata.retryConfig(for: "GetForward"),
            requestOptions: requestOptions
        )
    }

    public func getReply(forwardId: Int, replyId: Int, requestOptions: RequestOptions = .init()) async throws -> ForwardReply {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetForwardReply", resourceType: "forward_reply", isMutation: false, resourceId: replyId),
            method: "GET",
            path: "/inbox_forwards/\(forwardId)/replies/\(replyId)",
            retryConfig: Metadata.retryConfig(for: "GetForwardReply"),
            requestOptions: requestOptions
        )
    }

    public func getInbox(inboxId: Int, requestOptions: RequestOptions = .init()) async throws -> Inbox {
        return try await request(
            OperationInfo(service: "Forwards", operation: "GetInbox", resourceType: "inbox", isMutation: false, resourceId: inboxId),
            method: "GET",
            path: "/inboxes/\(inboxId)",
            retryConfig: Metadata.retryConfig(for: "GetInbox"),
            requestOptions: requestOptions
        )
    }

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
