package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for CardColumns operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CardColumnsService(client: AccountClient) : BaseService(client) {

    /**
     * Set the color of a column
     * @param bucketId The bucket ID
     * @param columnId The column ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun setColor(bucketId: Long, columnId: Long, body: SetCardColumnColorBody, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "SetCardColumnColor",
            resourceType = "card_column_color",
            isMutation = true,
            projectId = bucketId,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpPut("/buckets/${bucketId}/card_tables/columns/${columnId}/color.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("color", kotlinx.serialization.json.JsonPrimitive(body.color))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Enable on-hold section in a column
     * @param bucketId The bucket ID
     * @param columnId The column ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun enableOnHold(bucketId: Long, columnId: Long, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "EnableCardColumnOnHold",
            resourceType = "card_column_on_hold",
            isMutation = true,
            projectId = bucketId,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/card_tables/columns/${columnId}/on_hold.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Disable on-hold section in a column
     * @param bucketId The bucket ID
     * @param columnId The column ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun disableOnHold(bucketId: Long, columnId: Long, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "DisableCardColumnOnHold",
            resourceType = "card_column_on_hold",
            isMutation = true,
            projectId = bucketId,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpDelete("/buckets/${bucketId}/card_tables/columns/${columnId}/on_hold.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Get a card column by ID
     * @param columnId The column ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(columnId: Long, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "GetCardColumn",
            resourceType = "card_column",
            isMutation = false,
            projectId = null,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpGet("/card_tables/columns/${columnId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Update an existing column
     * @param columnId The column ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(columnId: Long, body: UpdateCardColumnBody, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "UpdateCardColumn",
            resourceType = "card_column",
            isMutation = true,
            projectId = null,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpPut("/card_tables/columns/${columnId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Subscribe to a card column (watch for changes)
     * @param columnId The column ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun subscribeToColumn(columnId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "SubscribeToCardColumn",
            resourceType = "to_card_column",
            isMutation = true,
            projectId = null,
            resourceId = columnId,
        )
        request(info, requestOptions, {
            httpPost("/card_tables/lists/${columnId}/subscription.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Unsubscribe from a card column (stop watching for changes)
     * @param columnId The column ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unsubscribeFromColumn(columnId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "UnsubscribeFromCardColumn",
            resourceType = "from_card_column",
            isMutation = true,
            projectId = null,
            resourceId = columnId,
        )
        request(info, requestOptions, {
            httpDelete("/card_tables/lists/${columnId}/subscription.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Create a column in a card table
     * @param cardTableId The card table ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(cardTableId: Long, body: CreateCardColumnBody, requestOptions: RequestOptions = RequestOptions.Default): CardColumn {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "CreateCardColumn",
            resourceType = "card_column",
            isMutation = true,
            projectId = null,
            resourceId = cardTableId,
        )
        return request(info, requestOptions, {
            httpPost("/card_tables/${cardTableId}/columns.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardColumn>(body)
        }
    }

    /**
     * Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.
     * @param cardTableId The card table ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun move(cardTableId: Long, body: MoveCardColumnBody, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "CardColumns",
            operation = "MoveCardColumn",
            resourceType = "card_column",
            isMutation = true,
            projectId = null,
            resourceId = cardTableId,
        )
        request(info, requestOptions, {
            httpPost("/card_tables/${cardTableId}/moves.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("source_id", kotlinx.serialization.json.JsonPrimitive(body.sourceId))
                put("target_id", kotlinx.serialization.json.JsonPrimitive(body.targetId))
                body.position?.let { put("position", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }
}
