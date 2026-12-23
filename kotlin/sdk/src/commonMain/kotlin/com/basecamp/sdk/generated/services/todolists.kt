package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Todolists surface as an interface, for injecting a test double.
 *
 * Depend on [TodolistsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TodolistsApi {
    /**
     * Get a single todolist or todolist group by id
     * @param id The id
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(id: Long, options: GetTodolistOrGroupOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TodolistsApi.get is not faked: override it in your fake")

    /**
     * Replace a todolist (or todolist group) with a new complete representation.
     * @param id The id
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun replace(id: Long, body: UpdateTodolistOrGroupBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TodolistsApi.replace is not faked: override it in your fake")

    /**
     * Reposition a to-do list within its to-do set, or move it under another parent in the same project.
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reposition(todolistId: Long, body: RepositionTodolistBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodolistsApi.reposition is not faked: override it in your fake")

    /**
     * List todolists in a todoset
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(todosetId: Long, options: ListTodolistsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Todolist> =
        throw NotImplementedError("TodolistsApi.list is not faked: override it in your fake")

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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(todosetId: Long, options: ListTodolistsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Todolist> =
        throw NotImplementedError("TodolistsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new todolist in a todoset
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(todosetId: Long, body: CreateTodolistBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TodolistsApi.create is not faked: override it in your fake")
}

/**
 * Service for Todolists operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class TodolistsService(client: AccountClient) : BaseService(client), TodolistsApi {

    /**
     * Get a single todolist or todolist group by id
     * @param id The id
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(id: Long, options: GetTodolistOrGroupOptions?, requestOptions: RequestOptions): Todolist {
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
        return request(info, requestOptions, {
            httpGet("/todolists/${id}.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Replace a todolist (or todolist group) with a new complete representation.
     * @param id The id
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun replace(id: Long, body: UpdateTodolistOrGroupBody, requestOptions: RequestOptions): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "UpdateTodolistOrGroup",
            resourceType = "todolist_or_group",
            isMutation = true,
            projectId = null,
            resourceId = id,
        )
        return request(info, requestOptions, {
            httpPut("/todolists/${id}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                put("description", kotlinx.serialization.json.JsonPrimitive((body.description ?: "")))
                body.trackTodolist?.let { put("track_todolist", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * [replace], sending only the members [body] sets: no explicit clears and
     * no required member. The SDK's update and edit composites send through it.
     */
    internal suspend fun replacePartial(id: Long, body: UpdateTodolistOrGroupPartialBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "UpdateTodolistOrGroup",
            resourceType = "todolist_or_group",
            isMutation = true,
            projectId = null,
            resourceId = id,
        )
        return request(info, requestOptions, {
            httpPut("/todolists/${id}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.trackTodolist?.let { put("track_todolist", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Reposition a to-do list within its to-do set, or move it under another parent in the same project.
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun reposition(todolistId: Long, body: RepositionTodolistBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Todolists",
            operation = "RepositionTodolist",
            resourceType = "todolist",
            isMutation = true,
            projectId = null,
            resourceId = todolistId,
        )
        request(info, requestOptions, {
            httpPut("/todosets/todolists/${todolistId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
                body.showCompleted?.let { put("show_completed", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List todolists in a todoset
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(todosetId: Long, options: ListTodolistsOptions?, requestOptions: RequestOptions): ListResult<Todolist> {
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
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(todosetId: Long, options: ListTodolistsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Todolist> {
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
        return requestPage(info, continuation, "/todosets/${todosetId}/todolists.json", requestOptions, {
            httpGet("/todosets/${todosetId}/todolists.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todolist>>(body)
        }
    }

    /**
     * Create a new todolist in a todoset
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(todosetId: Long, body: CreateTodolistBody, requestOptions: RequestOptions): Todolist {
        val info = OperationInfo(
            service = "Todolists",
            operation = "CreateTodolist",
            resourceType = "todolist",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpPost("/todosets/${todosetId}/todolists.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.trackTodolist?.let { put("track_todolist", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }
}
