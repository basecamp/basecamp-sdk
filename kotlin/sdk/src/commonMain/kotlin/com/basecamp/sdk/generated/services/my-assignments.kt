package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MyAssignments surface as an interface, for injecting a test double.
 *
 * Depend on [MyAssignmentsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MyAssignmentsApi {
    /**
     * Get the current user's active assignments grouped into priorities and non_priorities.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myAssignments(requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("MyAssignmentsApi.myAssignments is not faked: override it in your fake")

    /**
     * Get the current user's completed assignments.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myCompletedAssignments(requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("MyAssignmentsApi.myCompletedAssignments is not faked: override it in your fake")

    /**
     * Get the current user's assignments filtered by due date scope.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myDueAssignments(options: GetMyDueAssignmentsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("MyAssignmentsApi.myDueAssignments is not faked: override it in your fake")

    /**
     * Add a recording to Up Next — the current user's ordered list of prioritized
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun prioritizeAssignment(body: PrioritizeAssignmentBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.prioritizeAssignment is not faked: override it in your fake")

    /**
     * Remove a recording from Up Next. Exact-target:
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deprioritizeAssignment(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.deprioritizeAssignment is not faked: override it in your fake")

    /**
     * Move an already-prioritized recording to a new 1-based position in Up Next
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reorderUpNext(body: ReorderUpNextBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("MyAssignmentsApi.reorderUpNext is not faked: override it in your fake")
}

/**
 * Service for MyAssignments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyAssignmentsService(client: AccountClient) : BaseService(client), MyAssignmentsApi {

    /**
     * Get the current user's active assignments grouped into priorities and non_priorities.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myAssignments(requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyAssignments",
            resourceType = "my_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Get the current user's completed assignments.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myCompletedAssignments(requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyCompletedAssignments",
            resourceType = "my_completed_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments/completed.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Get the current user's assignments filtered by due date scope.
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myDueAssignments(options: GetMyDueAssignmentsOptions?, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "GetMyDueAssignments",
            resourceType = "my_due_assignment",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "scope" to options?.scope,
        )
        return request(info, requestOptions, {
            httpGet("/my/assignments/due.json" + qs, operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Add a recording to Up Next — the current user's ordered list of prioritized
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun prioritizeAssignment(body: PrioritizeAssignmentBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "PrioritizeAssignment",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/my/priorities.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("id", kotlinx.serialization.json.JsonPrimitive(body.id))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove a recording from Up Next. Exact-target:
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun deprioritizeAssignment(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "DeprioritizeAssignment",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpDelete("/my/priorities/${recordingId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Move an already-prioritized recording to a new 1-based position in Up Next
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reorderUpNext(body: ReorderUpNextBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "MyAssignments",
            operation = "ReorderUpNext",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/my/priority_moves.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("source_id", kotlinx.serialization.json.JsonPrimitive(body.sourceId))
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }
}
