package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The ClientApprovals surface as an interface, for injecting a test double.
 *
 * Depend on [ClientApprovalsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ClientApprovalsApi {
    /**
     * List all client approvals in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(bucketId: Long, options: ListClientApprovalsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ClientApproval> =
        throw NotImplementedError("ClientApprovalsApi.list is not faked: override it in your fake")

    /**
     * List all client approvals in a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(bucketId: Long, options: ListClientApprovalsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<ClientApproval> =
        throw NotImplementedError("ClientApprovalsApi.listPage is not faked: override it in your fake")

    /**
     * Get a single client approval by id
     * @param approvalId The approval ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(approvalId: Long, requestOptions: RequestOptions = RequestOptions.Default): ClientApproval =
        throw NotImplementedError("ClientApprovalsApi.get is not faked: override it in your fake")
}

/**
 * Service for ClientApprovals operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientApprovalsService(client: AccountClient) : BaseService(client), ClientApprovalsApi {

    /**
     * List all client approvals in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(bucketId: Long, options: ListClientApprovalsOptions?, requestOptions: RequestOptions): ListResult<ClientApproval> {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "ListClientApprovals",
            resourceType = "client_approval",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/buckets/${bucketId}/client/approvals.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientApproval>>(body)
        }
    }

    /**
     * List all client approvals in a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(bucketId: Long, options: ListClientApprovalsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<ClientApproval> {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "ListClientApprovals",
            resourceType = "client_approval",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/client/approvals.json", requestOptions, {
            httpGet("/buckets/${bucketId}/client/approvals.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientApproval>>(body)
        }
    }

    /**
     * Get a single client approval by id
     * @param approvalId The approval ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(approvalId: Long, requestOptions: RequestOptions): ClientApproval {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "GetClientApproval",
            resourceType = "client_approval",
            isMutation = false,
            projectId = null,
            resourceId = approvalId,
        )
        return request(info, requestOptions, {
            httpGet("/client/approvals/${approvalId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ClientApproval>(body)
        }
    }
}
