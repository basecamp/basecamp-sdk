package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Uploads surface as an interface, for injecting a test double.
 *
 * Depend on [UploadsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface UploadsApi {
    /**
     * Get a single upload by id
     * @param uploadId The upload ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(uploadId: Long, requestOptions: RequestOptions = RequestOptions.Default): Upload =
        throw NotImplementedError("UploadsApi.get is not faked: override it in your fake")

    /**
     * Update an existing upload
     * @param uploadId The upload ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(uploadId: Long, body: UpdateUploadBody, requestOptions: RequestOptions = RequestOptions.Default): Upload =
        throw NotImplementedError("UploadsApi.update is not faked: override it in your fake")

    /**
     * List versions of an upload
     * @param uploadId The upload ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listVersions(uploadId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<UploadVersion> =
        throw NotImplementedError("UploadsApi.listVersions is not faked: override it in your fake")

    /**
     * List versions of an upload — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listVersions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param uploadId The upload ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listVersionsPage(uploadId: Long, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<UploadVersion> =
        throw NotImplementedError("UploadsApi.listVersionsPage is not faked: override it in your fake")

    /**
     * Replace an upload's file with a new version
     * @param uploadId The upload ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createVersion(uploadId: Long, body: CreateUploadVersionBody, requestOptions: RequestOptions = RequestOptions.Default): Upload =
        throw NotImplementedError("UploadsApi.createVersion is not faked: override it in your fake")

    /**
     * List uploads in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(vaultId: Long, options: ListUploadsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Upload> =
        throw NotImplementedError("UploadsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListUploadsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(vaultId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Upload> =
        list(vaultId, ListUploadsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List uploads in a vault — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param vaultId The vault ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(vaultId: Long, options: ListUploadsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Upload> =
        throw NotImplementedError("UploadsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new upload in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(vaultId: Long, body: CreateUploadBody, requestOptions: RequestOptions = RequestOptions.Default): Upload =
        throw NotImplementedError("UploadsApi.create is not faked: override it in your fake")
}

/**
 * Service for Uploads operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class UploadsService(client: AccountClient) : BaseService(client), UploadsApi {

    /**
     * Get a single upload by id
     * @param uploadId The upload ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(uploadId: Long, requestOptions: RequestOptions): Upload {
        val info = OperationInfo(
            service = "Uploads",
            operation = "GetUpload",
            resourceType = "upload",
            isMutation = false,
            projectId = null,
            resourceId = uploadId,
        )
        return request(info, requestOptions, {
            httpGet("/uploads/${uploadId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Upload>(body)
        }
    }

    /**
     * Update an existing upload
     * @param uploadId The upload ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun update(uploadId: Long, body: UpdateUploadBody, requestOptions: RequestOptions): Upload {
        val info = OperationInfo(
            service = "Uploads",
            operation = "UpdateUpload",
            resourceType = "upload",
            isMutation = true,
            projectId = null,
            resourceId = uploadId,
        )
        return request(info, requestOptions, {
            httpPut("/uploads/${uploadId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.baseName?.let { put("base_name", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Upload>(body)
        }
    }

    /**
     * List versions of an upload
     * @param uploadId The upload ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun listVersions(uploadId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<UploadVersion> {
        val info = OperationInfo(
            service = "Uploads",
            operation = "ListUploadVersions",
            resourceType = "upload_version",
            isMutation = false,
            projectId = null,
            resourceId = uploadId,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/uploads/${uploadId}/versions.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<UploadVersion>>(body)
        }
    }

    /**
     * List versions of an upload — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listVersions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param uploadId The upload ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listVersionsPage(uploadId: Long, continuation: String?, requestOptions: RequestOptions): Page<UploadVersion> {
        val info = OperationInfo(
            service = "Uploads",
            operation = "ListUploadVersions",
            resourceType = "upload_version",
            isMutation = false,
            projectId = null,
            resourceId = uploadId,
        )
        return requestPage(info, continuation, "/uploads/${uploadId}/versions.json", requestOptions, {
            httpGet("/uploads/${uploadId}/versions.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<UploadVersion>>(body)
        }
    }

    /**
     * Replace an upload's file with a new version
     * @param uploadId The upload ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun createVersion(uploadId: Long, body: CreateUploadVersionBody, requestOptions: RequestOptions): Upload {
        val info = OperationInfo(
            service = "Uploads",
            operation = "CreateUploadVersion",
            resourceType = "upload_version",
            isMutation = true,
            projectId = null,
            resourceId = uploadId,
        )
        return request(info, requestOptions, {
            httpPost("/uploads/${uploadId}/versions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("attachable_sgid", kotlinx.serialization.json.JsonPrimitive(body.attachableSgid))
                body.baseName?.let { put("base_name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Upload>(body)
        }
    }

    /**
     * List uploads in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(vaultId: Long, options: ListUploadsOptions, requestOptions: RequestOptions): ListResult<Upload> {
        val info = OperationInfo(
            service = "Uploads",
            operation = "ListUploads",
            resourceType = "upload",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/vaults/${vaultId}/uploads.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Upload>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListUploadsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    final override suspend fun list(vaultId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Upload> =
        list(vaultId, ListUploadsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List uploads in a vault — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param vaultId The vault ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(vaultId: Long, options: ListUploadsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Upload> {
        val info = OperationInfo(
            service = "Uploads",
            operation = "ListUploads",
            resourceType = "upload",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/vaults/${vaultId}/uploads.json", requestOptions, {
            httpGet("/vaults/${vaultId}/uploads.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Upload>>(body)
        }
    }

    /**
     * Create a new upload in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(vaultId: Long, body: CreateUploadBody, requestOptions: RequestOptions): Upload {
        val info = OperationInfo(
            service = "Uploads",
            operation = "CreateUpload",
            resourceType = "upload",
            isMutation = true,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPost("/vaults/${vaultId}/uploads.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("attachable_sgid", kotlinx.serialization.json.JsonPrimitive(body.attachableSgid))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.baseName?.let { put("base_name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Upload>(body)
        }
    }
}
