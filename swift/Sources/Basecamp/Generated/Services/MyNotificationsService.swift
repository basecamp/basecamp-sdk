// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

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


/// The `MyNotificationsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MyNotificationsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.myNotifications` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MyNotificationsServiceProtocol: Sendable {
    func disableMyNotifications(requestOptions: RequestOptions) async throws -> NotificationSettings
    func enableMyNotifications(requestOptions: RequestOptions) async throws -> NotificationSettings
    func bubbleUps(options: BubbleUpsMyNotificationOptions?, requestOptions: RequestOptions) async throws -> ListResult<BasecampNotification>
    func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BasecampNotification>
    func myNotificationSettings(requestOptions: RequestOptions) async throws -> NotificationSettings
    func myNotifications(options: MyNotificationsMyNotificationOptions?, requestOptions: RequestOptions) async throws -> GetMyNotificationsResponseContent
    func myUnreads(requestOptions: RequestOptions) async throws -> [Unread]
    func markAsRead(req: MarkAsReadRequest, requestOptions: RequestOptions) async throws
    func markReadableRead(readableSgid: String, requestOptions: RequestOptions) async throws
    func markReadableReadByLink(_ link: UnreadLink, requestOptions: RequestOptions) async throws
    func markReadableUnread(readableSgid: String, requestOptions: RequestOptions) async throws
    func markReadableUnreadByLink(_ link: UnreadLink, requestOptions: RequestOptions) async throws
    func snoozeMyNotifications(req: SnoozeMyNotificationsRequest, requestOptions: RequestOptions) async throws -> NotificationSettings
    func updateMyNotificationSettings(req: UpdateMyNotificationSettingsRequest, requestOptions: RequestOptions) async throws -> NotificationSettings
}

extension MyNotificationsServiceProtocol {
    @_alwaysEmitIntoClient public func disableMyNotifications() async throws -> NotificationSettings {
        return try await disableMyNotifications(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func enableMyNotifications() async throws -> NotificationSettings {
        return try await enableMyNotifications(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUps() async throws -> ListResult<BasecampNotification> {
        return try await bubbleUps(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUps(options: BubbleUpsMyNotificationOptions?) async throws -> ListResult<BasecampNotification> {
        return try await bubbleUps(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUps(requestOptions: RequestOptions) async throws -> ListResult<BasecampNotification> {
        return try await bubbleUps(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage() async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions?) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(continuation: String?) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions?, continuation: String?) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(requestOptions: RequestOptions) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions?, requestOptions: RequestOptions) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BasecampNotification> {
        return try await bubbleUpsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func myNotificationSettings() async throws -> NotificationSettings {
        return try await myNotificationSettings(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myNotifications() async throws -> GetMyNotificationsResponseContent {
        return try await myNotifications(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myNotifications(options: MyNotificationsMyNotificationOptions?) async throws -> GetMyNotificationsResponseContent {
        return try await myNotifications(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myNotifications(requestOptions: RequestOptions) async throws -> GetMyNotificationsResponseContent {
        return try await myNotifications(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func myUnreads() async throws -> [Unread] {
        return try await myUnreads(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func markAsRead(req: MarkAsReadRequest) async throws {
        try await markAsRead(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func markReadableRead(readableSgid: String) async throws {
        try await markReadableRead(readableSgid: readableSgid, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func markReadableReadByLink(_ link: UnreadLink) async throws {
        try await markReadableReadByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func markReadableUnread(readableSgid: String) async throws {
        try await markReadableUnread(readableSgid: readableSgid, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func markReadableUnreadByLink(_ link: UnreadLink) async throws {
        try await markReadableUnreadByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func snoozeMyNotifications(req: SnoozeMyNotificationsRequest) async throws -> NotificationSettings {
        return try await snoozeMyNotifications(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateMyNotificationSettings(req: UpdateMyNotificationSettingsRequest) async throws -> NotificationSettings {
        return try await updateMyNotificationSettings(req: req, requestOptions: .init())
    }
}

extension MyNotificationsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func disableMyNotifications(requestOptions: RequestOptions) async throws -> NotificationSettings {
        throw NotFakedError(service: "MyNotificationsService", method: "disableMyNotifications", requirement: "disableMyNotifications(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func enableMyNotifications(requestOptions: RequestOptions) async throws -> NotificationSettings {
        throw NotFakedError(service: "MyNotificationsService", method: "enableMyNotifications", requirement: "enableMyNotifications(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func bubbleUps(options: BubbleUpsMyNotificationOptions?, requestOptions: RequestOptions) async throws -> ListResult<BasecampNotification> {
        throw NotFakedError(service: "MyNotificationsService", method: "bubbleUps", requirement: "bubbleUps(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func bubbleUpsPage(options: BubbleUpsPageMyNotificationOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BasecampNotification> {
        throw NotFakedError(service: "MyNotificationsService", method: "bubbleUpsPage", requirement: "bubbleUpsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myNotificationSettings(requestOptions: RequestOptions) async throws -> NotificationSettings {
        throw NotFakedError(service: "MyNotificationsService", method: "myNotificationSettings", requirement: "myNotificationSettings(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myNotifications(options: MyNotificationsMyNotificationOptions?, requestOptions: RequestOptions) async throws -> GetMyNotificationsResponseContent {
        throw NotFakedError(service: "MyNotificationsService", method: "myNotifications", requirement: "myNotifications(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myUnreads(requestOptions: RequestOptions) async throws -> [Unread] {
        throw NotFakedError(service: "MyNotificationsService", method: "myUnreads", requirement: "myUnreads(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func markAsRead(req: MarkAsReadRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyNotificationsService", method: "markAsRead", requirement: "markAsRead(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func markReadableRead(readableSgid: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyNotificationsService", method: "markReadableRead", requirement: "markReadableRead(readableSgid:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func markReadableReadByLink(_ link: UnreadLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyNotificationsService", method: "markReadableReadByLink", requirement: "markReadableReadByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func markReadableUnread(readableSgid: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyNotificationsService", method: "markReadableUnread", requirement: "markReadableUnread(readableSgid:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func markReadableUnreadByLink(_ link: UnreadLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MyNotificationsService", method: "markReadableUnreadByLink", requirement: "markReadableUnreadByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func snoozeMyNotifications(req: SnoozeMyNotificationsRequest, requestOptions: RequestOptions) async throws -> NotificationSettings {
        throw NotFakedError(service: "MyNotificationsService", method: "snoozeMyNotifications", requirement: "snoozeMyNotifications(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateMyNotificationSettings(req: UpdateMyNotificationSettingsRequest, requestOptions: RequestOptions) async throws -> NotificationSettings {
        throw NotFakedError(service: "MyNotificationsService", method: "updateMyNotificationSettings", requirement: "updateMyNotificationSettings(req:requestOptions:)")
    }
}

public final class MyNotificationsService: BaseService, @unchecked Sendable {
    /// Turn the current user's notifications off until they turn them on again.
    public func disableMyNotifications(requestOptions: RequestOptions = .init()) async throws -> NotificationSettings {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "DisableMyNotifications", resourceType: "my_notification", isMutation: true),
            method: "DELETE",
            path: "/my/notifications.json",
            retryConfig: Metadata.retryConfig(for: "DisableMyNotifications"),
            requestOptions: requestOptions
        )
    }

    /// Turn the current user's notifications on. The answered `state` may still be off.
    public func enableMyNotifications(requestOptions: RequestOptions = .init()) async throws -> NotificationSettings {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "EnableMyNotifications", resourceType: "my_notification", isMutation: true),
            method: "POST",
            path: "/my/notifications.json",
            retryConfig: Metadata.retryConfig(for: "EnableMyNotifications"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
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

    /// Get the current user's notification settings: whether notifications are on, and how they are shown.
    public func myNotificationSettings(requestOptions: RequestOptions = .init()) async throws -> NotificationSettings {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "GetMyNotificationSettings", resourceType: "my_notification_setting", isMutation: false),
            method: "GET",
            path: "/my/notifications.json",
            retryConfig: Metadata.retryConfig(for: "GetMyNotificationSettings"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's notifications (the "Hey!" menu in Basecamp 4).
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

    /// Get what is unread for the current user, one short entry each: enough to badge or clear items an app already shows, where GetMyNotifications carries everything a notifications menu shows.
    public func myUnreads(requestOptions: RequestOptions = .init()) async throws -> [Unread] {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "GetMyUnreads", resourceType: "my_unread", isMutation: false),
            method: "GET",
            path: "/my/unreads.json",
            retryConfig: Metadata.retryConfig(for: "GetMyUnreads"),
            requestOptions: requestOptions
        )
    }

    /// Mark specified items as read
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

    /// Mark one readable read for the current user, by its `readable_sgid`.
    public func markReadableRead(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableRead", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: "/my/unreads/\(pathSegment(readableSgid)).json",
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

    /// Mark one readable unread for the current user, by its `readable_sgid`.
    public func markReadableUnread(readableSgid: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MyNotifications", operation: "MarkReadableUnread", resourceType: "resource", isMutation: true),
            method: "POST",
            path: "/my/unreads/\(pathSegment(readableSgid)).json",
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

    /// Snooze the current user's notifications for `duration` seconds.
    public func snoozeMyNotifications(req: SnoozeMyNotificationsRequest, requestOptions: RequestOptions = .init()) async throws -> NotificationSettings {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "SnoozeMyNotifications", resourceType: "my_notification", isMutation: true),
            method: "PUT",
            path: "/my/notifications/snooze.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "SnoozeMyNotifications"),
            requestOptions: requestOptions
        )
    }

    /// Choose whether Pings come first among the current user's notifications.
    public func updateMyNotificationSettings(req: UpdateMyNotificationSettingsRequest, requestOptions: RequestOptions = .init()) async throws -> NotificationSettings {
        return try await request(
            OperationInfo(service: "MyNotifications", operation: "UpdateMyNotificationSettings", resourceType: "my_notification_setting", isMutation: true),
            method: "PUT",
            path: "/my/notifications.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyNotificationSettings"),
            requestOptions: requestOptions
        )
    }
}

extension MyNotificationsService: MyNotificationsServiceProtocol {}
