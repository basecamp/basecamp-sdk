package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Events surface as an interface, for injecting a test double.
 *
 * Depend on [EventsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface EventsApi {
    /**
     * List all events for a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(recordingId: Long, options: ListEventsOptions): ListResult<Event> =
        throw NotImplementedError("EventsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListEventsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(recordingId: Long, options: PaginationOptions? = null): ListResult<Event> =
        list(recordingId, ListEventsOptions(maxItems = options?.maxItems, page = options?.page))
}

/**
 * Service for Events operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class EventsService(client: AccountClient) : BaseService(client), EventsApi {

    /**
     * List all events for a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(recordingId: Long, options: ListEventsOptions): ListResult<Event> {
        val info = OperationInfo(
            service = "Events",
            operation = "ListEvents",
            resourceType = "event",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options.page,
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/recordings/${recordingId}/events.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Event>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListEventsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(recordingId: Long, options: PaginationOptions?): ListResult<Event> =
        list(recordingId, ListEventsOptions(maxItems = options?.maxItems, page = options?.page))
}
