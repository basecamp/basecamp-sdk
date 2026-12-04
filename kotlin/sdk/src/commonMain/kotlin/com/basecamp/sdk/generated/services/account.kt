package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Account operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class AccountService(client: AccountClient) : BaseService(client) {

    /**
     * Get the account for the current access token
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun account(requestOptions: RequestOptions = RequestOptions.Default): JsonElement {
        val info = OperationInfo(
            service = "Account",
            operation = "GetAccount",
            resourceType = "account",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/account.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Upload or replace the account logo.
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateAccountLogo(data: ByteArray, filename: String, contentType: String, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Account",
            operation = "UpdateAccountLogo",
            resourceType = "account_logo",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPutMultipart("/account/logo.json", "logo", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the account logo. Only administrators and account owners can use this endpoint.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun removeAccountLogo(requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Account",
            operation = "RemoveAccountLogo",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/account/logo.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Rename the current account. Only account owners can use this endpoint.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateAccountName(body: UpdateAccountNameBody, requestOptions: RequestOptions = RequestOptions.Default): JsonElement {
        val info = OperationInfo(
            service = "Account",
            operation = "UpdateAccountName",
            resourceType = "account_name",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/account/name.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }
}
