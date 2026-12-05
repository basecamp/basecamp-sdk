package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The EventFeed surface as an interface, for injecting a test double.
 *
 * Depend on [EventFeedApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface EventFeedApi {
    /**
     * Poll the account event feed for events after a position (oldest first, strict event-id order, up to 100 per page).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun pollEvents(options: PollEventsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("EventFeedApi.pollEvents is not faked: override it in your fake")

    /**
     * Mint a short-lived stream ticket and the exact WebSocket URL to open a live event stream with.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createStreamTicket(requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("EventFeedApi.createStreamTicket is not faked: override it in your fake")

    /**
     * Poll the authenticated agent's inbox for the items that addressed it (oldest first, strict item-id order); people receive 403.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun pollInbox(options: PollInboxOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("EventFeedApi.pollInbox is not faked: override it in your fake")
}

/**
 * Service for EventFeed operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class EventFeedService(client: AccountClient) : BaseService(client), EventFeedApi {

    /**
     * Poll the account event feed for events after a position (oldest first, strict event-id order, up to 100 per page).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun pollEvents(options: PollEventsOptions?, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "EventFeed",
            operation = "PollEvents",
            resourceType = "feed_event",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "since" to options?.since,
            "position" to options?.position,
            "types" to options?.types,
            "buckets" to options?.buckets,
            "creators" to options?.creators,
            "performers" to options?.performers,
            "exclude_performers" to options?.excludePerformers,
            "actor_types" to options?.actorTypes,
        )
        return request(info, requestOptions, {
            httpGet("/events.json" + qs, operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Mint a short-lived stream ticket and the exact WebSocket URL to open a live event stream with.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createStreamTicket(requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "EventFeed",
            operation = "CreateStreamTicket",
            resourceType = "stream_ticket",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/events/stream_ticket.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Poll the authenticated agent's inbox for the items that addressed it (oldest first, strict item-id order); people receive 403.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun pollInbox(options: PollInboxOptions?, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "EventFeed",
            operation = "PollInbox",
            resourceType = "inbox_item",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "since" to options?.since,
            "position" to options?.position,
            "reasons" to options?.reasons,
            "types" to options?.types,
            "buckets" to options?.buckets,
        )
        return request(info, requestOptions, {
            httpGet("/inbox.json" + qs, operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }
}
