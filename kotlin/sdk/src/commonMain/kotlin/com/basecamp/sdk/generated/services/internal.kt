package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Internal surface as an interface, for injecting a test double.
 *
 * Depend on [InternalApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface InternalApi {
    /**
     * Register this device for push notifications on the current user in this account, or refresh its registration.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createDevice(body: CreateDeviceBody, requestOptions: RequestOptions = RequestOptions.Default): Device =
        throw NotImplementedError("InternalApi.createDevice is not faked: override it in your fake")

    /**
     * Get one of the current user's registered devices.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun device(deviceId: Long, requestOptions: RequestOptions = RequestOptions.Default): Device =
        throw NotImplementedError("InternalApi.device is not faked: override it in your fake")

    /**
     * Update one of the current user's registered devices: only the members sent change.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateDevice(deviceId: Long, body: UpdateDeviceBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("InternalApi.updateDevice is not faked: override it in your fake")

    /**
     * Unregister one of the current user's devices, so it gets no more push notifications from this account.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteDevice(deviceId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("InternalApi.deleteDevice is not faked: override it in your fake")

    /**
     * Reply to a recording from its push notification. 204 even when nothing is made.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param recordingId The recording the notification is about.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createReply(recordingId: Long, body: CreateReplyBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("InternalApi.createReply is not faked: override it in your fake")

    /**
     * Get the navigation menu's assignments: the current user's prioritized assignments and up to ten more that are due soon, recently due, or undated.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun navigationAssignments(requestOptions: RequestOptions = RequestOptions.Default): GetNavigationAssignmentsResponseContent =
        throw NotImplementedError("InternalApi.navigationAssignments is not faked: override it in your fake")

    /**
     * Get the navigation menu's Pings: the current user's unread Pings and, when they have any, their most recently active Pings.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun navigationPings(options: GetNavigationPingsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): GetNavigationPingsResponseContent =
        throw NotImplementedError("InternalApi.navigationPings is not faked: override it in your fake")

    /**
     * Get the time zone to offer a device in another one, or nothing if none is.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceTimeZoneName The device's IANA time zone, such as `Asia/Tokyo`.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun timeZoneSuggestion(deviceTimeZoneName: String, requestOptions: RequestOptions = RequestOptions.Default): TimeZoneSuggestion? =
        throw NotImplementedError("InternalApi.timeZoneSuggestion is not faked: override it in your fake")
}

/**
 * Service for Internal operations.
 *
 * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class InternalService(client: AccountClient) : BaseService(client), InternalApi {

    /**
     * Register this device for push notifications on the current user in this account, or refresh its registration.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createDevice(body: CreateDeviceBody, requestOptions: RequestOptions): Device {
        val info = OperationInfo(
            service = "Internal",
            operation = "CreateDevice",
            resourceType = "device",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/internal/devices.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                put("token", kotlinx.serialization.json.JsonPrimitive(body.token))
                put("platform", kotlinx.serialization.json.JsonPrimitive(body.platform.value))
                put("uuid", kotlinx.serialization.json.JsonPrimitive(body.uuid))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Device>(body)
        }
    }

    /**
     * Get one of the current user's registered devices.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun device(deviceId: Long, requestOptions: RequestOptions): Device {
        val info = OperationInfo(
            service = "Internal",
            operation = "GetDevice",
            resourceType = "device",
            isMutation = false,
            projectId = null,
            resourceId = deviceId,
        )
        return request(info, requestOptions, {
            httpGet("/internal/devices/${deviceId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Device>(body)
        }
    }

    /**
     * Update one of the current user's registered devices: only the members sent change.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateDevice(deviceId: Long, body: UpdateDeviceBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Internal",
            operation = "UpdateDevice",
            resourceType = "device",
            isMutation = true,
            projectId = null,
            resourceId = deviceId,
        )
        request(info, requestOptions, {
            httpPut("/internal/devices/${deviceId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.token?.let { put("token", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.platform?.let { put("platform", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.uuid?.let { put("uuid", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Unregister one of the current user's devices, so it gets no more push notifications from this account.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceId The device ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun deleteDevice(deviceId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Internal",
            operation = "DeleteDevice",
            resourceType = "device",
            isMutation = true,
            projectId = null,
            resourceId = deviceId,
        )
        request(info, requestOptions, {
            httpDelete("/internal/devices/${deviceId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Reply to a recording from its push notification. 204 even when nothing is made.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param recordingId The recording the notification is about.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createReply(recordingId: Long, body: CreateReplyBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Internal",
            operation = "CreateReply",
            resourceType = "reply",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPost("/internal/replies/${recordingId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Get the navigation menu's assignments: the current user's prioritized assignments and up to ten more that are due soon, recently due, or undated.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun navigationAssignments(requestOptions: RequestOptions): GetNavigationAssignmentsResponseContent {
        val info = OperationInfo(
            service = "Internal",
            operation = "GetNavigationAssignments",
            resourceType = "navigation_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/navigation/assignment.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<GetNavigationAssignmentsResponseContent>(body)
        }
    }

    /**
     * Get the navigation menu's Pings: the current user's unread Pings and, when they have any, their most recently active Pings.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun navigationPings(options: GetNavigationPingsOptions?, requestOptions: RequestOptions): GetNavigationPingsResponseContent {
        val info = OperationInfo(
            service = "Internal",
            operation = "GetNavigationPings",
            resourceType = "navigation_ping",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "limit" to options?.limit,
        )
        return request(info, requestOptions, {
            httpGet("/my/navigation/pings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<GetNavigationPingsResponseContent>(body)
        }
    }

    /**
     * Get the time zone to offer a device in another one, or nothing if none is.
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
     * @param deviceTimeZoneName The device's IANA time zone, such as `Asia/Tokyo`.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun timeZoneSuggestion(deviceTimeZoneName: String, requestOptions: RequestOptions): TimeZoneSuggestion? {
        val info = OperationInfo(
            service = "Internal",
            operation = "GetTimeZoneSuggestion",
            resourceType = "time_zone_suggestion",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "device_time_zone_name" to deviceTimeZoneName,
        )
        return request(info, requestOptions, {
            httpGet("/my/time_zone_suggestion.json" + qs, operationName = info.operation)
        }) { body ->
            if (body.isEmpty()) null else json.decodeFromString<TimeZoneSuggestion>(body)
        }
    }
}
