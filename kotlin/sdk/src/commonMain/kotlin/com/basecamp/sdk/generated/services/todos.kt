package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Todos surface as an interface, for injecting a test double.
 *
 * Depend on [TodosApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TodosApi {
    /**
     * Create a to-do directly under a project's to-do set, outside any to-do list.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param body Request body
     */
    suspend fun createTodosetTodo(bucketId: Long, todosetId: Long, body: CreateTodosetTodoBody): Todo =
        throw NotImplementedError("TodosApi.createTodosetTodo is not faked: override it in your fake")

    /**
     * List todos in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(todolistId: Long, options: ListTodosOptions? = null): ListResult<Todo> =
        throw NotImplementedError("TodosApi.list is not faked: override it in your fake")

    /**
     * List todos in a todolist — one page.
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
     */
    suspend fun listPage(todolistId: Long, options: ListTodosPageOptions? = null, continuation: String? = null): Page<Todo> =
        throw NotImplementedError("TodosApi.listPage is not faked: override it in your fake")

    /**
     * Create a new todo in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     */
    suspend fun create(todolistId: Long, body: CreateTodoBody): Todo =
        throw NotImplementedError("TodosApi.create is not faked: override it in your fake")

    /**
     * Get a single todo by id
     * @param todoId The todo ID
     */
    suspend fun get(todoId: Long): Todo =
        throw NotImplementedError("TodosApi.get is not faked: override it in your fake")

    /**
     * Replace a todo with a new complete representation.
     * @param todoId The todo ID
     * @param body Request body
     */
    suspend fun replace(todoId: Long, body: ReplaceTodoBody): Todo =
        throw NotImplementedError("TodosApi.replace is not faked: override it in your fake")

    /**
     * Mark a todo as complete
     * @param todoId The todo ID
     */
    suspend fun complete(todoId: Long): Unit =
        throw NotImplementedError("TodosApi.complete is not faked: override it in your fake")

    /**
     * Mark a todo as incomplete
     * @param todoId The todo ID
     */
    suspend fun uncomplete(todoId: Long): Unit =
        throw NotImplementedError("TodosApi.uncomplete is not faked: override it in your fake")

    /**
     * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
     * @param todoId The todo ID
     * @param body Request body
     */
    suspend fun reposition(todoId: Long, body: RepositionTodoBody): Unit =
        throw NotImplementedError("TodosApi.reposition is not faked: override it in your fake")
}

/**
 * Service for Todos operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class TodosService(client: AccountClient) : BaseService(client), TodosApi {

    /**
     * Create a to-do directly under a project's to-do set, outside any to-do list.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param body Request body
     */
    final override suspend fun createTodosetTodo(bucketId: Long, todosetId: Long, body: CreateTodosetTodoBody): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "CreateTodosetTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = bucketId,
            resourceId = todosetId,
        )
        return request(info, {
            httpPost("/buckets/${bucketId}/todosets/${todosetId}/todos.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * List todos in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     */
    final override suspend fun list(todolistId: Long, options: ListTodosOptions?): ListResult<Todo> {
        val info = OperationInfo(
            service = "Todos",
            operation = "ListTodos",
            resourceType = "todo",
            isMutation = false,
            projectId = null,
            resourceId = todolistId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "completed" to options?.completed,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/todolists/${todolistId}/todos.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * List todos in a todolist — one page.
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
     */
    final override suspend fun listPage(todolistId: Long, options: ListTodosPageOptions?, continuation: String?): Page<Todo> {
        val info = OperationInfo(
            service = "Todos",
            operation = "ListTodos",
            resourceType = "todo",
            isMutation = false,
            projectId = null,
            resourceId = todolistId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "completed" to options?.completed,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todolists/${todolistId}/todos.json", {
            httpGet("/todolists/${todolistId}/todos.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * Create a new todo in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     */
    final override suspend fun create(todolistId: Long, body: CreateTodoBody): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "CreateTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todolistId,
        )
        return request(info, {
            httpPost("/todolists/${todolistId}/todos.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Get a single todo by id
     * @param todoId The todo ID
     */
    final override suspend fun get(todoId: Long): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "GetTodo",
            resourceType = "todo",
            isMutation = false,
            projectId = null,
            resourceId = todoId,
        )
        return request(info, {
            httpGet("/todos/${todoId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Replace a todo with a new complete representation.
     * @param todoId The todo ID
     * @param body Request body
     */
    final override suspend fun replace(todoId: Long, body: ReplaceTodoBody): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "ReplaceTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        return request(info, {
            httpPut("/todos/${todoId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Mark a todo as complete
     * @param todoId The todo ID
     */
    final override suspend fun complete(todoId: Long): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "CompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, {
            httpPost("/todos/${todoId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a todo as incomplete
     * @param todoId The todo ID
     */
    final override suspend fun uncomplete(todoId: Long): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "UncompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, {
            httpDelete("/todos/${todoId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
     * @param todoId The todo ID
     * @param body Request body
     */
    final override suspend fun reposition(todoId: Long, body: RepositionTodoBody): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "RepositionTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, {
            httpPut("/todos/${todoId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }
}
