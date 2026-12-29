package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Comments surface as an interface, for injecting a test double.
 *
 * Depend on [CommentsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CommentsApi {
    /**
     * Get a single comment by id
     * @param commentId The comment ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(commentId: Long, requestOptions: RequestOptions = RequestOptions.Default): Comment =
        throw NotImplementedError("CommentsApi.get is not faked: override it in your fake")

    /**
     * Update an existing comment
     * @param commentId The comment ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(commentId: Long, body: UpdateCommentBody, requestOptions: RequestOptions = RequestOptions.Default): Comment =
        throw NotImplementedError("CommentsApi.update is not faked: override it in your fake")

    /**
     * List comments on a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(recordingId: Long, options: ListCommentsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Comment> =
        throw NotImplementedError("CommentsApi.list is not faked: override it in your fake")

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
     * List comments on a recording — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(recordingId: Long, options: ListCommentsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Comment> =
        throw NotImplementedError("CommentsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new comment on a recording, optionally as a reply to another one
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(recordingId: Long, body: CreateCommentBody, requestOptions: RequestOptions = RequestOptions.Default): Comment =
        throw NotImplementedError("CommentsApi.create is not faked: override it in your fake")
}

/**
 * Service for Comments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class CommentsService(client: AccountClient) : BaseService(client), CommentsApi {

    /**
     * Get a single comment by id
     * @param commentId The comment ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(commentId: Long, requestOptions: RequestOptions): Comment {
        val info = OperationInfo(
            service = "Comments",
            operation = "GetComment",
            resourceType = "comment",
            isMutation = false,
            projectId = null,
            resourceId = commentId,
        )
        return request(info, requestOptions, {
            httpGet("/comments/${commentId}.json", operationName = info.operation)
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
    final override suspend fun update(commentId: Long, body: UpdateCommentBody, requestOptions: RequestOptions): Comment {
        val info = OperationInfo(
            service = "Comments",
            operation = "UpdateComment",
            resourceType = "comment",
            isMutation = true,
            projectId = null,
            resourceId = commentId,
        )
        return request(info, requestOptions, {
            httpPut("/comments/${commentId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.contentVersion?.let { put("content_version", kotlinx.serialization.json.JsonPrimitive(it)) }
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
    final override suspend fun list(recordingId: Long, options: ListCommentsOptions, requestOptions: RequestOptions): ListResult<Comment> {
        val info = OperationInfo(
            service = "Comments",
            operation = "ListComments",
            resourceType = "comment",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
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
    final override suspend fun list(recordingId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Comment> =
        list(recordingId, ListCommentsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List comments on a recording — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(recordingId: Long, options: ListCommentsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Comment> {
        val info = OperationInfo(
            service = "Comments",
            operation = "ListComments",
            resourceType = "comment",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/recordings/${recordingId}/comments.json", requestOptions, {
            httpGet("/recordings/${recordingId}/comments.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Comment>>(body)
        }
    }

    /**
     * Create a new comment on a recording, optionally as a reply to another one
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(recordingId: Long, body: CreateCommentBody, requestOptions: RequestOptions): Comment {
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
                body.originalId?.let { put("original_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.excerpt?.let { put("excerpt", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Comment>(body)
        }
    }
}
