// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct BubbleUpsMyNotificationOptions: Sendable {
    /// Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct BubbleUpsPageMyNotificationOptions: Sendable {
    /// Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct MyNotificationsMyNotificationOptions: Sendable {
    /// Page number for paginating through read items. Defaults to 1. This operation is not auto-paginated in any SDK, so a page is returned as asked for and later pages are not followed.
    public var page: Int?
    /// Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated bubble-ups endpoint (GetBubbleUps) to page through all current and scheduled bubble-ups.
    public var limitBubbleUps: Bool?

    public init(page: Int? = nil, limitBubbleUps: Bool? = nil) {
        self.page = page
        self.limitBubbleUps = limitBubbleUps
    }
}


public final class MyNotificationsService: BaseService, @unchecked Sendable {
    public func bubbleUps(options: BubbleUpsMyNotificationOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BasecampNotification> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "MyNotifications", operation: "GetBubbleUps", resourceType: "bubble_up", isMutation: false),
            path: "/my/readings/bubble_ups.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetBubbleUps"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `bubbleUps` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BasecampNotification> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "MyNotifications", operation: "GetBubbleUps", resourceType: "bubble_up", isMutation: false),
            path: "/my/readings/bubble_ups.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetBubbleUps"),
            requestOptions: requestOptions
        )
    }

    public func myNotifications(options: MyNotificationsMyNotificationOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> GetMyNotificationsResponseContent {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        if let limitBubbleUps = options?.limitBubbleUps {
            queryItems.append(URLQueryItem(name: "limit_bubble_ups", value: String(limitBubbleUps)))
        }
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "GetMyNotifications", resourceType: "my_notification", isMutation: false),
            method: "GET",
            path: "/my/readings.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetMyNotifications"),
            requestOptions: requestOptions
        )
    }

    public func markAsRead(req: MarkAsReadRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkAsRead", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/my/unreads.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MarkAsRead"),
            requestOptions: requestOptions
        )
    }

    public func markReadableRead(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableRead", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: "/my/unreads/\(pathSegment(readableSgid))",
            retryConfig: Metadata.retryConfig(for: "MarkReadableRead"),
            requestOptions: requestOptions
        )
    }

    /// `MarkReadableRead` sent to a server-provided `UnreadLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func markReadableReadByLink(_ link: UnreadLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableRead", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "MarkReadableRead"),
            requestOptions: requestOptions
        )
    }

    public func markReadableUnread(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableUnread", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/unreads/\(pathSegment(readableSgid))",
            retryConfig: Metadata.retryConfig(for: "MarkReadableUnread"),
            requestOptions: requestOptions
        )
    }

    /// `MarkReadableUnread` sent to a server-provided `UnreadLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func markReadableUnreadByLink(_ link: UnreadLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableUnread", resourceType: "resource", isMutation: true),
            method: "POST",
            path: url,
            retryConfig: Metadata.retryConfig(for: "MarkReadableUnread"),
            requestOptions: requestOptions
        )
    }
}
