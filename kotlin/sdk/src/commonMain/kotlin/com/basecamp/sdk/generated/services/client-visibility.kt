package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The ClientVisibility surface as an interface, for injecting a test double.
 *
 * Depend on [ClientVisibilityApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ClientVisibilityApi {
    /**
     * Set client visibility for a recording
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun setVisibility(recordingId: Long, body: SetClientVisibilityBody, requestOptions: RequestOptions = RequestOptions.Default): Recording =
        throw NotImplementedError("ClientVisibilityApi.setVisibility is not faked: override it in your fake")
}

/**
 * Service for ClientVisibility operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientVisibilityService(client: AccountClient) : BaseService(client), ClientVisibilityApi {

    /**
     * Set client visibility for a recording
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun setVisibility(recordingId: Long, body: SetClientVisibilityBody, requestOptions: RequestOptions): Recording {
        val info = OperationInfo(
            service = "ClientVisibility",
            operation = "SetClientVisibility",
            resourceType = "client_visibility",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPut("/recordings/${recordingId}/client_visibility.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(body.visibleToClients))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Recording>(body)
        }
    }
}
