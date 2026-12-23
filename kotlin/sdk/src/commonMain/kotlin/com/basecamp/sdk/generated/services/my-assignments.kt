package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MyAssignments surface as an interface, for injecting a test double.
 *
 * Depend on [MyAssignmentsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MyAssignmentsApi {
    /**
     * List the to-dos and cards the current user assigned to other people that aren't completed or overdue, grouped by project and list in the same shape and order as ListMyAssignmentsByProject.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyAssigningsByProject(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<MyAssignmentProject> =
        throw NotImplementedError("MyAssignmentsApi.listMyAssigningsByProject is not faked: override it in your fake")

    /**
     * List the to-dos and cards the current user assigned to other people that aren't completed or overdue, grouped by project and list in the same shape and order as ListMyAssignmentsByProject. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyAssigningsByProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyAssigningsByProjectPage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<MyAssignmentProject> =
        throw NotImplementedError("MyAssignmentsApi.listMyAssigningsByProjectPage is not faked: override it in your fake")

    /**
     * List the completed to-dos, cards and steps the current user assigned to other people, most recently completed first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyCompletedAssignings(options: ListMyCompletedAssigningsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyCompletedAssignings is not faked: override it in your fake")

    /**
     * List the completed to-dos, cards and steps the current user assigned to other people, most recently completed first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyCompletedAssignings] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyCompletedAssigningsPage is not faked: override it in your fake")

    /**
     * List the overdue to-dos, cards and steps the current user assigned to other people that aren't completed: oldest due date first, then by project name, with the assignments of one list together.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyOverdueAssignings(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyOverdueAssignings is not faked: override it in your fake")

    /**
     * List the overdue to-dos, cards and steps the current user assigned to other people that aren't completed: oldest due date first, then by project name, with the assignments of one list together. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyOverdueAssignings] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyOverdueAssigningsPage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyOverdueAssigningsPage is not faked: override it in your fake")

    /**
     * Get the current user's active assignments grouped into priorities and non_priorities.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myAssignments(requestOptions: RequestOptions = RequestOptions.Default): GetMyAssignmentsResponseContent =
        throw NotImplementedError("MyAssignmentsApi.myAssignments is not faked: override it in your fake")

    /**
     * List the current user's active assignments that aren't in Up Next, grouped as the My Tasks page groups them: by project, then by list.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyAssignmentsByProject(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<MyAssignmentProject> =
        throw NotImplementedError("MyAssignmentsApi.listMyAssignmentsByProject is not faked: override it in your fake")

    /**
     * List the current user's active assignments that aren't in Up Next, grouped as the My Tasks page groups them: by project, then by list. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyAssignmentsByProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyAssignmentsByProjectPage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<MyAssignmentProject> =
        throw NotImplementedError("MyAssignmentsApi.listMyAssignmentsByProjectPage is not faked: override it in your fake")

    /**
     * Get the current user's completed assignments.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myCompletedAssignments(requestOptions: RequestOptions = RequestOptions.Default): List<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.myCompletedAssignments is not faked: override it in your fake")

    /**
     * List the current user's completed assignments, most recently completed first, a page at a time (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyCompletedAssignments(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyCompletedAssignments is not faked: override it in your fake")

    /**
     * List the current user's completed assignments, most recently completed first, a page at a time (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyCompletedAssignments] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyCompletedAssignmentsPage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.listMyCompletedAssignmentsPage is not faked: override it in your fake")

    /**
     * Get the current user's assignments filtered by due date scope.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myDueAssignments(options: GetMyDueAssignmentsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): List<MyAssignment> =
        throw NotImplementedError("MyAssignmentsApi.myDueAssignments is not faked: override it in your fake")

    /**
     * Add a recording to Up Next — the current user's ordered list of prioritized assignments (the priorities returned by GetMyAssignments).
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun prioritizeAssignment(body: PrioritizeAssignmentBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.prioritizeAssignment is not faked: override it in your fake")

    /**
     * Remove a recording from Up Next.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deprioritizeAssignment(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.deprioritizeAssignment is not faked: override it in your fake")

    /**
     * Move an already-prioritized recording to a new 1-based position in Up Next.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reorderUpNext(body: ReorderUpNextBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.reorderUpNext is not faked: override it in your fake")
}

/**
 * Service for MyAssignments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyAssignmentsService(client: AccountClient) : BaseService(client), MyAssignmentsApi {

    /**
     * List the to-dos and cards the current user assigned to other people that aren't completed or overdue, grouped by project and list in the same shape and order as ListMyAssignmentsByProject.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listMyAssigningsByProject(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<MyAssignmentProject> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyAssigningsByProject",
            resourceType = "my_assignings_by_project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/my/assignings/buckets.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignmentProject>>(body)
        }
    }

    /**
     * List the to-dos and cards the current user assigned to other people that aren't completed or overdue, grouped by project and list in the same shape and order as ListMyAssignmentsByProject. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyAssigningsByProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listMyAssigningsByProjectPage(continuation: String?, requestOptions: RequestOptions): Page<MyAssignmentProject> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyAssigningsByProject",
            resourceType = "my_assignings_by_project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/my/assignings/buckets.json", requestOptions, {
            httpGet("/my/assignings/buckets.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignmentProject>>(body)
        }
    }

    /**
     * List the completed to-dos, cards and steps the current user assigned to other people, most recently completed first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listMyCompletedAssignings(options: ListMyCompletedAssigningsOptions?, requestOptions: RequestOptions): ListResult<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyCompletedAssignings",
            resourceType = "my_completed_assigning",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/my/assignings/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * List the completed to-dos, cards and steps the current user assigned to other people, most recently completed first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyCompletedAssignings] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listMyCompletedAssigningsPage(options: ListMyCompletedAssigningsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyCompletedAssignings",
            resourceType = "my_completed_assigning",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/my/assignings/completed.json", requestOptions, {
            httpGet("/my/assignings/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * List the overdue to-dos, cards and steps the current user assigned to other people that aren't completed: oldest due date first, then by project name, with the assignments of one list together.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listMyOverdueAssignings(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyOverdueAssignings",
            resourceType = "my_overdue_assigning",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/my/assignings/overdue.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * List the overdue to-dos, cards and steps the current user assigned to other people that aren't completed: oldest due date first, then by project name, with the assignments of one list together. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyOverdueAssignings] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listMyOverdueAssigningsPage(continuation: String?, requestOptions: RequestOptions): Page<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyOverdueAssignings",
            resourceType = "my_overdue_assigning",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/my/assignings/overdue.json", requestOptions, {
            httpGet("/my/assignings/overdue.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * Get the current user's active assignments grouped into priorities and non_priorities.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myAssignments(requestOptions: RequestOptions): GetMyAssignmentsResponseContent {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyAssignments",
            resourceType = "my_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<GetMyAssignmentsResponseContent>(body)
        }
    }

    /**
     * List the current user's active assignments that aren't in Up Next, grouped as the My Tasks page groups them: by project, then by list.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listMyAssignmentsByProject(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<MyAssignmentProject> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyAssignmentsByProject",
            resourceType = "my_assignments_by_project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/my/assignments/buckets.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignmentProject>>(body)
        }
    }

    /**
     * List the current user's active assignments that aren't in Up Next, grouped as the My Tasks page groups them: by project, then by list. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyAssignmentsByProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listMyAssignmentsByProjectPage(continuation: String?, requestOptions: RequestOptions): Page<MyAssignmentProject> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyAssignmentsByProject",
            resourceType = "my_assignments_by_project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/my/assignments/buckets.json", requestOptions, {
            httpGet("/my/assignments/buckets.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignmentProject>>(body)
        }
    }

    /**
     * Get the current user's completed assignments.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myCompletedAssignments(requestOptions: RequestOptions): List<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyCompletedAssignments",
            resourceType = "my_completed_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments/completed.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * List the current user's completed assignments, most recently completed first, a page at a time (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listMyCompletedAssignments(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyCompletedAssignments",
            resourceType = "my_completed_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
            httpGet("/my/assignments/completed.json?page=1", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * List the current user's completed assignments, most recently completed first, a page at a time (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyCompletedAssignments] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listMyCompletedAssignmentsPage(continuation: String?, requestOptions: RequestOptions): Page<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ListMyCompletedAssignments",
            resourceType = "my_completed_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/my/assignments/completed.json?page=1", requestOptions, {
            httpGet("/my/assignments/completed.json?page=1", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * Get the current user's assignments filtered by due date scope.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myDueAssignments(options: GetMyDueAssignmentsOptions?, requestOptions: RequestOptions): List<MyAssignment> {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyDueAssignments",
            resourceType = "my_due_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "scope" to options?.scope,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments/due.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<MyAssignment>>(body)
        }
    }

    /**
     * Add a recording to Up Next — the current user's ordered list of prioritized assignments (the priorities returned by GetMyAssignments).
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun prioritizeAssignment(body: PrioritizeAssignmentBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "PrioritizeAssignment",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/my/priorities.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("id", kotlinx.serialization.json.JsonPrimitive(body.id))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove a recording from Up Next.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun deprioritizeAssignment(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "DeprioritizeAssignment",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpDelete("/my/priorities/${recordingId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Move an already-prioritized recording to a new 1-based position in Up Next.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reorderUpNext(body: ReorderUpNextBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ReorderUpNext",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/my/priority_moves.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("source_id", kotlinx.serialization.json.JsonPrimitive(body.sourceId))
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }
}
