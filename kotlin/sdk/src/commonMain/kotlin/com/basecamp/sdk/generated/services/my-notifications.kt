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
     * Get the current user's notification settings: whether notifications are on, and how they are shown.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myNotificationSettings(requestOptions: RequestOptions = RequestOptions.Default): NotificationSettings =
        throw NotImplementedError("MyNotificationsApi.myNotificationSettings is not faked: override it in your fake")

    /**
     * Turn the current user's notifications on. The answered `state` may still be off.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun enableMyNotifications(requestOptions: RequestOptions = RequestOptions.Default): NotificationSettings =
        throw NotImplementedError("MyNotificationsApi.enableMyNotifications is not faked: override it in your fake")

    /**
     * Choose whether Pings come first among the current user's notifications.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateMyNotificationSettings(body: UpdateMyNotificationSettingsBody, requestOptions: RequestOptions = RequestOptions.Default): NotificationSettings =
        throw NotImplementedError("MyNotificationsApi.updateMyNotificationSettings is not faked: override it in your fake")

    /**
     * Turn the current user's notifications off until they turn them on again.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun disableMyNotifications(requestOptions: RequestOptions = RequestOptions.Default): NotificationSettings =
        throw NotImplementedError("MyNotificationsApi.disableMyNotifications is not faked: override it in your fake")

    /**
     * Snooze the current user's notifications for `duration` seconds.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun snoozeMyNotifications(body: SnoozeMyNotificationsBody, requestOptions: RequestOptions = RequestOptions.Default): NotificationSettings =
        throw NotImplementedError("MyNotificationsApi.snoozeMyNotifications is not faked: override it in your fake")

    /**
     * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myNotifications(options: GetMyNotificationsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): GetMyNotificationsResponseContent =
        throw NotImplementedError("MyNotificationsApi.myNotifications is not faked: override it in your fake")

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun bubbleUps(options: GetBubbleUpsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Notification> =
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun bubbleUpsPage(options: GetBubbleUpsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Notification> =
        throw NotImplementedError("MyNotificationsApi.bubbleUpsPage is not faked: override it in your fake")

    /**
     * Get what is unread for the current user, one short entry each: enough to badge or clear items an app already shows, where GetMyNotifications carries everything a notifications menu shows.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myUnreads(requestOptions: RequestOptions = RequestOptions.Default): List<Unread> =
        throw NotImplementedError("MyNotificationsApi.myUnreads is not faked: override it in your fake")

    /**
     * Mark specified items as read
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markAsRead(body: MarkAsReadBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyNotificationsApi.markAsRead is not faked: override it in your fake")

    /**
     * Mark one readable unread for the current user, by its `readable_sgid`.
     * @param readableSgid The readable's signed global id (`readable_sgid`).
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markReadableUnread(readableSgid: String, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyNotificationsApi.markReadableUnread is not faked: override it in your fake")

    /**
     * Mark one readable unread for the current user, by its `readable_sgid`.
     *
     * Sent to a server-provided [UnreadLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Unread link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markReadableUnreadByLink(link: UnreadLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyNotificationsApi.markReadableUnreadByLink is not faked: override it in your fake")

    /**
     * Mark one readable read for the current user, by its `readable_sgid`.
     * @param readableSgid The readable's signed global id (`readable_sgid`).
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markReadableRead(readableSgid: String, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyNotificationsApi.markReadableRead is not faked: override it in your fake")

    /**
     * Mark one readable read for the current user, by its `readable_sgid`.
     *
     * Sent to a server-provided [UnreadLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Unread link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun markReadableReadByLink(link: UnreadLink, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyNotificationsApi.markReadableReadByLink is not faked: override it in your fake")
}

/**
 * Service for MyNotifications operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyNotificationsService(client: AccountClient) : BaseService(client), MyNotificationsApi {

    /**
     * Get the current user's notification settings: whether notifications are on, and how they are shown.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myNotificationSettings(requestOptions: RequestOptions): NotificationSettings {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "GetMyNotificationSettings",
            resourceType = "my_notification_setting",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/notifications.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<NotificationSettings>(body)
        }
    }

    /**
     * Turn the current user's notifications on. The answered `state` may still be off.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun enableMyNotifications(requestOptions: RequestOptions): NotificationSettings {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "EnableMyNotifications",
            resourceType = "my_notification",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/my/notifications.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<NotificationSettings>(body)
        }
    }

    /**
     * Choose whether Pings come first among the current user's notifications.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateMyNotificationSettings(body: UpdateMyNotificationSettingsBody, requestOptions: RequestOptions): NotificationSettings {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "UpdateMyNotificationSettings",
            resourceType = "my_notification_setting",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/my/notifications.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("sort_pings_first", kotlinx.serialization.json.JsonPrimitive(body.sortPingsFirst))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<NotificationSettings>(body)
        }
    }

    /**
     * Turn the current user's notifications off until they turn them on again.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun disableMyNotifications(requestOptions: RequestOptions): NotificationSettings {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "DisableMyNotifications",
            resourceType = "my_notification",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpDelete("/my/notifications.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<NotificationSettings>(body)
        }
    }

    /**
     * Snooze the current user's notifications for `duration` seconds.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun snoozeMyNotifications(body: SnoozeMyNotificationsBody, requestOptions: RequestOptions): NotificationSettings {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "SnoozeMyNotifications",
            resourceType = "my_notification",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/my/notifications/snooze.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("duration", kotlinx.serialization.json.JsonPrimitive(body.duration))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<NotificationSettings>(body)
        }
    }

    /**
     * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myNotifications(options: GetMyNotificationsOptions?, requestOptions: RequestOptions): GetMyNotificationsResponseContent {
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
            json.decodeFromString<GetMyNotificationsResponseContent>(body)
        }
    }

    /**
     * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun bubbleUps(options: GetBubbleUpsOptions?, requestOptions: RequestOptions): ListResult<Notification> {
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
    override suspend fun bubbleUpsPage(options: GetBubbleUpsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Notification> {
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
     * Get what is unread for the current user, one short entry each: enough to badge or clear items an app already shows, where GetMyNotifications carries everything a notifications menu shows.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myUnreads(requestOptions: RequestOptions): List<Unread> {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "GetMyUnreads",
            resourceType = "my_unread",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/unreads.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Unread>>(body)
        }
    }

    /**
     * Mark specified items as read
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun markAsRead(body: MarkAsReadBody, requestOptions: RequestOptions): Unit {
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

    /**
     * Mark one readable unread for the current user, by its `readable_sgid`.
     * @param readableSgid The readable's signed global id (`readable_sgid`).
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun markReadableUnread(readableSgid: String, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkReadableUnread",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/my/unreads/${pathSegment(readableSgid)}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark one readable unread for the current user, by its `readable_sgid`.
     *
     * Sent to a server-provided [UnreadLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Unread link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun markReadableUnreadByLink(link: UnreadLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "Unread", "my/unreads/*")
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkReadableUnread",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark one readable read for the current user, by its `readable_sgid`.
     * @param readableSgid The readable's signed global id (`readable_sgid`).
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun markReadableRead(readableSgid: String, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkReadableRead",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/my/unreads/${pathSegment(readableSgid)}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Mark one readable read for the current user, by its `readable_sgid`.
     *
     * Sent to a server-provided [UnreadLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Unread link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun markReadableReadByLink(link: UnreadLink, requestOptions: RequestOptions): Unit {
        val target = linkTarget(link.url, "Unread", "my/unreads/*")
        val info = OperationInfo(
            service = "MyNotifications",
            operation = "MarkReadableRead",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }
}
