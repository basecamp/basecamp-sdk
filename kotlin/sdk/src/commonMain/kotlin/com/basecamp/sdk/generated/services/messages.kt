package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Messages operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MessagesService(client: AccountClient) : BaseService(client) {

    /**
     * List messages on a message board
     * @param boardId The board ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(boardId: Long, options: ListMessagesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Message> {
        val info = OperationInfo(
            service = "Messages",
            operation = "ListMessages",
            resourceType = "message",
            isMutation = false,
            projectId = null,
            resourceId = boardId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page,
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/message_boards/${boardId}/messages.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Message>>(body)
        }
    }

    /**
     * Create a new message on a message board
     * @param boardId The board ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(boardId: Long, body: CreateMessageBody, requestOptions: RequestOptions = RequestOptions.Default): Message {
        val info = OperationInfo(
            service = "Messages",
            operation = "CreateMessage",
            resourceType = "message",
            isMutation = true,
            projectId = null,
            resourceId = boardId,
        )
        return request(info, requestOptions, {
            httpPost("/message_boards/${boardId}/messages.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("subject", kotlinx.serialization.json.JsonPrimitive(body.subject))
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.status?.let { put("status", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.categoryId?.let { put("category_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Message>(body)
        }
    }

    /**
     * Get a single message by id
     * @param messageId The message ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(messageId: Long, requestOptions: RequestOptions = RequestOptions.Default): Message {
        val info = OperationInfo(
            service = "Messages",
            operation = "GetMessage",
            resourceType = "message",
            isMutation = false,
            projectId = null,
            resourceId = messageId,
        )
        return request(info, requestOptions, {
            httpGet("/messages/${messageId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Message>(body)
        }
    }

    /**
     * Update an existing message
     * @param messageId The message ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(messageId: Long, body: UpdateMessageBody, requestOptions: RequestOptions = RequestOptions.Default): Message {
        val info = OperationInfo(
            service = "Messages",
            operation = "UpdateMessage",
            resourceType = "message",
            isMutation = true,
            projectId = null,
            resourceId = messageId,
        )
        return request(info, requestOptions, {
            httpPut("/messages/${messageId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.subject?.let { put("subject", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.status?.let { put("status", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.categoryId?.let { put("category_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Message>(body)
        }
    }

    /**
     * Pin a message to the top of the message board
     * @param messageId The message ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun pin(messageId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Messages",
            operation = "PinMessage",
            resourceType = "message",
            isMutation = true,
            projectId = null,
            resourceId = messageId,
        )
        request(info, requestOptions, {
            httpPost("/recordings/${messageId}/pin.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Unpin a message from the message board
     * @param messageId The message ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unpin(messageId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Messages",
            operation = "UnpinMessage",
            resourceType = "message",
            isMutation = true,
            projectId = null,
            resourceId = messageId,
        )
        request(info, requestOptions, {
            httpDelete("/recordings/${messageId}/pin.json", operationName = info.operation)
        }) { Unit }
    }
}
