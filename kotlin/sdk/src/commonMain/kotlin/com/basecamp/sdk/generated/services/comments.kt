package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Comments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class CommentsService(client: AccountClient) : BaseService(client) {

    /**
     * Get a single comment by id
     * @param commentId The comment ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(commentId: Long, requestOptions: RequestOptions = RequestOptions.Default): Comment {
        val info = OperationInfo(
            service = "Comments",
            operation = "GetComment",
            resourceType = "comment",
            isMutation = false,
            projectId = null,
            resourceId = commentId,
        )
        return request(info, requestOptions, {
            httpGet("/comments/${commentId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Comment>(body)
        }
    }

    /**
     * Update an existing comment
     * @param commentId The comment ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(commentId: Long, body: UpdateCommentBody, requestOptions: RequestOptions = RequestOptions.Default): Comment {
        val info = OperationInfo(
            service = "Comments",
            operation = "UpdateComment",
            resourceType = "comment",
            isMutation = true,
            projectId = null,
            resourceId = commentId,
        )
        return request(info, requestOptions, {
            httpPut("/comments/${commentId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Comment>(body)
        }
    }

    /**
     * List comments on a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(recordingId: Long, options: ListCommentsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Comment> {
        val info = OperationInfo(
            service = "Comments",
            operation = "ListComments",
            resourceType = "comment",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options.page,
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/recordings/${recordingId}/comments.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Comment>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListCommentsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(recordingId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Comment> =
        list(recordingId, ListCommentsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Create a new comment on a recording
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(recordingId: Long, body: CreateCommentBody, requestOptions: RequestOptions = RequestOptions.Default): Comment {
        val info = OperationInfo(
            service = "Comments",
            operation = "CreateComment",
            resourceType = "comment",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/comments.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Comment>(body)
        }
    }
}
