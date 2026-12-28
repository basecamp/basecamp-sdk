package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Subscriptions surface as an interface, for injecting a test double.
 *
 * Depend on [SubscriptionsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface SubscriptionsApi {
    /**
     * Get subscription information for a recording.
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(recordingId: Long, options: GetSubscriptionOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.get is not faked: override it in your fake")

    /**
     * Get subscription information for a recording.
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getByLink(link: SubscriptionLink, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.getByLink is not faked: override it in your fake")

    /**
     * Subscribe the current user to a recording
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun subscribe(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.subscribe is not faked: override it in your fake")

    /**
     * Subscribe the current user to a recording
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun subscribeByLink(link: SubscriptionLink, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.subscribeByLink is not faked: override it in your fake")

    /**
     * Update subscriptions by adding or removing specific users
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(recordingId: Long, body: UpdateSubscriptionBody, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.update is not faked: override it in your fake")

    /**
     * Update subscriptions by adding or removing specific users
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateByLink(link: SubscriptionLink, body: UpdateSubscriptionBody, requestOptions: RequestOptions = RequestOptions.Default): Subscription =
        throw NotImplementedError("SubscriptionsApi.updateByLink is not faked: override it in your fake")

    /**
     * Unsubscribe the current user from a recording
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unsubscribe(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubscriptionsApi.unsubscribe is not faked: override it in your fake")

    /**
     * Unsubscribe the current user from a recording
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unsubscribeByLink(link: SubscriptionLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubscriptionsApi.unsubscribeByLink is not faked: override it in your fake")
}

/**
 * Service for Subscriptions operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class SubscriptionsService(client: AccountClient) : BaseService(client), SubscriptionsApi {

    /**
     * Get subscription information for a recording.
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(recordingId: Long, options: GetSubscriptionOptions?, requestOptions: RequestOptions): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "GetSubscription",
            resourceType = "subscription",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page,
        )
        return request(info, requestOptions, {
            httpGet("/recordings/${recordingId}/subscription.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Get subscription information for a recording.
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getByLink(link: SubscriptionLink, requestOptions: RequestOptions): Subscription {
        val target = linkTarget(link.url, "Subscription", "subscription")
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "GetSubscription",
            resourceType = "subscription",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet(target, operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Subscribe the current user to a recording
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun subscribe(recordingId: Long, requestOptions: RequestOptions): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Subscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/subscription.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Subscribe the current user to a recording
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun subscribeByLink(link: SubscriptionLink, requestOptions: RequestOptions): Subscription {
        val target = linkTarget(link.url, "Subscription", "subscription")
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Subscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost(target, operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Update subscriptions by adding or removing specific users
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(recordingId: Long, body: UpdateSubscriptionBody, requestOptions: RequestOptions): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "UpdateSubscription",
            resourceType = "subscription",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPut("/recordings/${recordingId}/subscription.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.unsubscriptions?.let { put("unsubscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Update subscriptions by adding or removing specific users
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateByLink(link: SubscriptionLink, body: UpdateSubscriptionBody, requestOptions: RequestOptions): Subscription {
        val target = linkTarget(link.url, "Subscription", "subscription")
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "UpdateSubscription",
            resourceType = "subscription",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut(target, json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.unsubscriptions?.let { put("unsubscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Unsubscribe the current user from a recording
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun unsubscribe(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Unsubscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpDelete("/recordings/${recordingId}/subscription.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Unsubscribe the current user from a recording
     *
     * Sent to a server-provided [SubscriptionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Subscription link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun unsubscribeByLink(link: SubscriptionLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "Subscription", "subscription")
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Unsubscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }
}
