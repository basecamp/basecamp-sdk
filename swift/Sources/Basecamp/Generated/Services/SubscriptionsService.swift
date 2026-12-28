// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct GetSubscriptionOptions: Sendable {
    /// Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page past the last one has none.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `SubscriptionsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SubscriptionsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.subscriptions` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SubscriptionsServiceProtocol: Sendable {
    func get(recordingId: Int, options: GetSubscriptionOptions?, requestOptions: RequestOptions) async throws -> Subscription
    func getByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws -> Subscription
    func subscribe(recordingId: Int, requestOptions: RequestOptions) async throws -> Subscription
    func subscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws -> Subscription
    func unsubscribe(recordingId: Int, requestOptions: RequestOptions) async throws
    func unsubscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws
    func update(recordingId: Int, req: UpdateSubscriptionRequest, requestOptions: RequestOptions) async throws -> Subscription
    func updateByLink(_ link: SubscriptionLink, req: UpdateSubscriptionRequest, requestOptions: RequestOptions) async throws -> Subscription
}

extension SubscriptionsServiceProtocol {
    @_alwaysEmitIntoClient public func get(recordingId: Int) async throws -> Subscription {
        return try await get(recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(recordingId: Int, options: GetSubscriptionOptions?) async throws -> Subscription {
        return try await get(recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(recordingId: Int, requestOptions: RequestOptions) async throws -> Subscription {
        return try await get(recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func getByLink(_ link: SubscriptionLink) async throws -> Subscription {
        return try await getByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func subscribe(recordingId: Int) async throws -> Subscription {
        return try await subscribe(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func subscribeByLink(_ link: SubscriptionLink) async throws -> Subscription {
        return try await subscribeByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unsubscribe(recordingId: Int) async throws {
        try await unsubscribe(recordingId: recordingId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unsubscribeByLink(_ link: SubscriptionLink) async throws {
        try await unsubscribeByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(recordingId: Int, req: UpdateSubscriptionRequest) async throws -> Subscription {
        return try await update(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateByLink(_ link: SubscriptionLink, req: UpdateSubscriptionRequest) async throws -> Subscription {
        return try await updateByLink(link, req: req, requestOptions: .init())
    }
}

extension SubscriptionsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func get(recordingId: Int, options: GetSubscriptionOptions?, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "get", requirement: "get(recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "getByLink", requirement: "getByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func subscribe(recordingId: Int, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "subscribe", requirement: "subscribe(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func subscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "subscribeByLink", requirement: "subscribeByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unsubscribe(recordingId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubscriptionsService", method: "unsubscribe", requirement: "unsubscribe(recordingId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unsubscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "SubscriptionsService", method: "unsubscribeByLink", requirement: "unsubscribeByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(recordingId: Int, req: UpdateSubscriptionRequest, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "update", requirement: "update(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateByLink(_ link: SubscriptionLink, req: UpdateSubscriptionRequest, requestOptions: RequestOptions) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "updateByLink", requirement: "updateByLink(_:req:requestOptions:)")
    }
}

public final class SubscriptionsService: BaseService, @unchecked Sendable {
    /// Get subscription information for a recording.
    public func get(recordingId: Int, options: GetSubscriptionOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "GetSubscription", resourceType: "subscription", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/subscription.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetSubscription"),
            requestOptions: requestOptions
        )
    }

    /// `GetSubscription` sent to a server-provided `SubscriptionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func getByLink(_ link: SubscriptionLink, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        let url = try linkTarget(link)
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "GetSubscription", resourceType: "subscription", isMutation: false),
            method: "GET",
            path: url,
            retryConfig: Metadata.retryConfig(for: "GetSubscription"),
            requestOptions: requestOptions
        )
    }

    /// Subscribe the current user to a recording
    public func subscribe(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "Subscribe", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "Subscribe"),
            requestOptions: requestOptions
        )
    }

    /// `Subscribe` sent to a server-provided `SubscriptionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func subscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        let url = try linkTarget(link)
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "Subscribe", resourceType: "resource", isMutation: true),
            method: "POST",
            path: url,
            retryConfig: Metadata.retryConfig(for: "Subscribe"),
            requestOptions: requestOptions
        )
    }

    /// Unsubscribe the current user from a recording
    public func unsubscribe(recordingId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Subscriptions", operation: "Unsubscribe", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "Unsubscribe"),
            requestOptions: requestOptions
        )
    }

    /// `Unsubscribe` sent to a server-provided `SubscriptionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func unsubscribeByLink(_ link: SubscriptionLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Subscriptions", operation: "Unsubscribe", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "Unsubscribe"),
            requestOptions: requestOptions
        )
    }

    /// Update subscriptions by adding or removing specific users
    public func update(recordingId: Int, req: UpdateSubscriptionRequest, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "UpdateSubscription", resourceType: "subscription", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/subscription.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubscription"),
            requestOptions: requestOptions
        )
    }

    /// `UpdateSubscription` sent to a server-provided `SubscriptionLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func updateByLink(_ link: SubscriptionLink, req: UpdateSubscriptionRequest, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        let url = try linkTarget(link)
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "UpdateSubscription", resourceType: "subscription", isMutation: true),
            method: "PUT",
            path: url,
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubscription"),
            requestOptions: requestOptions
        )
    }
}

extension SubscriptionsService: SubscriptionsServiceProtocol {}
