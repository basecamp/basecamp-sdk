package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The CardTables surface as an interface, for injecting a test double.
 *
 * Depend on [CardTablesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CardTablesApi {
    /**
     * Get a card table by ID
     * @param cardTableId The card table ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(cardTableId: Long, requestOptions: RequestOptions = RequestOptions.Default): CardTable =
        throw NotImplementedError("CardTablesApi.get is not faked: override it in your fake")
}

/**
 * Service for CardTables operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CardTablesService(client: AccountClient) : BaseService(client), CardTablesApi {

    /**
     * Get a card table by ID
     * @param cardTableId The card table ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(cardTableId: Long, requestOptions: RequestOptions): CardTable {
        val info = OperationInfo(
            service = "CardTables",
            operation = "GetCardTable",
            resourceType = "card_table",
            isMutation = false,
            projectId = null,
            resourceId = cardTableId,
        )
        return request(info, requestOptions, {
            httpGet("/card_tables/${cardTableId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardTable>(body)
        }
    }
}
