package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Vaults operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class VaultsService(client: AccountClient) : BaseService(client) {

    /**
     * Get a single vault by id
     * @param vaultId The vault ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(vaultId: Long, requestOptions: RequestOptions = RequestOptions.Default): Vault {
        val info = OperationInfo(
            service = "Vaults",
            operation = "GetVault",
            resourceType = "vault",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpGet("/vaults/${vaultId}", operationName = info.operation)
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
    suspend fun update(vaultId: Long, body: UpdateVaultBody, requestOptions: RequestOptions = RequestOptions.Default): Vault {
        val info = OperationInfo(
            service = "Vaults",
            operation = "UpdateVault",
            resourceType = "vault",
            isMutation = true,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPut("/vaults/${vaultId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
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
    suspend fun list(vaultId: Long, options: ListVaultsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Vault> {
        val info = OperationInfo(
            service = "Vaults",
            operation = "ListVaults",
            resourceType = "vault",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options.page,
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
    suspend fun list(vaultId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Vault> =
        list(vaultId, ListVaultsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Create a new vault (subfolder) in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(vaultId: Long, body: CreateVaultBody, requestOptions: RequestOptions = RequestOptions.Default): Vault {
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
