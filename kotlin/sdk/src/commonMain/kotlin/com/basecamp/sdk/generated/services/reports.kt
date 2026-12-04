package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.serialization.requiredMember
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.decodeFromJsonElement

data class PersonProgressResult(
    val events: ListResult<TimelineEvent>,
    val person: Person
)

/**
 * One page of GetPersonProgress: this response's wrapper members, with its
 * events as a [Page].
 */
data class PersonProgressPageResult(
    val events: Page<TimelineEvent>,
    val person: Person
)

@Serializable
data class UpcomingScheduleResult(
    @SerialName("schedule_entries") val scheduleEntries: List<UpcomingScheduleEntry>,
    @SerialName("recurring_schedule_entry_occurrences") val recurringScheduleEntryOccurrences: List<UpcomingScheduleEntry>,
    val assignables: List<UpcomingAssignable>
)

/**
 * The Reports surface as an interface, for injecting a test double.
 *
 * Depend on [ReportsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ReportsApi {
    /**
     * Get account-wide activity feed (progress report)
     * @param options Optional query parameters and pagination control
     */
    suspend fun progress(options: GetProgressReportOptions): ListResult<TimelineEvent> =
        throw NotImplementedError("ReportsApi.progress is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetProgressReportOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [progress] needs an expected type to disambiguate.
     */
    suspend fun progress(options: PaginationOptions? = null): ListResult<TimelineEvent> =
        progress(GetProgressReportOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Get account-wide activity feed (progress report) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [progress] walks every page instead.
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
     */
    suspend fun progressPage(options: GetProgressReportPageOptions? = null, continuation: String? = null): Page<TimelineEvent> =
        throw NotImplementedError("ReportsApi.progressPage is not faked: override it in your fake")

    /**
     * Get upcoming schedule entries and assignable items within a date window.
     * @param windowStartsOn Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
     * @param windowEndsOn Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
     */
    suspend fun upcoming(windowStartsOn: String, windowEndsOn: String): UpcomingScheduleResult =
        throw NotImplementedError("ReportsApi.upcoming is not faked: override it in your fake")

    /**
     * Get todos assigned to a specific person
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun assigned(personId: Long, options: GetAssignedTodosOptions? = null): JsonElement =
        throw NotImplementedError("ReportsApi.assigned is not faked: override it in your fake")

    /**
     * Get one page of overdue todos grouped by lateness, latest first.
     * @param options Optional query parameters and pagination control
     */
    suspend fun overdue(options: GetOverdueTodosOptions? = null): JsonElement =
        throw NotImplementedError("ReportsApi.overdue is not faked: override it in your fake")

    /**
     * Get a person's activity timeline
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun personProgress(personId: Long, options: GetPersonProgressOptions): PersonProgressResult =
        throw NotImplementedError("ReportsApi.personProgress is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetPersonProgressOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [personProgress] needs an expected type to disambiguate.
     */
    suspend fun personProgress(personId: Long, options: PaginationOptions? = null): PersonProgressResult =
        personProgress(personId, GetPersonProgressOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Get a person's activity timeline — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [personProgress] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param personId The person ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun personProgressPage(personId: Long, options: GetPersonProgressPageOptions? = null, continuation: String? = null): PersonProgressPageResult =
        throw NotImplementedError("ReportsApi.personProgressPage is not faked: override it in your fake")
}

/**
 * Service for Reports operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ReportsService(client: AccountClient) : BaseService(client), ReportsApi {

    /**
     * Get account-wide activity feed (progress report)
     * @param options Optional query parameters and pagination control
     */
    override suspend fun progress(options: GetProgressReportOptions): ListResult<TimelineEvent> {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetProgressReport",
            resourceType = "progress_report",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/reports/progress.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimelineEvent>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetProgressReportOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [progress] needs an expected type to disambiguate.
     */
    override suspend fun progress(options: PaginationOptions?): ListResult<TimelineEvent> =
        progress(GetProgressReportOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Get account-wide activity feed (progress report) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [progress] walks every page instead.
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
     */
    override suspend fun progressPage(options: GetProgressReportPageOptions?, continuation: String?): Page<TimelineEvent> {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetProgressReport",
            resourceType = "progress_report",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/reports/progress.json", {
            httpGet("/reports/progress.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimelineEvent>>(body)
        }
    }

    /**
     * Get upcoming schedule entries and assignable items within a date window.
     * @param windowStartsOn Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
     * @param windowEndsOn Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
     */
    override suspend fun upcoming(windowStartsOn: String, windowEndsOn: String): UpcomingScheduleResult {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetUpcomingSchedule",
            resourceType = "upcoming_schedule",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "window_starts_on" to windowStartsOn,
            "window_ends_on" to windowEndsOn,
        )
        return request(info, {
            httpGet("/reports/schedules/upcoming.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<UpcomingScheduleResult>(body)
        }
    }

    /**
     * Get todos assigned to a specific person
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun assigned(personId: Long, options: GetAssignedTodosOptions?): JsonElement {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetAssignedTodos",
            resourceType = "assigned_todo",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        val qs = buildQueryString(
            "group_by" to options?.groupBy,
        )
        return request(info, {
            httpGet("/reports/todos/assigned/${personId}" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get one page of overdue todos grouped by lateness, latest first.
     * @param options Optional query parameters and pagination control
     */
    override suspend fun overdue(options: GetOverdueTodosOptions?): JsonElement {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetOverdueTodos",
            resourceType = "overdue_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page,
        )
        return request(info, {
            httpGet("/reports/todos/overdue.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get a person's activity timeline
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun personProgress(personId: Long, options: GetPersonProgressOptions): PersonProgressResult {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetPersonProgress",
            resourceType = "person_progress",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginatedWrapped<TimelineEvent, PersonProgressResult>(info, options.toPaginationOptions(), {
            httpGet("/reports/users/progress/${personId}.json" + qs, operationName = info.operation)
        }, { body ->
            json.decodeFromJsonElement<List<TimelineEvent>>(
                json.decodeFromString<JsonObject>(body).requiredMember("events")
            )
        }) { firstPageBody, items ->
            val wrapper = json.decodeFromString<JsonObject>(firstPageBody)
            PersonProgressResult(
                events = items,
                person = json.decodeFromJsonElement<Person>(wrapper.requiredMember("person"))
            )
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetPersonProgressOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [personProgress] needs an expected type to disambiguate.
     */
    override suspend fun personProgress(personId: Long, options: PaginationOptions?): PersonProgressResult =
        personProgress(personId, GetPersonProgressOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Get a person's activity timeline — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [personProgress] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param personId The person ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun personProgressPage(personId: Long, options: GetPersonProgressPageOptions?, continuation: String?): PersonProgressPageResult {
        val info = OperationInfo(
            service = "Reports",
            operation = "GetPersonProgress",
            resourceType = "person_progress",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPageWrapped<TimelineEvent, PersonProgressPageResult>(info, continuation, "/reports/users/progress/${personId}.json", {
            httpGet("/reports/users/progress/${personId}.json" + qs, operationName = info.operation)
        }, { body ->
            json.decodeFromJsonElement<List<TimelineEvent>>(
                json.decodeFromString<JsonObject>(body).requiredMember("events")
            )
        }) { pageBody, items ->
            val wrapper = json.decodeFromString<JsonObject>(pageBody)
            PersonProgressPageResult(
                events = items,
                person = json.decodeFromJsonElement<Person>(wrapper.requiredMember("person"))
            )
        }
    }
}
