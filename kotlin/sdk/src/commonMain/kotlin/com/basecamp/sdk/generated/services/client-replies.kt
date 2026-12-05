package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The ClientReplies surface as an interface, for injecting a test double.
 *
 * Depend on [ClientRepliesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ClientRepliesApi {
    /**
     * List all client replies for a recording (correspondence or approval)
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(bucketId: Long, recordingId: Long, options: ListClientRepliesOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ClientReply> =
        throw NotImplementedError("ClientRepliesApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListClientRepliesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(bucketId: Long, recordingId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ClientReply> =
        list(bucketId, recordingId, ListClientRepliesOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all client replies for a recording (correspondence or approval) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(bucketId: Long, recordingId: Long, options: ListClientRepliesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<ClientReply> =
        throw NotImplementedError("ClientRepliesApi.listPage is not faked: override it in your fake")

    /**
     * Get a single client reply by id
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param replyId The reply ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(bucketId: Long, recordingId: Long, replyId: Long, requestOptions: RequestOptions = RequestOptions.Default): ClientReply =
        throw NotImplementedError("ClientRepliesApi.get is not faked: override it in your fake")
}

/**
 * Service for ClientReplies operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientRepliesService(client: AccountClient) : BaseService(client), ClientRepliesApi {

    /**
     * List all client replies for a recording (correspondence or approval)
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(bucketId: Long, recordingId: Long, options: ListClientRepliesOptions, requestOptions: RequestOptions): ListResult<ClientReply> {
        val info = OperationInfo(
            service = "ClientReplies",
            operation = "ListClientReplies",
            resourceType = "client_reply",
            isMutation = false,
            projectId = bucketId,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/buckets/${bucketId}/client/recordings/${recordingId}/replies.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientReply>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListClientRepliesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(bucketId: Long, recordingId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<ClientReply> =
        list(bucketId, recordingId, ListClientRepliesOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all client replies for a recording (correspondence or approval) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(bucketId: Long, recordingId: Long, options: ListClientRepliesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<ClientReply> {
        val info = OperationInfo(
            service = "ClientReplies",
            operation = "ListClientReplies",
            resourceType = "client_reply",
            isMutation = false,
            projectId = bucketId,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/client/recordings/${recordingId}/replies.json", requestOptions, {
            httpGet("/buckets/${bucketId}/client/recordings/${recordingId}/replies.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientReply>>(body)
        }
    }

    /**
     * Get a single client reply by id
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param replyId The reply ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(bucketId: Long, recordingId: Long, replyId: Long, requestOptions: RequestOptions): ClientReply {
        val info = OperationInfo(
            service = "ClientReplies",
            operation = "GetClientReply",
            resourceType = "client_reply",
            isMutation = false,
            projectId = bucketId,
            resourceId = replyId,
        )
        return request(info, requestOptions, {
            httpGet("/buckets/${bucketId}/client/recordings/${recordingId}/replies/${replyId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ClientReply>(body)
        }
    }
}
