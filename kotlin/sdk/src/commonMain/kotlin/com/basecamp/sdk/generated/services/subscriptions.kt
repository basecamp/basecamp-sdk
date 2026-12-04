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
     * Get subscription information for a recording
     * @param recordingId The recording ID
     */
    suspend fun get(recordingId: Long): Subscription =
        throw NotImplementedError("SubscriptionsApi.get is not faked: override it in your fake")

    /**
     * Subscribe the current user to a recording
     * @param recordingId The recording ID
     */
    suspend fun subscribe(recordingId: Long): Subscription =
        throw NotImplementedError("SubscriptionsApi.subscribe is not faked: override it in your fake")

    /**
     * Update subscriptions by adding or removing specific users
     * @param recordingId The recording ID
     * @param body Request body
     */
    suspend fun update(recordingId: Long, body: UpdateSubscriptionBody): Subscription =
        throw NotImplementedError("SubscriptionsApi.update is not faked: override it in your fake")

    /**
     * Unsubscribe the current user from a recording
     * @param recordingId The recording ID
     */
    suspend fun unsubscribe(recordingId: Long): Unit =
        throw NotImplementedError("SubscriptionsApi.unsubscribe is not faked: override it in your fake")
}

/**
 * Service for Subscriptions operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class SubscriptionsService(client: AccountClient) : BaseService(client), SubscriptionsApi {

    /**
     * Get subscription information for a recording
     * @param recordingId The recording ID
     */
    override suspend fun get(recordingId: Long): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "GetSubscription",
            resourceType = "subscription",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpGet("/recordings/${recordingId}/subscription.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Subscribe the current user to a recording
     * @param recordingId The recording ID
     */
    override suspend fun subscribe(recordingId: Long): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Subscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpPost("/recordings/${recordingId}/subscription.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subscription>(body)
        }
    }

    /**
     * Update subscriptions by adding or removing specific users
     * @param recordingId The recording ID
     * @param body Request body
     */
    override suspend fun update(recordingId: Long, body: UpdateSubscriptionBody): Subscription {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "UpdateSubscription",
            resourceType = "subscription",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpPut("/recordings/${recordingId}/subscription.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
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
     */
    override suspend fun unsubscribe(recordingId: Long): Unit {
        val info = OperationInfo(
            service = "Subscriptions",
            operation = "Unsubscribe",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, {
            httpDelete("/recordings/${recordingId}/subscription.json", operationName = info.operation)
        }) { Unit }
    }
}
