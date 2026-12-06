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
     * Get the navigation menu's assignments: the current user's prioritized
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun navigationAssignments(requestOptions: RequestOptions = RequestOptions.Default): GetNavigationAssignmentsResponseContent =
        throw NotImplementedError("InternalApi.navigationAssignments is not faked: override it in your fake")

    /**
     * Get the navigation menu's Pings: the current user's unread Pings and, when
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun navigationPings(options: GetNavigationPingsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): GetNavigationPingsResponseContent =
        throw NotImplementedError("InternalApi.navigationPings is not faked: override it in your fake")
}

/**
 * Service for Internal operations.
 *
 * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class InternalService(client: AccountClient) : BaseService(client), InternalApi {

    /**
     * Get the navigation menu's assignments: the current user's prioritized
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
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
     * Get the navigation menu's Pings: the current user's unread Pings and, when
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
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
}
