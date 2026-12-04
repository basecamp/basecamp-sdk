package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MyNotifications surface as an interface, for injecting a test double.
 *
 * Depend on [MyNotificationsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MyNotificationsApi {
    /**
     * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
     * @param options Optional query parameters and pagination control
     */
    suspend fun myNotifications(options: GetMyNotificationsOptions? = null): JsonElement =
        throw NotImplementedError("MyNotificationsApi.myNotifications is not faked: override it in your fake")

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
     * @param options Optional query parameters and pagination control
     */
    suspend fun bubbleUps(options: GetBubbleUpsOptions? = null): ListResult<Notification> =
        throw NotImplementedError("MyNotificationsApi.bubbleUps is not faked: override it in your fake")

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [bubbleUps] walks every page instead.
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
    suspend fun bubbleUpsPage(options: GetBubbleUpsPageOptions? = null, continuation: String? = null): Page<Notification> =
        throw NotImplementedError("MyNotificationsApi.bubbleUpsPage is not faked: override it in your fake")

    /**
     * Mark specified items as read
     * @param body Request body
     */
    suspend fun markAsRead(body: MarkAsReadBody): Unit =
        throw NotImplementedError("MyNotificationsApi.markAsRead is not faked: override it in your fake")
}

/**
 * Service for MyNotifications operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyNotificationsService(client: AccountClient) : BaseService(client), MyNotificationsApi {

    /**
     * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
     * @param options Optional query parameters and pagination control
     */
    override suspend fun myNotifications(options: GetMyNotificationsOptions?): JsonElement {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "GetMyNotifications",
            resourceType = "my_notification",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page,
            "limit_bubble_ups" to options?.limitBubbleUps,
        )
        return request(info, {
            httpGet("/my/readings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
     * @param options Optional query parameters and pagination control
     */
    override suspend fun bubbleUps(options: GetBubbleUpsOptions?): ListResult<Notification> {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "GetBubbleUps",
            resourceType = "bubble_up",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/my/readings/bubble_ups.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Notification>>(body)
        }
    }

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [bubbleUps] walks every page instead.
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
    override suspend fun bubbleUpsPage(options: GetBubbleUpsPageOptions?, continuation: String?): Page<Notification> {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "GetBubbleUps",
            resourceType = "bubble_up",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/my/readings/bubble_ups.json", {
            httpGet("/my/readings/bubble_ups.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Notification>>(body)
        }
    }

    /**
     * Mark specified items as read
     * @param body Request body
     */
    override suspend fun markAsRead(body: MarkAsReadBody): Unit {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkAsRead",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, {
            httpPut("/my/unreads.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("readables", kotlinx.serialization.json.JsonArray(body.readables.map { kotlinx.serialization.json.JsonPrimitive(it) }))
            }), operationName = info.operation)
        }) { Unit }
    }
}
