package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Webhooks surface as an interface, for injecting a test double.
 *
 * Depend on [WebhooksApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface WebhooksApi {
    /**
     * List all webhooks for a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(bucketId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Webhook> =
        throw NotImplementedError("WebhooksApi.list is not faked: override it in your fake")

    /**
     * List all webhooks for a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(bucketId: Long, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Webhook> =
        throw NotImplementedError("WebhooksApi.listPage is not faked: override it in your fake")

    /**
     * Create a new webhook for a project
     * @param bucketId The bucket ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(bucketId: Long, body: CreateWebhookBody, requestOptions: RequestOptions = RequestOptions.Default): Webhook =
        throw NotImplementedError("WebhooksApi.create is not faked: override it in your fake")

    /**
     * Get a single webhook by id
     * @param webhookId The webhook ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(webhookId: Long, requestOptions: RequestOptions = RequestOptions.Default): Webhook =
        throw NotImplementedError("WebhooksApi.get is not faked: override it in your fake")

    /**
     * Update an existing webhook
     * @param webhookId The webhook ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(webhookId: Long, body: UpdateWebhookBody, requestOptions: RequestOptions = RequestOptions.Default): Webhook =
        throw NotImplementedError("WebhooksApi.update is not faked: override it in your fake")

    /**
     * Delete a webhook
     * @param webhookId The webhook ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(webhookId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("WebhooksApi.delete is not faked: override it in your fake")
}

/**
 * Service for Webhooks operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class WebhooksService(client: AccountClient) : BaseService(client), WebhooksApi {

    /**
     * List all webhooks for a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(bucketId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Webhook> {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "ListWebhooks",
            resourceType = "webhook",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/buckets/${bucketId}/webhooks.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Webhook>>(body)
        }
    }

    /**
     * List all webhooks for a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(bucketId: Long, continuation: String?, requestOptions: RequestOptions): Page<Webhook> {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "ListWebhooks",
            resourceType = "webhook",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/webhooks.json", requestOptions, {
            httpGet("/buckets/${bucketId}/webhooks.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Webhook>>(body)
        }
    }

    /**
     * Create a new webhook for a project
     * @param bucketId The bucket ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(bucketId: Long, body: CreateWebhookBody, requestOptions: RequestOptions): Webhook {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "CreateWebhook",
            resourceType = "webhook",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/webhooks.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("payload_url", kotlinx.serialization.json.JsonPrimitive(body.payloadUrl))
                put("types", kotlinx.serialization.json.JsonArray(body.types.map { kotlinx.serialization.json.JsonPrimitive(it) }))
                body.active?.let { put("active", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Webhook>(body)
        }
    }

    /**
     * Get a single webhook by id
     * @param webhookId The webhook ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(webhookId: Long, requestOptions: RequestOptions): Webhook {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "GetWebhook",
            resourceType = "webhook",
            isMutation = false,
            projectId = null,
            resourceId = webhookId,
        )
        return request(info, requestOptions, {
            httpGet("/webhooks/${webhookId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Webhook>(body)
        }
    }

    /**
     * Update an existing webhook
     * @param webhookId The webhook ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(webhookId: Long, body: UpdateWebhookBody, requestOptions: RequestOptions): Webhook {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "UpdateWebhook",
            resourceType = "webhook",
            isMutation = true,
            projectId = null,
            resourceId = webhookId,
        )
        return request(info, requestOptions, {
            httpPut("/webhooks/${webhookId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.payloadUrl?.let { put("payload_url", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.types?.let { put("types", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.active?.let { put("active", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Webhook>(body)
        }
    }

    /**
     * Delete a webhook
     * @param webhookId The webhook ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(webhookId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Webhooks",
            operation = "DeleteWebhook",
            resourceType = "webhook",
            isMutation = true,
            projectId = null,
            resourceId = webhookId,
        )
        request(info, requestOptions, {
            httpDelete("/webhooks/${webhookId}.json", operationName = info.operation)
        }) { Unit }
    }
}
