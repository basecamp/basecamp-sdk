// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListWebhookOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


public final class WebhooksService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateWebhookRequest, requestOptions: RequestOptions = .init()) async throws -> Webhook {
        return try await request(
            OperationInfo(service: "Webhooks", operation: "CreateWebhook", resourceType: "webhook", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/webhooks.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateWebhook"),
            requestOptions: requestOptions
        )
    }

    public func delete(webhookId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Webhooks", operation: "DeleteWebhook", resourceType: "webhook", isMutation: true, resourceId: webhookId),
            method: "DELETE",
            path: "/webhooks/\(webhookId)",
            retryConfig: Metadata.retryConfig(for: "DeleteWebhook"),
            requestOptions: requestOptions
        )
    }

    public func get(webhookId: Int, requestOptions: RequestOptions = .init()) async throws -> Webhook {
        return try await request(
            OperationInfo(service: "Webhooks", operation: "GetWebhook", resourceType: "webhook", isMutation: false, resourceId: webhookId),
            method: "GET",
            path: "/webhooks/\(webhookId)",
            retryConfig: Metadata.retryConfig(for: "GetWebhook"),
            requestOptions: requestOptions
        )
    }

    public func list(bucketId: Int, options: ListWebhookOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Webhook> {
        return try await requestPaginated(
            OperationInfo(service: "Webhooks", operation: "ListWebhooks", resourceType: "webhook", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/webhooks.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListWebhooks"),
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
    public func listPage(bucketId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Webhook> {
        return try await requestPage(
            OperationInfo(service: "Webhooks", operation: "ListWebhooks", resourceType: "webhook", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/webhooks.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListWebhooks"),
            requestOptions: requestOptions
        )
    }

    public func update(webhookId: Int, req: UpdateWebhookRequest, requestOptions: RequestOptions = .init()) async throws -> Webhook {
        return try await request(
            OperationInfo(service: "Webhooks", operation: "UpdateWebhook", resourceType: "webhook", isMutation: true, resourceId: webhookId),
            method: "PUT",
            path: "/webhooks/\(webhookId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateWebhook"),
            requestOptions: requestOptions
        )
    }
}
