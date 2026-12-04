package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for MyNotifications operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyNotificationsService(client: AccountClient) : BaseService(client) {

    /**
     * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myNotifications(options: GetMyNotificationsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): JsonElement {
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
        return request(info, requestOptions, {
            httpGet("/my/readings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun bubbleUps(options: GetBubbleUpsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Notification> {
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
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun bubbleUpsPage(options: GetBubbleUpsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Notification> {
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
        return requestPage(info, continuation, "/my/readings/bubble_ups.json", requestOptions, {
            httpGet("/my/readings/bubble_ups.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Notification>>(body)
        }
    }

    /**
     * Mark specified items as read
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markAsRead(body: MarkAsReadBody, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkAsRead",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPut("/my/unreads.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("readables", kotlinx.serialization.json.JsonArray(body.readables.map { kotlinx.serialization.json.JsonPrimitive(it) }))
            }), operationName = info.operation)
        }) { Unit }
    }
}
