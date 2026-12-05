package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Vaults surface as an interface, for injecting a test double.
 *
 * Depend on [VaultsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface VaultsApi {
    /**
     * Get a single vault by id
     * @param vaultId The vault ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(vaultId: Long, requestOptions: RequestOptions = RequestOptions.Default): Vault =
        throw NotImplementedError("VaultsApi.get is not faked: override it in your fake")

    /**
     * Update an existing vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(vaultId: Long, body: UpdateVaultBody, requestOptions: RequestOptions = RequestOptions.Default): Vault =
        throw NotImplementedError("VaultsApi.update is not faked: override it in your fake")

    /**
     * List vaults (subfolders) in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(vaultId: Long, options: ListVaultsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Vault> =
        throw NotImplementedError("VaultsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListVaultsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(vaultId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Vault> =
        list(vaultId, ListVaultsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List vaults (subfolders) in a vault — one page.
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
    suspend fun listPage(vaultId: Long, options: ListVaultsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Vault> =
        throw NotImplementedError("VaultsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new vault (subfolder) in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(vaultId: Long, body: CreateVaultBody, requestOptions: RequestOptions = RequestOptions.Default): Vault =
        throw NotImplementedError("VaultsApi.create is not faked: override it in your fake")
}

/**
 * Service for Vaults operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class VaultsService(client: AccountClient) : BaseService(client), VaultsApi {

    /**
     * Get a single vault by id
     * @param vaultId The vault ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(vaultId: Long, requestOptions: RequestOptions): Vault {
        val info = OperationInfo(
            service = "Vaults",
            operation = "GetVault",
            resourceType = "vault",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpGet("/vaults/${vaultId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Vault>(body)
        }
    }

    /**
     * Update an existing vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(vaultId: Long, body: UpdateVaultBody, requestOptions: RequestOptions): Vault {
        val info = OperationInfo(
            service = "Vaults",
            operation = "UpdateVault",
            resourceType = "vault",
            isMutation = true,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPut("/vaults/${vaultId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Vault>(body)
        }
    }

    /**
     * List vaults (subfolders) in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(vaultId: Long, options: ListVaultsOptions, requestOptions: RequestOptions): ListResult<Vault> {
        val info = OperationInfo(
            service = "Vaults",
            operation = "ListVaults",
            resourceType = "vault",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/vaults/${vaultId}/vaults.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Vault>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListVaultsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(vaultId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Vault> =
        list(vaultId, ListVaultsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List vaults (subfolders) in a vault — one page.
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
    override suspend fun listPage(vaultId: Long, options: ListVaultsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Vault> {
        val info = OperationInfo(
            service = "Vaults",
            operation = "ListVaults",
            resourceType = "vault",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/vaults/${vaultId}/vaults.json", requestOptions, {
            httpGet("/vaults/${vaultId}/vaults.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Vault>>(body)
        }
    }

    /**
     * Create a new vault (subfolder) in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(vaultId: Long, body: CreateVaultBody, requestOptions: RequestOptions): Vault {
        val info = OperationInfo(
            service = "Vaults",
            operation = "CreateVault",
            resourceType = "vault",
            isMutation = true,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPost("/vaults/${vaultId}/vaults.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Vault>(body)
        }
    }
}
