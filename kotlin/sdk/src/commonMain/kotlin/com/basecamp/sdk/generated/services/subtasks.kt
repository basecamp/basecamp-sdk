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
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(recordingId: Long, options: ListSubtasksOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Subtask> =
        throw NotImplementedError("SubtasksApi.list is not faked: override it in your fake")

    /**
     * List a recording's subtasks, in position order — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(recordingId: Long, options: ListSubtasksPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Subtask> =
        throw NotImplementedError("SubtasksApi.listPage is not faked: override it in your fake")

    /**
     * Create a subtask under a to-do or a card
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(recordingId: Long, body: CreateSubtaskBody, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("SubtasksApi.create is not faked: override it in your fake")

    /**
     * Get a subtask by ID
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(subtaskId: Long, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("SubtasksApi.get is not faked: override it in your fake")

    /**
     * Update a subtask
     * @param subtaskId The subtask ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(subtaskId: Long, body: UpdateSubtaskBody, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("SubtasksApi.update is not faked: override it in your fake")

    /**
     * Delete a subtask
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(subtaskId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubtasksApi.delete is not faked: override it in your fake")

    /**
     * Mark a subtask as completed
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun complete(subtaskId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubtasksApi.complete is not faked: override it in your fake")

    /**
     * Mark a subtask as completed
     *
     * Sent to a server-provided [SubtaskCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The SubtaskCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun completeByLink(link: SubtaskCompletionLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubtasksApi.completeByLink is not faked: override it in your fake")

    /**
     * Mark a subtask as not completed
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uncomplete(subtaskId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubtasksApi.uncomplete is not faked: override it in your fake")

    /**
     * Mark a subtask as not completed
     *
     * Sent to a server-provided [SubtaskCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The SubtaskCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uncompleteByLink(link: SubtaskCompletionLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("SubtasksApi.uncompleteByLink is not faked: override it in your fake")

    /**
     * Move a subtask to a new position among its siblings
     * @param subtaskId The subtask ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reposition(subtaskId: Long, body: RepositionSubtaskBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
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
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(recordingId: Long, options: ListSubtasksOptions?, requestOptions: RequestOptions): ListResult<Subtask> {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "ListSubtasks",
            resourceType = "subtask",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/recordings/${recordingId}/subtasks.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Subtask>>(body)
        }
    }

    /**
     * List a recording's subtasks, in position order — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(recordingId: Long, options: ListSubtasksPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Subtask> {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "ListSubtasks",
            resourceType = "subtask",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/recordings/${recordingId}/subtasks.json", requestOptions, {
            httpGet("/recordings/${recordingId}/subtasks.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Subtask>>(body)
        }
    }

    /**
     * Create a subtask under a to-do or a card
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(recordingId: Long, body: CreateSubtaskBody, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "CreateSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(subtaskId: Long, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "GetSubtask",
            resourceType = "subtask",
            isMutation = false,
            projectId = null,
            resourceId = subtaskId,
        )
        return request(info, requestOptions, {
            httpGet("/subtasks/${subtaskId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Update a subtask
     * @param subtaskId The subtask ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(subtaskId: Long, body: UpdateSubtaskBody, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "UpdateSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        return request(info, requestOptions, {
            httpPut("/subtasks/${subtaskId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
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
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(subtaskId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "DeleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, requestOptions, {
            httpDelete("/subtasks/${subtaskId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as completed
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun complete(subtaskId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "CompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, requestOptions, {
            httpPost("/subtasks/${subtaskId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as completed
     *
     * Sent to a server-provided [SubtaskCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The SubtaskCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun completeByLink(link: SubtaskCompletionLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "SubtaskCompletion", "subtasks/*/completion")
        val info = OperationInfo(
            service = "Subtasks",
            operation = "CompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as not completed
     * @param subtaskId The subtask ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun uncomplete(subtaskId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "UncompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, requestOptions, {
            httpDelete("/subtasks/${subtaskId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a subtask as not completed
     *
     * Sent to a server-provided [SubtaskCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The SubtaskCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun uncompleteByLink(link: SubtaskCompletionLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "SubtaskCompletion", "subtasks/*/completion")
        val info = OperationInfo(
            service = "Subtasks",
            operation = "UncompleteSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Move a subtask to a new position among its siblings
     * @param subtaskId The subtask ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reposition(subtaskId: Long, body: RepositionSubtaskBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Subtasks",
            operation = "RepositionSubtask",
            resourceType = "subtask",
            isMutation = true,
            projectId = null,
            resourceId = subtaskId,
        )
        request(info, requestOptions, {
            httpPut("/subtasks/${subtaskId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }
}
