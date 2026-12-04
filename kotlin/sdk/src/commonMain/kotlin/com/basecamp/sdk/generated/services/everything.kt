package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Everything surface as an interface, for injecting a test double.
 *
 * Depend on [EverythingApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface EverythingApi {
    /**
     * Completed cards across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingCompletedCards(options: GetEverythingCompletedCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingCompletedCards is not faked: override it in your fake")

    /**
     * Completed cards across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCompletedCards] walks every page instead.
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
    suspend fun everythingCompletedCardsPage(options: GetEverythingCompletedCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingCompletedCardsPage is not faked: override it in your fake")

    /**
     * Open cards with no due date across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingNoDueDateCards(options: GetEverythingNoDueDateCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingNoDueDateCards is not faked: override it in your fake")

    /**
     * Open cards with no due date across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNoDueDateCards] walks every page instead.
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
    suspend fun everythingNoDueDateCardsPage(options: GetEverythingNoDueDateCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingNoDueDateCardsPage is not faked: override it in your fake")

    /**
     * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingNotNowCards(options: GetEverythingNotNowCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingNotNowCards is not faked: override it in your fake")

    /**
     * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNotNowCards] walks every page instead.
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
    suspend fun everythingNotNowCardsPage(options: GetEverythingNotNowCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingNotNowCardsPage is not faked: override it in your fake")

    /**
     * Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingOpenCards(options: GetEverythingOpenCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingOpenCards is not faked: override it in your fake")

    /**
     * Incomplete cards in active columns across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingOpenCards] walks every page instead.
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
    suspend fun everythingOpenCardsPage(options: GetEverythingOpenCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingOpenCardsPage is not faked: override it in your fake")

    /**
     * Get every overdue card across all accessible projects, oldest-due-date-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingOverdueCards(options: GetEverythingOverdueCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): List<Card> =
        throw NotImplementedError("EverythingApi.everythingOverdueCards is not faked: override it in your fake")

    /**
     * Open, unassigned cards across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingUnassignedCards(options: GetEverythingUnassignedCardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingUnassignedCards is not faked: override it in your fake")

    /**
     * Open, unassigned cards across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingUnassignedCards] walks every page instead.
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
    suspend fun everythingUnassignedCardsPage(options: GetEverythingUnassignedCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketCardsGroup> =
        throw NotImplementedError("EverythingApi.everythingUnassignedCardsPage is not faked: override it in your fake")

    /**
     * Get every automatic check-in answer across all accessible projects, newest-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingCheckins(options: GetEverythingCheckinsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Recording> =
        throw NotImplementedError("EverythingApi.everythingCheckins is not faked: override it in your fake")

    /**
     * Get every automatic check-in answer across all accessible projects, newest-first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCheckins] walks every page instead.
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
    suspend fun everythingCheckinsPage(options: GetEverythingCheckinsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Recording> =
        throw NotImplementedError("EverythingApi.everythingCheckinsPage is not faked: override it in your fake")

    /**
     * Get every comment across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingComments(options: GetEverythingCommentsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Recording> =
        throw NotImplementedError("EverythingApi.everythingComments is not faked: override it in your fake")

    /**
     * Get every comment across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingComments] walks every page instead.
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
    suspend fun everythingCommentsPage(options: GetEverythingCommentsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Recording> =
        throw NotImplementedError("EverythingApi.everythingCommentsPage is not faked: override it in your fake")

    /**
     * Get every file recording across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingFiles(options: GetEverythingFilesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<EverythingFile> =
        throw NotImplementedError("EverythingApi.everythingFiles is not faked: override it in your fake")

    /**
     * Get every file recording across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingFiles] walks every page instead.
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
    suspend fun everythingFilesPage(options: GetEverythingFilesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<EverythingFile> =
        throw NotImplementedError("EverythingApi.everythingFilesPage is not faked: override it in your fake")

    /**
     * Get every inbox forward across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingForwards(options: GetEverythingForwardsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Recording> =
        throw NotImplementedError("EverythingApi.everythingForwards is not faked: override it in your fake")

    /**
     * Get every inbox forward across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingForwards] walks every page instead.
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
    suspend fun everythingForwardsPage(options: GetEverythingForwardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Recording> =
        throw NotImplementedError("EverythingApi.everythingForwardsPage is not faked: override it in your fake")

    /**
     * Get every message across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingMessages(options: GetEverythingMessagesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Recording> =
        throw NotImplementedError("EverythingApi.everythingMessages is not faked: override it in your fake")

    /**
     * Get every message across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingMessages] walks every page instead.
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
    suspend fun everythingMessagesPage(options: GetEverythingMessagesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Recording> =
        throw NotImplementedError("EverythingApi.everythingMessagesPage is not faked: override it in your fake")

    /**
     * Completed to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingCompletedTodos(options: GetEverythingCompletedTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingCompletedTodos is not faked: override it in your fake")

    /**
     * Completed to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCompletedTodos] walks every page instead.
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
    suspend fun everythingCompletedTodosPage(options: GetEverythingCompletedTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingCompletedTodosPage is not faked: override it in your fake")

    /**
     * Open to-dos with no due date across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingNoDueDateTodos(options: GetEverythingNoDueDateTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingNoDueDateTodos is not faked: override it in your fake")

    /**
     * Open to-dos with no due date across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNoDueDateTodos] walks every page instead.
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
    suspend fun everythingNoDueDateTodosPage(options: GetEverythingNoDueDateTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingNoDueDateTodosPage is not faked: override it in your fake")

    /**
     * Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingOpenTodos(options: GetEverythingOpenTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingOpenTodos is not faked: override it in your fake")

    /**
     * Active, incomplete to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingOpenTodos] walks every page instead.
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
    suspend fun everythingOpenTodosPage(options: GetEverythingOpenTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingOpenTodosPage is not faked: override it in your fake")

    /**
     * Get every overdue to-do across all accessible projects, oldest-due-date-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingOverdueTodos(options: GetEverythingOverdueTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): List<Todo> =
        throw NotImplementedError("EverythingApi.everythingOverdueTodos is not faked: override it in your fake")

    /**
     * Open, unassigned to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun everythingUnassignedTodos(options: GetEverythingUnassignedTodosOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingUnassignedTodos is not faked: override it in your fake")

    /**
     * Open, unassigned to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingUnassignedTodos] walks every page instead.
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
    suspend fun everythingUnassignedTodosPage(options: GetEverythingUnassignedTodosPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<BucketTodosGroup> =
        throw NotImplementedError("EverythingApi.everythingUnassignedTodosPage is not faked: override it in your fake")
}

/**
 * Service for Everything operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class EverythingService(client: AccountClient) : BaseService(client), EverythingApi {

    /**
     * Completed cards across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingCompletedCards(options: GetEverythingCompletedCardsOptions?, requestOptions: RequestOptions): ListResult<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCompletedCards",
            resourceType = "everything_completed_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/cards/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Completed cards across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCompletedCards] walks every page instead.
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
    override suspend fun everythingCompletedCardsPage(options: GetEverythingCompletedCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCompletedCards",
            resourceType = "everything_completed_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/cards/completed.json", requestOptions, {
            httpGet("/cards/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Open cards with no due date across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingNoDueDateCards(options: GetEverythingNoDueDateCardsOptions?, requestOptions: RequestOptions): ListResult<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNoDueDateCards",
            resourceType = "everything_no_due_date_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/cards/no_due_date.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Open cards with no due date across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNoDueDateCards] walks every page instead.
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
    override suspend fun everythingNoDueDateCardsPage(options: GetEverythingNoDueDateCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNoDueDateCards",
            resourceType = "everything_no_due_date_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/cards/no_due_date.json", requestOptions, {
            httpGet("/cards/no_due_date.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingNotNowCards(options: GetEverythingNotNowCardsOptions?, requestOptions: RequestOptions): ListResult<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNotNowCards",
            resourceType = "everything_not_now_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/cards/not_now.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNotNowCards] walks every page instead.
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
    override suspend fun everythingNotNowCardsPage(options: GetEverythingNotNowCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNotNowCards",
            resourceType = "everything_not_now_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/cards/not_now.json", requestOptions, {
            httpGet("/cards/not_now.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingOpenCards(options: GetEverythingOpenCardsOptions?, requestOptions: RequestOptions): ListResult<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOpenCards",
            resourceType = "everything_open_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/cards/open.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Incomplete cards in active columns across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingOpenCards] walks every page instead.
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
    override suspend fun everythingOpenCardsPage(options: GetEverythingOpenCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOpenCards",
            resourceType = "everything_open_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/cards/open.json", requestOptions, {
            httpGet("/cards/open.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Get every overdue card across all accessible projects, oldest-due-date-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingOverdueCards(options: GetEverythingOverdueCardsOptions?, requestOptions: RequestOptions): List<Card> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOverdueCards",
            resourceType = "everything_overdue_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
        )
        return request(info, requestOptions, {
            httpGet("/cards/overdue.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Card>>(body)
        }
    }

    /**
     * Open, unassigned cards across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingUnassignedCards(options: GetEverythingUnassignedCardsOptions?, requestOptions: RequestOptions): ListResult<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingUnassignedCards",
            resourceType = "everything_unassigned_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/cards/unassigned.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Open, unassigned cards across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingUnassignedCards] walks every page instead.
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
    override suspend fun everythingUnassignedCardsPage(options: GetEverythingUnassignedCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketCardsGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingUnassignedCards",
            resourceType = "everything_unassigned_card",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/cards/unassigned.json", requestOptions, {
            httpGet("/cards/unassigned.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketCardsGroup>>(body)
        }
    }

    /**
     * Get every automatic check-in answer across all accessible projects, newest-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingCheckins(options: GetEverythingCheckinsOptions?, requestOptions: RequestOptions): ListResult<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCheckins",
            resourceType = "everything_checkin",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/checkins.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every automatic check-in answer across all accessible projects, newest-first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCheckins] walks every page instead.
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
    override suspend fun everythingCheckinsPage(options: GetEverythingCheckinsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCheckins",
            resourceType = "everything_checkin",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/checkins.json", requestOptions, {
            httpGet("/checkins.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every comment across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingComments(options: GetEverythingCommentsOptions?, requestOptions: RequestOptions): ListResult<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingComments",
            resourceType = "everything_comment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/comments.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every comment across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingComments] walks every page instead.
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
    override suspend fun everythingCommentsPage(options: GetEverythingCommentsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingComments",
            resourceType = "everything_comment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/comments.json", requestOptions, {
            httpGet("/comments.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every file recording across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingFiles(options: GetEverythingFilesOptions?, requestOptions: RequestOptions): ListResult<EverythingFile> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingFiles",
            resourceType = "everything_file",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "kind" to options?.kind,
            "people_ids[]" to options?.peopleIds,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/files.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<EverythingFile>>(body)
        }
    }

    /**
     * Get every file recording across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingFiles] walks every page instead.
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
    override suspend fun everythingFilesPage(options: GetEverythingFilesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<EverythingFile> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingFiles",
            resourceType = "everything_file",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "kind" to options?.kind,
            "people_ids[]" to options?.peopleIds,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/files.json", requestOptions, {
            httpGet("/files.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<EverythingFile>>(body)
        }
    }

    /**
     * Get every inbox forward across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingForwards(options: GetEverythingForwardsOptions?, requestOptions: RequestOptions): ListResult<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingForwards",
            resourceType = "everything_forward",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/forwards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every inbox forward across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingForwards] walks every page instead.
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
    override suspend fun everythingForwardsPage(options: GetEverythingForwardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingForwards",
            resourceType = "everything_forward",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/forwards.json", requestOptions, {
            httpGet("/forwards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every message across all accessible projects, newest-first (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingMessages(options: GetEverythingMessagesOptions?, requestOptions: RequestOptions): ListResult<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingMessages",
            resourceType = "everything_message",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/messages.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get every message across all accessible projects, newest-first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingMessages] walks every page instead.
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
    override suspend fun everythingMessagesPage(options: GetEverythingMessagesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Recording> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingMessages",
            resourceType = "everything_message",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/messages.json", requestOptions, {
            httpGet("/messages.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Completed to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingCompletedTodos(options: GetEverythingCompletedTodosOptions?, requestOptions: RequestOptions): ListResult<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCompletedTodos",
            resourceType = "everything_completed_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/todos/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Completed to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingCompletedTodos] walks every page instead.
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
    override suspend fun everythingCompletedTodosPage(options: GetEverythingCompletedTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingCompletedTodos",
            resourceType = "everything_completed_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todos/completed.json", requestOptions, {
            httpGet("/todos/completed.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Open to-dos with no due date across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingNoDueDateTodos(options: GetEverythingNoDueDateTodosOptions?, requestOptions: RequestOptions): ListResult<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNoDueDateTodos",
            resourceType = "everything_no_due_date_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/todos/no_due_date.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Open to-dos with no due date across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingNoDueDateTodos] walks every page instead.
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
    override suspend fun everythingNoDueDateTodosPage(options: GetEverythingNoDueDateTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingNoDueDateTodos",
            resourceType = "everything_no_due_date_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todos/no_due_date.json", requestOptions, {
            httpGet("/todos/no_due_date.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingOpenTodos(options: GetEverythingOpenTodosOptions?, requestOptions: RequestOptions): ListResult<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOpenTodos",
            resourceType = "everything_open_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/todos/open.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Active, incomplete to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingOpenTodos] walks every page instead.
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
    override suspend fun everythingOpenTodosPage(options: GetEverythingOpenTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOpenTodos",
            resourceType = "everything_open_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todos/open.json", requestOptions, {
            httpGet("/todos/open.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Get every overdue to-do across all accessible projects, oldest-due-date-first.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingOverdueTodos(options: GetEverythingOverdueTodosOptions?, requestOptions: RequestOptions): List<Todo> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingOverdueTodos",
            resourceType = "everything_overdue_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
        )
        return request(info, requestOptions, {
            httpGet("/todos/overdue.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Todo>>(body)
        }
    }

    /**
     * Open, unassigned to-dos across all accessible projects, grouped by project (paginated).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun everythingUnassignedTodos(options: GetEverythingUnassignedTodosOptions?, requestOptions: RequestOptions): ListResult<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingUnassignedTodos",
            resourceType = "everything_unassigned_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/todos/unassigned.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }

    /**
     * Open, unassigned to-dos across all accessible projects, grouped by project (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [everythingUnassignedTodos] walks every page instead.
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
    override suspend fun everythingUnassignedTodosPage(options: GetEverythingUnassignedTodosPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<BucketTodosGroup> {
        val info = OperationInfo(
            service = "Everything",
            operation = "GetEverythingUnassignedTodos",
            resourceType = "everything_unassigned_todo",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "assignee_ids[]" to options?.assigneeIds,
            "due" to options?.due,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todos/unassigned.json", requestOptions, {
            httpGet("/todos/unassigned.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<BucketTodosGroup>>(body)
        }
    }
}
