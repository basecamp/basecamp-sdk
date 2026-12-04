// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public final class SubscriptionsService: BaseService, @unchecked Sendable {
    public func get(recordingId: Int, requestOptions: RequestOptions = .init()) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "GetSubscription", resourceType: "subscription", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/subscription.json",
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
