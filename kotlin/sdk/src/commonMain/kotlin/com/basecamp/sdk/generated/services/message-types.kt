package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MessageTypes surface as an interface, for injecting a test double.
 *
 * Depend on [MessageTypesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MessageTypesApi {
    /**
     * List message types in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(bucketId: Long, options: PaginationOptions? = null): ListResult<MessageType> =
        throw NotImplementedError("MessageTypesApi.list is not faked: override it in your fake")

    /**
     * List message types in a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listPage(bucketId: Long, continuation: String? = null): Page<MessageType> =
        throw NotImplementedError("MessageTypesApi.listPage is not faked: override it in your fake")

    /**
     * Create a new message type in a project
     * @param bucketId The bucket ID
     * @param body Request body
     */
    suspend fun create(bucketId: Long, body: CreateMessageTypeBody): MessageType =
        throw NotImplementedError("MessageTypesApi.create is not faked: override it in your fake")

    /**
     * Get a single message type by id
     * @param bucketId The bucket ID
     * @param typeId The type ID
     */
    suspend fun get(bucketId: Long, typeId: Long): MessageType =
        throw NotImplementedError("MessageTypesApi.get is not faked: override it in your fake")

    /**
     * Update an existing message type
     * @param bucketId The bucket ID
     * @param typeId The type ID
     * @param body Request body
     */
    suspend fun update(bucketId: Long, typeId: Long, body: UpdateMessageTypeBody): MessageType =
        throw NotImplementedError("MessageTypesApi.update is not faked: override it in your fake")

    /**
     * Delete a message type
     * @param bucketId The bucket ID
     * @param typeId The type ID
     */
    suspend fun delete(bucketId: Long, typeId: Long): Unit =
        throw NotImplementedError("MessageTypesApi.delete is not faked: override it in your fake")
}

/**
 * Service for MessageTypes operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MessageTypesService(client: AccountClient) : BaseService(client), MessageTypesApi {

    /**
     * List message types in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(bucketId: Long, options: PaginationOptions?): ListResult<MessageType> {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "ListMessageTypes",
            resourceType = "message_type",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        return requestPaginated(info, options, {
            httpGet("/buckets/${bucketId}/categories.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MessageType>>(body)
        }
    }

    /**
     * List message types in a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listPage(bucketId: Long, continuation: String?): Page<MessageType> {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "ListMessageTypes",
            resourceType = "message_type",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/categories.json", {
            httpGet("/buckets/${bucketId}/categories.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MessageType>>(body)
        }
    }

    /**
     * Create a new message type in a project
     * @param bucketId The bucket ID
     * @param body Request body
     */
    override suspend fun create(bucketId: Long, body: CreateMessageTypeBody): MessageType {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "CreateMessageType",
            resourceType = "message_type",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        return request(info, {
            httpPost("/buckets/${bucketId}/categories.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                put("icon", kotlinx.serialization.json.JsonPrimitive(body.icon))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<MessageType>(body)
        }
    }

    /**
     * Get a single message type by id
     * @param bucketId The bucket ID
     * @param typeId The type ID
     */
    override suspend fun get(bucketId: Long, typeId: Long): MessageType {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "GetMessageType",
            resourceType = "message_type",
            isMutation = false,
            projectId = bucketId,
            resourceId = typeId,
        )
        return request(info, {
            httpGet("/buckets/${bucketId}/categories/${typeId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<MessageType>(body)
        }
    }

    /**
     * Update an existing message type
     * @param bucketId The bucket ID
     * @param typeId The type ID
     * @param body Request body
     */
    override suspend fun update(bucketId: Long, typeId: Long, body: UpdateMessageTypeBody): MessageType {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "UpdateMessageType",
            resourceType = "message_type",
            isMutation = true,
            projectId = bucketId,
            resourceId = typeId,
        )
        return request(info, {
            httpPut("/buckets/${bucketId}/categories/${typeId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.icon?.let { put("icon", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<MessageType>(body)
        }
    }

    /**
     * Delete a message type
     * @param bucketId The bucket ID
     * @param typeId The type ID
     */
    override suspend fun delete(bucketId: Long, typeId: Long): Unit {
        val info = OperationInfo(
            service = "MessageTypes",
            operation = "DeleteMessageType",
            resourceType = "message_type",
            isMutation = true,
            projectId = bucketId,
            resourceId = typeId,
        )
        request(info, {
            httpDelete("/buckets/${bucketId}/categories/${typeId}", operationName = info.operation)
        }) { Unit }
    }
}
