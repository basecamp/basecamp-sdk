package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Todolists operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class TodolistsService(client: AccountClient) : BaseService(client) {

    /**
     * Get a single todolist or todolist group by id
     * @param id The id
     * @param options Optional query parameters and pagination control
     */
    suspend fun get(id: Long, options: GetTodolistOrGroupOptions? = null): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "GetTodolistOrGroup",
            resourceType = "todolist_or_group",
            isMutation = false,
            projectId = null,
            resourceId = id,
        )
        val qs = buildQueryString(
            "expanded" to options?.expanded,
        )
        return request(info, {
            httpGet("/todolists/${id}" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Replace a todolist (or todolist group) with a new complete representation.
     * @param id The id
     * @param body Request body
     */
    suspend fun replace(id: Long, body: UpdateTodolistOrGroupBody): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "UpdateTodolistOrGroup",
            resourceType = "todolist_or_group",
            isMutation = true,
            projectId = null,
            resourceId = id,
        )
        return request(info, {
            httpPut("/todolists/${id}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Reposition a to-do list within its to-do set.
     * @param todolistId The todolist ID
     * @param body Request body
     */
    suspend fun reposition(todolistId: Long, body: RepositionTodolistBody): Unit {
        val info = OperationInfo(
            service = "Todolists",
            operation = "RepositionTodolist",
            resourceType = "todolist",
            isMutation = true,
            projectId = null,
            resourceId = todolistId,
        )
        request(info, {
            httpPut("/todosets/todolists/${todolistId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List todolists in a todoset
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(todosetId: Long, options: ListTodolistsOptions? = null): ListResult<Todolist> {
        val info = OperationInfo(
            service = "Todolists",
            operation = "ListTodolists",
            resourceType = "todolist",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/todosets/${todosetId}/todolists.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todolist>>(body)
        }
    }

    /**
     * List todolists in a todoset — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param todosetId The todoset ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listPage(todosetId: Long, options: ListTodolistsPageOptions? = null, continuation: String? = null): Page<Todolist> {
        val info = OperationInfo(
            service = "Todolists",
            operation = "ListTodolists",
            resourceType = "todolist",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todosets/${todosetId}/todolists.json", {
            httpGet("/todosets/${todosetId}/todolists.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todolist>>(body)
        }
    }

    /**
     * Create a new todolist in a todoset
     * @param todosetId The todoset ID
     * @param body Request body
     */
    suspend fun create(todosetId: Long, body: CreateTodolistBody): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "CreateTodolist",
            resourceType = "todolist",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, {
            httpPost("/todosets/${todosetId}/todolists.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }
}
