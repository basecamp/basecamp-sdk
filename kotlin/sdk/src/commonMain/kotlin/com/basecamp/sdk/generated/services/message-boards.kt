package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MessageBoards surface as an interface, for injecting a test double.
 *
 * Depend on [MessageBoardsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MessageBoardsApi {
    /**
     * Get a message board
     * @param boardId The board ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(boardId: Long, requestOptions: RequestOptions = RequestOptions.Default): MessageBoard =
        throw NotImplementedError("MessageBoardsApi.get is not faked: override it in your fake")
}

/**
 * Service for MessageBoards operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MessageBoardsService(client: AccountClient) : BaseService(client), MessageBoardsApi {

    /**
     * Get a message board
     * @param boardId The board ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(boardId: Long, requestOptions: RequestOptions): MessageBoard {
        val info = OperationInfo(
            service = "MessageBoards",
            operation = "GetMessageBoard",
            resourceType = "message_board",
            isMutation = false,
            projectId = null,
            resourceId = boardId,
        )
        return request(info, requestOptions, {
            httpGet("/message_boards/${boardId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<MessageBoard>(body)
        }
    }
}
