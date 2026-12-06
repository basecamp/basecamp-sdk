package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Forwards surface as an interface, for injecting a test double.
 *
 * Depend on [ForwardsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ForwardsApi {
    /**
     * Get a forward by ID
     * @param forwardId The forward ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(forwardId: Long, requestOptions: RequestOptions = RequestOptions.Default): Forward =
        throw NotImplementedError("ForwardsApi.get is not faked: override it in your fake")

    /**
     * List all replies to a forward
     * @param forwardId The forward ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listReplies(forwardId: Long, options: ListForwardRepliesOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ForwardReply> =
        throw NotImplementedError("ForwardsApi.listReplies is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListForwardRepliesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listReplies] needs an expected type to disambiguate.
     */
    suspend fun listReplies(forwardId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ForwardReply> =
        listReplies(forwardId, ListForwardRepliesOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all replies to a forward — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listReplies] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param forwardId The forward ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listRepliesPage(forwardId: Long, options: ListForwardRepliesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<ForwardReply> =
        throw NotImplementedError("ForwardsApi.listRepliesPage is not faked: override it in your fake")

    /**
     * Get a forward reply by ID
     * @param forwardId The forward ID
     * @param replyId The reply ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getReply(forwardId: Long, replyId: Long, requestOptions: RequestOptions = RequestOptions.Default): ForwardReply =
        throw NotImplementedError("ForwardsApi.getReply is not faked: override it in your fake")

    /**
     * Get an inbox by ID
     * @param inboxId The inbox ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getInbox(inboxId: Long, requestOptions: RequestOptions = RequestOptions.Default): Inbox =
        throw NotImplementedError("ForwardsApi.getInbox is not faked: override it in your fake")

    /**
     * List all forwards in an inbox
     * @param inboxId The inbox ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(inboxId: Long, options: ListForwardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Forward> =
        throw NotImplementedError("ForwardsApi.list is not faked: override it in your fake")

    /**
     * List all forwards in an inbox — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param inboxId The inbox ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(inboxId: Long, options: ListForwardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Forward> =
        throw NotImplementedError("ForwardsApi.listPage is not faked: override it in your fake")
}

/**
 * Service for Forwards operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ForwardsService(client: AccountClient) : BaseService(client), ForwardsApi {

    /**
     * Get a forward by ID
     * @param forwardId The forward ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(forwardId: Long, requestOptions: RequestOptions): Forward {
        val info = OperationInfo(
            service = "Forwards",
            operation = "GetForward",
            resourceType = "forward",
            isMutation = false,
            projectId = null,
            resourceId = forwardId,
        )
        return request(info, requestOptions, {
            httpGet("/inbox_forwards/${forwardId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Forward>(body)
        }
    }

    /**
     * List all replies to a forward
     * @param forwardId The forward ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listReplies(forwardId: Long, options: ListForwardRepliesOptions, requestOptions: RequestOptions): ListResult<ForwardReply> {
        val info = OperationInfo(
            service = "Forwards",
            operation = "ListForwardReplies",
            resourceType = "forward_reply",
            isMutation = false,
            projectId = null,
            resourceId = forwardId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/inbox_forwards/${forwardId}/replies.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ForwardReply>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListForwardRepliesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listReplies] needs an expected type to disambiguate.
     */
    override suspend fun listReplies(forwardId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<ForwardReply> =
        listReplies(forwardId, ListForwardRepliesOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all replies to a forward — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listReplies] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param forwardId The forward ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listRepliesPage(forwardId: Long, options: ListForwardRepliesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<ForwardReply> {
        val info = OperationInfo(
            service = "Forwards",
            operation = "ListForwardReplies",
            resourceType = "forward_reply",
            isMutation = false,
            projectId = null,
            resourceId = forwardId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/inbox_forwards/${forwardId}/replies.json", requestOptions, {
            httpGet("/inbox_forwards/${forwardId}/replies.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ForwardReply>>(body)
        }
    }

    /**
     * Get a forward reply by ID
     * @param forwardId The forward ID
     * @param replyId The reply ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getReply(forwardId: Long, replyId: Long, requestOptions: RequestOptions): ForwardReply {
        val info = OperationInfo(
            service = "Forwards",
            operation = "GetForwardReply",
            resourceType = "forward_reply",
            isMutation = false,
            projectId = null,
            resourceId = replyId,
        )
        return request(info, requestOptions, {
            httpGet("/inbox_forwards/${forwardId}/replies/${replyId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ForwardReply>(body)
        }
    }

    /**
     * Get an inbox by ID
     * @param inboxId The inbox ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getInbox(inboxId: Long, requestOptions: RequestOptions): Inbox {
        val info = OperationInfo(
            service = "Forwards",
            operation = "GetInbox",
            resourceType = "inbox",
            isMutation = false,
            projectId = null,
            resourceId = inboxId,
        )
        return request(info, requestOptions, {
            httpGet("/inboxes/${inboxId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Inbox>(body)
        }
    }

    /**
     * List all forwards in an inbox
     * @param inboxId The inbox ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(inboxId: Long, options: ListForwardsOptions?, requestOptions: RequestOptions): ListResult<Forward> {
        val info = OperationInfo(
            service = "Forwards",
            operation = "ListForwards",
            resourceType = "forward",
            isMutation = false,
            projectId = null,
            resourceId = inboxId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/inboxes/${inboxId}/inbox_forwards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Forward>>(body)
        }
    }

    /**
     * List all forwards in an inbox — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param inboxId The inbox ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(inboxId: Long, options: ListForwardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Forward> {
        val info = OperationInfo(
            service = "Forwards",
            operation = "ListForwards",
            resourceType = "forward",
            isMutation = false,
            projectId = null,
            resourceId = inboxId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/inboxes/${inboxId}/inbox_forwards.json", requestOptions, {
            httpGet("/inboxes/${inboxId}/inbox_forwards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Forward>>(body)
        }
    }
}
