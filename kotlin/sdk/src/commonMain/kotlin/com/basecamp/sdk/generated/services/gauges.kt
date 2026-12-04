package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Gauges surface as an interface, for injecting a test double.
 *
 * Depend on [GaugesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface GaugesApi {
    /**
     * Get a gauge needle by ID
     * @param needleId The needle ID
     */
    suspend fun gaugeNeedle(needleId: Long): JsonElement =
        throw NotImplementedError("GaugesApi.gaugeNeedle is not faked: override it in your fake")

    /**
     * Update a gauge needle's description. Position and color are immutable.
     * @param needleId The needle ID
     * @param body Request body
     */
    suspend fun updateGaugeNeedle(needleId: Long, body: UpdateGaugeNeedleBody): JsonElement =
        throw NotImplementedError("GaugesApi.updateGaugeNeedle is not faked: override it in your fake")

    /**
     * Destroy a gauge needle
     * @param needleId The needle ID
     */
    suspend fun destroyGaugeNeedle(needleId: Long): Unit =
        throw NotImplementedError("GaugesApi.destroyGaugeNeedle is not faked: override it in your fake")

    /**
     * Enable or disable the gauge for a project. Only project admins can toggle gauges.
     * @param projectId The project ID
     * @param body Request body
     */
    suspend fun toggleGauge(projectId: Long, body: ToggleGaugeBody): Unit =
        throw NotImplementedError("GaugesApi.toggleGauge is not faked: override it in your fake")

    /**
     * List gauge needles for a project, ordered newest first.
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listGaugeNeedles(projectId: Long, options: ListGaugeNeedlesOptions): ListResult<JsonElement> =
        throw NotImplementedError("GaugesApi.listGaugeNeedles is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListGaugeNeedlesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listGaugeNeedles] needs an expected type to disambiguate.
     */
    suspend fun listGaugeNeedles(projectId: Long, options: PaginationOptions? = null): ListResult<JsonElement> =
        listGaugeNeedles(projectId, ListGaugeNeedlesOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List gauge needles for a project, ordered newest first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listGaugeNeedles] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listGaugeNeedlesPage(projectId: Long, options: ListGaugeNeedlesPageOptions? = null, continuation: String? = null): Page<JsonElement> =
        throw NotImplementedError("GaugesApi.listGaugeNeedlesPage is not faked: override it in your fake")

    /**
     * Create a gauge needle (progress update) for a project
     * @param projectId The project ID
     * @param body Request body
     */
    suspend fun createGaugeNeedle(projectId: Long, body: CreateGaugeNeedleBody): JsonElement =
        throw NotImplementedError("GaugesApi.createGaugeNeedle is not faked: override it in your fake")

    /**
     * List gauges across all projects the authenticated user has access to.
     * @param options Optional query parameters and pagination control
     */
    suspend fun listGauges(options: ListGaugesOptions? = null): ListResult<JsonElement> =
        throw NotImplementedError("GaugesApi.listGauges is not faked: override it in your fake")

    /**
     * List gauges across all projects the authenticated user has access to. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listGauges] walks every page instead.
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
    suspend fun listGaugesPage(options: ListGaugesPageOptions? = null, continuation: String? = null): Page<JsonElement> =
        throw NotImplementedError("GaugesApi.listGaugesPage is not faked: override it in your fake")
}

/**
 * Service for Gauges operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class GaugesService(client: AccountClient) : BaseService(client), GaugesApi {

    /**
     * Get a gauge needle by ID
     * @param needleId The needle ID
     */
    override suspend fun gaugeNeedle(needleId: Long): JsonElement {
        val info = OperationInfo(
            service = "Gauges",
            operation = "GetGaugeNeedle",
            resourceType = "gauge_needle",
            isMutation = false,
            projectId = null,
            resourceId = needleId,
        )
        return request(info, {
            httpGet("/gauge_needles/${needleId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Update a gauge needle's description. Position and color are immutable.
     * @param needleId The needle ID
     * @param body Request body
     */
    override suspend fun updateGaugeNeedle(needleId: Long, body: UpdateGaugeNeedleBody): JsonElement {
        val info = OperationInfo(
            service = "Gauges",
            operation = "UpdateGaugeNeedle",
            resourceType = "gauge_needle",
            isMutation = true,
            projectId = null,
            resourceId = needleId,
        )
        return request(info, {
            httpPut("/gauge_needles/${needleId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("gauge_needle", body.gaugeNeedle)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Destroy a gauge needle
     * @param needleId The needle ID
     */
    override suspend fun destroyGaugeNeedle(needleId: Long): Unit {
        val info = OperationInfo(
            service = "Gauges",
            operation = "DestroyGaugeNeedle",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = needleId,
        )
        request(info, {
            httpDelete("/gauge_needles/${needleId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Enable or disable the gauge for a project. Only project admins can toggle gauges.
     * @param projectId The project ID
     * @param body Request body
     */
    override suspend fun toggleGauge(projectId: Long, body: ToggleGaugeBody): Unit {
        val info = OperationInfo(
            service = "Gauges",
            operation = "ToggleGauge",
            resourceType = "resource",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpPut("/projects/${projectId}/gauge.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("gauge", body.gauge)
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List gauge needles for a project, ordered newest first.
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listGaugeNeedles(projectId: Long, options: ListGaugeNeedlesOptions): ListResult<JsonElement> {
        val info = OperationInfo(
            service = "Gauges",
            operation = "ListGaugeNeedles",
            resourceType = "gauge_needle",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/projects/${projectId}/gauge/needles.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<JsonElement>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListGaugeNeedlesOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listGaugeNeedles] needs an expected type to disambiguate.
     */
    override suspend fun listGaugeNeedles(projectId: Long, options: PaginationOptions?): ListResult<JsonElement> =
        listGaugeNeedles(projectId, ListGaugeNeedlesOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List gauge needles for a project, ordered newest first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listGaugeNeedles] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listGaugeNeedlesPage(projectId: Long, options: ListGaugeNeedlesPageOptions?, continuation: String?): Page<JsonElement> {
        val info = OperationInfo(
            service = "Gauges",
            operation = "ListGaugeNeedles",
            resourceType = "gauge_needle",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects/${projectId}/gauge/needles.json", {
            httpGet("/projects/${projectId}/gauge/needles.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<JsonElement>>(body)
        }
    }

    /**
     * Create a gauge needle (progress update) for a project
     * @param projectId The project ID
     * @param body Request body
     */
    override suspend fun createGaugeNeedle(projectId: Long, body: CreateGaugeNeedleBody): JsonElement {
        val info = OperationInfo(
            service = "Gauges",
            operation = "CreateGaugeNeedle",
            resourceType = "gauge_needle",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpPost("/projects/${projectId}/gauge/needles.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("gauge_needle", body.gaugeNeedle)
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * List gauges across all projects the authenticated user has access to.
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listGauges(options: ListGaugesOptions?): ListResult<JsonElement> {
        val info = OperationInfo(
            service = "Gauges",
            operation = "ListGauges",
            resourceType = "gauge",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "bucket_ids" to options?.bucketIds,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/reports/gauges.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<JsonElement>>(body)
        }
    }

    /**
     * List gauges across all projects the authenticated user has access to. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listGauges] walks every page instead.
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
    override suspend fun listGaugesPage(options: ListGaugesPageOptions?, continuation: String?): Page<JsonElement> {
        val info = OperationInfo(
            service = "Gauges",
            operation = "ListGauges",
            resourceType = "gauge",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "bucket_ids" to options?.bucketIds,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/reports/gauges.json", {
            httpGet("/reports/gauges.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<JsonElement>>(body)
        }
    }
}
