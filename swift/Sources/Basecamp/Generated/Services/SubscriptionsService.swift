// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `SubscriptionsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any SubscriptionsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.subscriptions` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol SubscriptionsServiceProtocol: Sendable {
    func get(recordingId: Int) async throws -> Subscription
    func subscribe(recordingId: Int) async throws -> Subscription
    func unsubscribe(recordingId: Int) async throws
    func update(recordingId: Int, req: UpdateSubscriptionRequest) async throws -> Subscription
}

extension SubscriptionsServiceProtocol where Self: BasecampFake {
    public func get(recordingId: Int) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "get")
    }
    public func subscribe(recordingId: Int) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "subscribe")
    }
    public func unsubscribe(recordingId: Int) async throws {
        throw NotFakedError(service: "SubscriptionsService", method: "unsubscribe")
    }
    public func update(recordingId: Int, req: UpdateSubscriptionRequest) async throws -> Subscription {
        throw NotFakedError(service: "SubscriptionsService", method: "update")
    }
}

public final class SubscriptionsService: BaseService, @unchecked Sendable {
    public func get(recordingId: Int) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "GetSubscription", resourceType: "subscription", isMutation: false, resourceId: recordingId),
            method: "GET",
            path: "/recordings/\(recordingId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "GetSubscription")
        )
    }

    public func subscribe(recordingId: Int) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "Subscribe", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "Subscribe")
        )
    }

    public func unsubscribe(recordingId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Subscriptions", operation: "Unsubscribe", resourceType: "resource", isMutation: true, resourceId: recordingId),
            method: "DELETE",
            path: "/recordings/\(recordingId)/subscription.json",
            retryConfig: Metadata.retryConfig(for: "Unsubscribe")
        )
    }

    public func update(recordingId: Int, req: UpdateSubscriptionRequest) async throws -> Subscription {
        return try await request(
            OperationInfo(service: "Subscriptions", operation: "UpdateSubscription", resourceType: "subscription", isMutation: true, resourceId: recordingId),
            method: "PUT",
            path: "/recordings/\(recordingId)/subscription.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateSubscription")
        )
    }
}

extension SubscriptionsService: SubscriptionsServiceProtocol {}
