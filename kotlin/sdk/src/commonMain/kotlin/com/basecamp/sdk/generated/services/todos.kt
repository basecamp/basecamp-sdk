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
     * List the to-dos directly under a project's to-do set, outside any to-do list (loose to-dos).
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listTodosetTodos(bucketId: Long, todosetId: Long, options: ListTodosetTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Todo> =
        throw NotImplementedError("TodosApi.listTodosetTodos is not faked: override it in your fake")

    /**
     * List the to-dos directly under a project's to-do set, outside any to-do list (loose to-dos). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listTodosetTodos] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listTodosetTodosPage(bucketId: Long, todosetId: Long, options: ListTodosetTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Todo> =
        throw NotImplementedError("TodosApi.listTodosetTodosPage is not faked: override it in your fake")

    /**
     * Create a to-do directly under a project's to-do set, outside any to-do list.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createTodosetTodo(bucketId: Long, todosetId: Long, body: CreateTodosetTodoBody, requestOptions: RequestOptions = RequestOptions.Default): Todo =
        throw NotImplementedError("TodosApi.createTodosetTodo is not faked: override it in your fake")

    /**
     * List todos in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(todolistId: Long, options: ListTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Todo> =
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(todolistId: Long, options: ListTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Todo> =
        throw NotImplementedError("TodosApi.listPage is not faked: override it in your fake")

    /**
     * Create a new todo in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(todolistId: Long, body: CreateTodoBody, requestOptions: RequestOptions = RequestOptions.Default): Todo =
        throw NotImplementedError("TodosApi.create is not faked: override it in your fake")

    /**
     * Get a single todo by id, even one in the trash: its `status` is then `trashed`.
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(todoId: Long, requestOptions: RequestOptions = RequestOptions.Default): Todo =
        throw NotImplementedError("TodosApi.get is not faked: override it in your fake")

    /**
     * Replace a todo with a new complete representation.
     * @param todoId The todo ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun replace(todoId: Long, body: ReplaceTodoBody, requestOptions: RequestOptions = RequestOptions.Default): Todo =
        throw NotImplementedError("TodosApi.replace is not faked: override it in your fake")

    /**
     * Mark a todo as complete
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun complete(todoId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodosApi.complete is not faked: override it in your fake")

    /**
     * Mark a todo as complete
     *
     * Sent to a server-provided [TodoCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The TodoCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun completeByLink(link: TodoCompletionLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodosApi.completeByLink is not faked: override it in your fake")

    /**
     * Mark a todo as incomplete
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uncomplete(todoId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodosApi.uncomplete is not faked: override it in your fake")

    /**
     * Mark a todo as incomplete
     *
     * Sent to a server-provided [TodoCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The TodoCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uncompleteByLink(link: TodoCompletionLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodosApi.uncompleteByLink is not faked: override it in your fake")

    /**
     * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
     * @param todoId The todo ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reposition(todoId: Long, body: RepositionTodoBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TodosApi.reposition is not faked: override it in your fake")
}

/**
 * Service for Todos operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class TodosService(client: AccountClient) : BaseService(client), TodosApi {

    /**
     * List the to-dos directly under a project's to-do set, outside any to-do list (loose to-dos).
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun listTodosetTodos(bucketId: Long, todosetId: Long, options: ListTodosetTodosOptions?, requestOptions: RequestOptions): ListResult<Todo> {
        val info = OperationInfo(
            service = "Todos",
            operation = "ListTodosetTodos",
            resourceType = "todo",
            isMutation = false,
            projectId = bucketId,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "completed" to options?.completed,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/buckets/${bucketId}/todosets/${todosetId}/todos.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * List the to-dos directly under a project's to-do set, outside any to-do list (loose to-dos). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listTodosetTodos] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listTodosetTodosPage(bucketId: Long, todosetId: Long, options: ListTodosetTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Todo> {
        val info = OperationInfo(
            service = "Todos",
            operation = "ListTodosetTodos",
            resourceType = "todo",
            isMutation = false,
            projectId = bucketId,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "completed" to options?.completed,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/todosets/${todosetId}/todos.json", requestOptions, {
            httpGet("/buckets/${bucketId}/todosets/${todosetId}/todos.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * Create a to-do directly under a project's to-do set, outside any to-do list.
     * @param bucketId The bucket ID
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun createTodosetTodo(bucketId: Long, todosetId: Long, body: CreateTodosetTodoBody, requestOptions: RequestOptions): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "CreateTodosetTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = bucketId,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/todosets/${todosetId}/todos.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.repetitionScheduleAttributes?.let { put("repetition_schedule_attributes", it) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * List todos in a todolist
     * @param todolistId The todolist ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(todolistId: Long, options: ListTodosOptions?, requestOptions: RequestOptions): ListResult<Todo> {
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
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(todolistId: Long, options: ListTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Todo> {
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
        return requestPage(info, continuation, "/todolists/${todolistId}/todos.json", requestOptions, {
            httpGet("/todolists/${todolistId}/todos.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * Create a new todo in a todolist
     * @param todolistId The todolist ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(todolistId: Long, body: CreateTodoBody, requestOptions: RequestOptions): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "CreateTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todolistId,
        )
        return request(info, requestOptions, {
            httpPost("/todolists/${todolistId}/todos.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.repetitionScheduleAttributes?.let { put("repetition_schedule_attributes", it) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Get a single todo by id, even one in the trash: its `status` is then `trashed`.
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(todoId: Long, requestOptions: RequestOptions): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "GetTodo",
            resourceType = "todo",
            isMutation = false,
            projectId = null,
            resourceId = todoId,
        )
        return request(info, requestOptions, {
            httpGet("/todos/${todoId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Replace a todo with a new complete representation.
     * @param todoId The todo ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun replace(todoId: Long, body: ReplaceTodoBody, requestOptions: RequestOptions): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "ReplaceTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        return request(info, requestOptions, {
            httpPut("/todos/${todoId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                put("description", kotlinx.serialization.json.JsonPrimitive((body.description ?: "")))
                put("assignee_ids", kotlinx.serialization.json.JsonArray((body.assigneeIds ?: emptyList()).map { kotlinx.serialization.json.JsonPrimitive(it) }))
                put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray((body.completionSubscriberIds ?: emptyList()).map { kotlinx.serialization.json.JsonPrimitive(it) }))
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                put("due_on", kotlinx.serialization.json.JsonPrimitive((body.dueOn ?: body.startsOn ?: "")))
                put("starts_on", kotlinx.serialization.json.JsonPrimitive((body.startsOn ?: "")))
                body.repetitionScheduleAttributes?.let { put("repetition_schedule_attributes", it) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * [replace], sending only the members [body] sets: no explicit clears and
     * no required member. The SDK's update and edit composites send through it.
     */
    internal suspend fun replacePartial(todoId: Long, body: ReplaceTodoPartialBody, requestOptions: RequestOptions = RequestOptions.Default): Todo {
        val info = OperationInfo(
            service = "Todos",
            operation = "ReplaceTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        return request(info, requestOptions, {
            httpPut("/todos/${todoId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.completionSubscriberIds?.let { put("completion_subscriber_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsOn?.let { put("starts_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.repetitionScheduleAttributes?.let { put("repetition_schedule_attributes", it) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todo>(body)
        }
    }

    /**
     * Mark a todo as complete
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun complete(todoId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "CompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, requestOptions, {
            httpPost("/todos/${todoId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a todo as complete
     *
     * Sent to a server-provided [TodoCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The TodoCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun completeByLink(link: TodoCompletionLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "TodoCompletion", "todos/*/completion")
        val info = OperationInfo(
            service = "Todos",
            operation = "CompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a todo as incomplete
     * @param todoId The todo ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun uncomplete(todoId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "UncompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, requestOptions, {
            httpDelete("/todos/${todoId}/completion.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark a todo as incomplete
     *
     * Sent to a server-provided [TodoCompletionLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The TodoCompletion link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun uncompleteByLink(link: TodoCompletionLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "TodoCompletion", "todos/*/completion")
        val info = OperationInfo(
            service = "Todos",
            operation = "UncompleteTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
     * @param todoId The todo ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun reposition(todoId: Long, body: RepositionTodoBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Todos",
            operation = "RepositionTodo",
            resourceType = "todo",
            isMutation = true,
            projectId = null,
            resourceId = todoId,
        )
        request(info, requestOptions, {
            httpPut("/todos/${todoId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }
}
