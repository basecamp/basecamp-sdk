package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Subtasks surface as an interface, for injecting a test double.
 *
 * Depend on [SubtasksApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface SubtasksApi {
    /**
     * List a recording's subtasks, in position order
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(recordingId: Long, options: ListSubtasksOptions? = null): ListResult<Subtask> =
        throw NotImplementedError("SubtasksApi.list is not faked: override it in your fake")

    /**
     * Create a subtask under a to-do or a card
     * @param recordingId The recording ID
     * @param body Request body
     */
    suspend fun create(recordingId: Long, body: CreateSubtaskBody): Subtask =
        throw NotImplementedError("SubtasksApi.create is not faked: override it in your fake")

    /**
     * Get a subtask by ID
     * @param subtaskId The subtask ID
     */
    suspend fun get(subtaskId: Long): Subtask =
        throw NotImplementedError("SubtasksApi.get is not faked: override it in your fake")

    /**
     * Update a subtask
     * @param subtaskId The subtask ID
     * @param body Request body
     */
    suspend fun update(subtaskId: Long, body: UpdateSubtaskBody): Subtask =
        throw NotImplementedError("SubtasksApi.update is not faked: override it in your fake")

    /**
     * Delete a subtask
     * @param subtaskId The subtask ID
     */
    suspend fun delete(subtaskId: Long): Unit =
        throw NotImplementedError("SubtasksApi.delete is not faked: override it in your fake")

    /**
     * Mark a subtask as completed
     * @param subtaskId The subtask ID
     */
    suspend fun complete(subtaskId: Long): Unit =
        throw NotImplementedError("SubtasksApi.complete is not faked: override it in your fake")

    /**
     * Mark a subtask as not completed
     * @param subtaskId The subtask ID
     */
    suspend fun uncomplete(subtaskId: Long): Unit =
        throw NotImplementedError("SubtasksApi.uncomplete is not faked: override it in your fake")

    /**
     * Move a subtask to a new position among its siblings
     * @param subtaskId The subtask ID
     * @param body Request body
     */
    suspend fun reposition(subtaskId: Long, body: RepositionSubtaskBody): Unit =
        throw NotImplementedError("SubtasksApi.reposition is not faked: override it in your fake")
}

/**
 * Service for Subtasks operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class SubtasksService(client: AccountClient) : BaseService(client), SubtasksApi {

    /**
     * List a recording's subtasks, in position order
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(recordingId: Long, options: ListSubtasksOptions?): ListResult<Subtask> {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "ListSubtasks",
            resourceType = "subtask",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page,
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/recordings/${recordingId}/subtasks.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Subtask>>(body)
        }
    }

    /**
     * Create a subtask under a to-do or a card
     * @param recordingId The recording ID
     * @param body Request body
     */
    override suspend fun create(recordingId: Long, body: CreateSubtaskBody): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "CreateSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpPost("/recordings/${recordingId}/subtasks.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Get a subtask by ID
     * @param subtaskId The subtask ID
     */
    override suspend fun get(subtaskId: Long): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "GetSubtask",
            resourceType = "subtask",
            isMutation = false,
            projectId = null,
            resourceId = subtaskId,
        )
        return request(info, {
            httpGet("/subtasks/${subtaskId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Update a subtask
     * @param subtaskId The subtask ID
     * @param body Request body
     */
    override suspend fun update(subtaskId: Long, body: UpdateSubtaskBody): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "UpdateSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        return request(info, {
            httpPut("/subtasks/${subtaskId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Delete a subtask
     * @param subtaskId The subtask ID
     */
    override suspend fun delete(subtaskId: Long): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "DeleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, {
            httpDelete("/subtasks/${subtaskId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as completed
     * @param subtaskId The subtask ID
     */
    override suspend fun complete(subtaskId: Long): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "CompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, {
            httpPost("/subtasks/${subtaskId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as not completed
     * @param subtaskId The subtask ID
     */
    override suspend fun uncomplete(subtaskId: Long): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "UncompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, {
            httpDelete("/subtasks/${subtaskId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Move a subtask to a new position among its siblings
     * @param subtaskId The subtask ID
     * @param body Request body
     */
    override suspend fun reposition(subtaskId: Long, body: RepositionSubtaskBody): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "RepositionSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, {
            httpPut("/subtasks/${subtaskId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }
}
