package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The TodolistGroups surface as an interface, for injecting a test double.
 *
 * Depend on [TodolistGroupsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TodolistGroupsApi {
    /**
     * Set a to-do list group's color, and optionally its name, on the group's own route.
     * @param bucketId The project that holds the group.
     * @param todolistId The to-do list that holds the group.
     * @param groupId The group ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(bucketId: Long, todolistId: Long, groupId: Long, body: UpdateTodolistGroupBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TodolistGroupsApi.update is not faked: override it in your fake")

    /**
     * Reposition a to-do list group within its list, or move it to another list in the same project with `parent_id`
     * @param groupId The group ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reposition(groupId: Long, body: RepositionTodolistGroupBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodolistGroupsApi.reposition is not faked: override it in your fake")

    /**
     * List groups in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(todolistId: Long, options: ListTodolistGroupsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Todolist> =
        throw NotImplementedError("TodolistGroupsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListTodolistGroupsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(todolistId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Todolist> =
        list(todolistId, ListTodolistGroupsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List groups in a todolist — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param todolistId The todolist ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(todolistId: Long, options: ListTodolistGroupsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Todolist> =
        throw NotImplementedError("TodolistGroupsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new group in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(todolistId: Long, body: CreateTodolistGroupBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TodolistGroupsApi.create is not faked: override it in your fake")

    /**
     * Ungroup a to-do list group: move its to-dos into the list that holds it and trash the now-empty group.
     * @param todolistId The to-do list that holds the group.
     * @param groupId The group ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun ungroupTodolistGroup(todolistId: Long, groupId: Long, options: UngroupTodolistGroupOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodolistGroupsApi.ungroupTodolistGroup is not faked: override it in your fake")
}

/**
 * Service for TodolistGroups operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class TodolistGroupsService(client: AccountClient) : BaseService(client), TodolistGroupsApi {

    /**
     * Set a to-do list group's color, and optionally its name, on the group's own route.
     * @param bucketId The project that holds the group.
     * @param todolistId The to-do list that holds the group.
     * @param groupId The group ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(bucketId: Long, todolistId: Long, groupId: Long, body: UpdateTodolistGroupBody, requestOptions: RequestOptions): Todolist {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "UpdateTodolistGroup",
            resourceType = "todolist_group",
            isMutation = true,
            projectId = bucketId,
            resourceId = groupId,
        )
        return request(info, requestOptions, {
            httpPut("/buckets/${bucketId}/todolists/${todolistId}/groups/${groupId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("color", kotlinx.serialization.json.JsonPrimitive(body.color))
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Reposition a to-do list group within its list, or move it to another list in the same project with `parent_id`
     * @param groupId The group ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reposition(groupId: Long, body: RepositionTodolistGroupBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "RepositionTodolistGroup",
            resourceType = "todolist_group",
            isMutation = true,
            projectId = null,
            resourceId = groupId,
        )
        request(info, requestOptions, {
            httpPut("/todolists/groups/${groupId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List groups in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(todolistId: Long, options: ListTodolistGroupsOptions, requestOptions: RequestOptions): ListResult<Todolist> {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "ListTodolistGroups",
            resourceType = "todolist_group",
            isMutation = false,
            projectId = null,
            resourceId = todolistId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/todolists/${todolistId}/groups.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todolist>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListTodolistGroupsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(todolistId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Todolist> =
        list(todolistId, ListTodolistGroupsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List groups in a todolist — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param todolistId The todolist ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(todolistId: Long, options: ListTodolistGroupsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Todolist> {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "ListTodolistGroups",
            resourceType = "todolist_group",
            isMutation = false,
            projectId = null,
            resourceId = todolistId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todolists/${todolistId}/groups.json", requestOptions, {
            httpGet("/todolists/${todolistId}/groups.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todolist>>(body)
        }
    }

    /**
     * Create a new group in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(todolistId: Long, body: CreateTodolistGroupBody, requestOptions: RequestOptions): Todolist {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "CreateTodolistGroup",
            resourceType = "todolist_group",
            isMutation = true,
            projectId = null,
            resourceId = todolistId,
        )
        return request(info, requestOptions, {
            httpPost("/todolists/${todolistId}/groups.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.color?.let { put("color", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * Ungroup a to-do list group: move its to-dos into the list that holds it and trash the now-empty group.
     * @param todolistId The to-do list that holds the group.
     * @param groupId The group ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun ungroupTodolistGroup(todolistId: Long, groupId: Long, options: UngroupTodolistGroupOptions?, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "TodolistGroups",
            operation = "UngroupTodolistGroup",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = groupId,
        )
        val qs = buildQueryString(
            "parent_id" to options?.parentId,
        )
        request(info, requestOptions, {
            httpDelete("/todolists/${todolistId}/groups/${groupId}.json?ungroup=true" + qs.replaceFirst('?', '&'), operationName = info.operation)
        }) { Unit }
    }
}
