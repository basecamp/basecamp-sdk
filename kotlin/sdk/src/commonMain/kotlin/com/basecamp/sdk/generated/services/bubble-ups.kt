package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The BubbleUps surface as an interface, for injecting a test double.
 *
 * Depend on [BubbleUpsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface BubbleUpsApi {
    /**
     * Report whether the recording is bubbled up for the current user, and when a scheduled bubble-up will resurface it.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getBubbleUp(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): BubbleUpStatus =
        throw NotImplementedError("BubbleUpsApi.getBubbleUp is not faked: override it in your fake")

    /**
     * Report whether the recording is bubbled up for the current user, and when a scheduled bubble-up will resurface it.
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getBubbleUpByLink(link: BubbleUpLink, requestOptions: RequestOptions = RequestOptions.Default): BubbleUpStatus =
        throw NotImplementedError("BubbleUpsApi.getBubbleUpByLink is not faked: override it in your fake")

    /**
     * Bubble up a recording for the current user, resurfacing it in the current user's readings (the BC5 successor to "save").
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createBubbleUp(recordingId: Long, body: CreateBubbleUpBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("BubbleUpsApi.createBubbleUp is not faked: override it in your fake")

    /**
     * Bubble up a recording for the current user, resurfacing it in the current user's readings (the BC5 successor to "save").
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createBubbleUpByLink(link: BubbleUpLink, body: CreateBubbleUpBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("BubbleUpsApi.createBubbleUpByLink is not faked: override it in your fake")

    /**
     * Remove the current user's bubble-up from a recording.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteBubbleUp(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("BubbleUpsApi.deleteBubbleUp is not faked: override it in your fake")

    /**
     * Remove the current user's bubble-up from a recording.
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteBubbleUpByLink(link: BubbleUpLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("BubbleUpsApi.deleteBubbleUpByLink is not faked: override it in your fake")
}

/**
 * Service for BubbleUps operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class BubbleUpsService(client: AccountClient) : BaseService(client), BubbleUpsApi {

    /**
     * Report whether the recording is bubbled up for the current user, and when a scheduled bubble-up will resurface it.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getBubbleUp(recordingId: Long, requestOptions: RequestOptions): BubbleUpStatus {
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "GetBubbleUp",
            resourceType = "bubble_up",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpGet("/recordings/${recordingId}/bubble_up.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<BubbleUpStatus>(body)
        }
    }

    /**
     * Report whether the recording is bubbled up for the current user, and when a scheduled bubble-up will resurface it.
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getBubbleUpByLink(link: BubbleUpLink, requestOptions: RequestOptions): BubbleUpStatus {
        val target = linkTarget(link.url, "BubbleUp", "bubble_up")
        val info = OperationInfo(
            service = "BubbleUps",
            operation = "GetBubbleUp",
            resourceType = "bubble_up",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet(target, operationName = info.operation)
        }) { body ->
            json.decodeFromString<BubbleUpStatus>(body)
        }
    }

    /**
     * Bubble up a recording for the current user, resurfacing it in the current user's readings (the BC5 successor to "save").
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createBubbleUp(recordingId: Long, body: CreateBubbleUpBody, requestOptions: RequestOptions): Unit {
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
     * Bubble up a recording for the current user, resurfacing it in the current user's readings (the BC5 successor to "save").
     *
     * Sent to a server-provided [BubbleUpLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The BubbleUp link, as read from a model or persisted
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createBubbleUpByLink(link: BubbleUpLink, body: CreateBubbleUpBody, requestOptions: RequestOptions): Unit {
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
    override suspend fun deleteBubbleUp(recordingId: Long, requestOptions: RequestOptions): Unit {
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
    override suspend fun deleteBubbleUpByLink(link: BubbleUpLink, requestOptions: RequestOptions): Unit {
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
