package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for BubbleUps operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class BubbleUpsService(client: AccountClient) : BaseService(client) {

    /**
     * Bubble up a recording for the current user, resurfacing it in the current
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createBubbleUp(recordingId: Long, body: CreateBubbleUpBody, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "CreateBubbleUp",
            resourceType = "bubble_up",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/bubble_up.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.at?.let { put("at", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Bubble up a recording for the current user, resurfacing it in the current
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createBubbleUpByLink(link: BubbleUpLink, body: CreateBubbleUpBody, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val target = linkTarget(link.url, "BubbleUp", "bubble_up")
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "CreateBubbleUp",
            resourceType = "bubble_up",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost(target, json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.at?.let { put("at", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the current user's bubble-up from a recording.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteBubbleUp(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "DeleteBubbleUp",
            resourceType = "bubble_up",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpDelete("/recordings/${recordingId}/bubble_up.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the current user's bubble-up from a recording.
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteBubbleUpByLink(link: BubbleUpLink, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val target = linkTarget(link.url, "BubbleUp", "bubble_up")
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "DeleteBubbleUp",
            resourceType = "bubble_up",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }
}
