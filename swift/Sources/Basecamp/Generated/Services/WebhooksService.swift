// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct ListWebhookOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


/// The `WebhooksService` surface as a protocol, for injecting a test double.
///
/// Depend on `any WebhooksServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.webhooks` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol WebhooksServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateWebhookRequest, requestOptions: RequestOptions) async throws -> Webhook
    func delete(webhookId: Int, requestOptions: RequestOptions) async throws
    func get(webhookId: Int, requestOptions: RequestOptions) async throws -> Webhook
    func list(bucketId: Int, options: ListWebhookOptions?, requestOptions: RequestOptions) async throws -> ListResult<Webhook>
    func listPage(bucketId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Webhook>
    func update(webhookId: Int, req: UpdateWebhookRequest, requestOptions: RequestOptions) async throws -> Webhook
}

extension WebhooksServiceProtocol {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateWebhookRequest) async throws -> Webhook {
        return try await create(bucketId: bucketId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(webhookId: Int) async throws {
        try await delete(webhookId: webhookId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(webhookId: Int) async throws -> Webhook {
        return try await get(webhookId: webhookId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int) async throws -> ListResult<Webhook> {
        return try await list(bucketId: bucketId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, options: ListWebhookOptions?) async throws -> ListResult<Webhook> {
        return try await list(bucketId: bucketId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, requestOptions: RequestOptions) async throws -> ListResult<Webhook> {
        return try await list(bucketId: bucketId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int) async throws -> Page<Webhook> {
        return try await listPage(bucketId: bucketId, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, continuation: String?) async throws -> Page<Webhook> {
        return try await listPage(bucketId: bucketId, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, requestOptions: RequestOptions) async throws -> Page<Webhook> {
        return try await listPage(bucketId: bucketId, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(webhookId: Int, req: UpdateWebhookRequest) async throws -> Webhook {
        return try await update(webhookId: webhookId, req: req, requestOptions: .init())
    }
}

extension WebhooksServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(bucketId: Int, req: CreateWebhookRequest, requestOptions: RequestOptions) async throws -> Webhook {
        throw NotFakedError(service: "WebhooksService", method: "create", requirement: "create(bucketId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(webhookId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "WebhooksService", method: "delete", requirement: "delete(webhookId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(webhookId: Int, requestOptions: RequestOptions) async throws -> Webhook {
        throw NotFakedError(service: "WebhooksService", method: "get", requirement: "get(webhookId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(bucketId: Int, options: ListWebhookOptions?, requestOptions: RequestOptions) async throws -> ListResult<Webhook> {
        throw NotFakedError(service: "WebhooksService", method: "list", requirement: "list(bucketId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(bucketId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Webhook> {
        throw NotFakedError(service: "WebhooksService", method: "listPage", requirement: "listPage(bucketId:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(webhookId: Int, req: UpdateWebhookRequest, requestOptions: RequestOptions) async throws -> Webhook {
        throw NotFakedError(service: "WebhooksService", method: "update", requirement: "update(webhookId:req:requestOptions:)")
    }
}

public final class WebhooksService: BaseService, @unchecked Sendable {
    /// Create a new webhook for a project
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

    /// Delete a webhook
    public func delete(webhookId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Webhooks", operation: "DeleteWebhook", resourceType: "webhook", isMutation: true, resourceId: webhookId),
            method: "DELETE",
            path: "/webhooks/\(webhookId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteWebhook"),
            requestOptions: requestOptions
        )
    }

    /// Get a single webhook by id
    public func get(webhookId: Int, requestOptions: RequestOptions = .init()) async throws -> Webhook {
        return try await request(
            OperationInfo(service: "Webhooks", operation: "GetWebhook", resourceType: "webhook", isMutation: false, resourceId: webhookId),
            method: "GET",
            path: "/webhooks/\(webhookId).json",
            retryConfig: Metadata.retryConfig(for: "GetWebhook"),
            requestOptions: requestOptions
        )
    }

    /// List all webhooks for a project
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

    /// Update an existing webhook
    public func update(webhookId: Int, req: UpdateWebhookRequest, requestOptions: RequestOptions = .init()) async throws -> Webhook {
        return try await request(
            OperationInfo(service: "Webhooks", operation: "UpdateWebhook", resourceType: "webhook", isMutation: true, resourceId: webhookId),
            method: "PUT",
            path: "/webhooks/\(webhookId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateWebhook"),
            requestOptions: requestOptions
        )
    }
}

extension WebhooksService: WebhooksServiceProtocol {}
