package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Timeline surface as an interface, for injecting a test double.
 *
 * Depend on [TimelineApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TimelineApi {
    /**
     * Get project timeline
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun projectTimeline(projectId: Long, options: GetProjectTimelineOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<TimelineEvent> =
        throw NotImplementedError("TimelineApi.projectTimeline is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetProjectTimelineOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [projectTimeline] needs an expected type to disambiguate.
     */
    suspend fun projectTimeline(projectId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<TimelineEvent> =
        projectTimeline(projectId, GetProjectTimelineOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get project timeline — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [projectTimeline] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun projectTimelinePage(projectId: Long, options: GetProjectTimelinePageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<TimelineEvent> =
        throw NotImplementedError("TimelineApi.projectTimelinePage is not faked: override it in your fake")
}

/**
 * Service for Timeline operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class TimelineService(client: AccountClient) : BaseService(client), TimelineApi {

    /**
     * Get project timeline
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun projectTimeline(projectId: Long, options: GetProjectTimelineOptions, requestOptions: RequestOptions): ListResult<TimelineEvent> {
        val info = OperationInfo(
            service = "Timeline",
            operation = "GetProjectTimeline",
            resourceType = "project_timeline",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/projects/${projectId}/timeline.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimelineEvent>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetProjectTimelineOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [projectTimeline] needs an expected type to disambiguate.
     */
    override suspend fun projectTimeline(projectId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<TimelineEvent> =
        projectTimeline(projectId, GetProjectTimelineOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get project timeline — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [projectTimeline] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun projectTimelinePage(projectId: Long, options: GetProjectTimelinePageOptions?, continuation: String?, requestOptions: RequestOptions): Page<TimelineEvent> {
        val info = OperationInfo(
            service = "Timeline",
            operation = "GetProjectTimeline",
            resourceType = "project_timeline",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects/${projectId}/timeline.json", requestOptions, {
            httpGet("/projects/${projectId}/timeline.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimelineEvent>>(body)
        }
    }
}
