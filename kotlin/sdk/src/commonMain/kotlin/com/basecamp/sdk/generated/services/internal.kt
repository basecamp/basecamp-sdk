package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Internal operations.
 *
 * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class InternalService(client: AccountClient) : BaseService(client) {

    /**
     * Get the navigation menu's assignments: the current user's prioritized
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
     */
    suspend fun navigationAssignments(): JsonElement {
        val info = OperationInfo(
            service = "Internal",
            operation = "GetNavigationAssignments",
            resourceType = "navigation_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/my/navigation/assignment.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get the navigation menu's Pings: the current user's unread Pings and, when
     *
     * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
     * @param options Optional query parameters and pagination control
     */
    suspend fun navigationPings(options: GetNavigationPingsOptions? = null): JsonElement {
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
        return request(info, {
            httpGet("/my/navigation/pings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }
}
