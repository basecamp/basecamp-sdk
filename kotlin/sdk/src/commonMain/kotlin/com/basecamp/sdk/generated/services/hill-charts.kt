package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The HillCharts surface as an interface, for injecting a test double.
 *
 * Depend on [HillChartsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface HillChartsApi {
    /**
     * Get the hill chart for a todoset
     * @param todosetId The todoset ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(todosetId: Long, requestOptions: RequestOptions = RequestOptions.Default): HillChart =
        throw NotImplementedError("HillChartsApi.get is not faked: override it in your fake")

    /**
     * Track or untrack todolists on a hill chart
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateSettings(todosetId: Long, body: UpdateHillChartSettingsBody, requestOptions: RequestOptions = RequestOptions.Default): HillChart =
        throw NotImplementedError("HillChartsApi.updateSettings is not faked: override it in your fake")

    /**
     * List the progress updates on a todoset's hill chart, newest first.
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listVersions(todosetId: Long, options: ListHillChartVersionsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<HillChartVersion> =
        throw NotImplementedError("HillChartsApi.listVersions is not faked: override it in your fake")

    /**
     * List the progress updates on a todoset's hill chart, newest first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listVersions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param todosetId The todoset ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listVersionsPage(todosetId: Long, options: ListHillChartVersionsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<HillChartVersion> =
        throw NotImplementedError("HillChartsApi.listVersionsPage is not faked: override it in your fake")

    /**
     * Post a progress update on a todoset's hill chart.
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createVersion(todosetId: Long, body: CreateHillChartVersionBody, requestOptions: RequestOptions = RequestOptions.Default): HillChartVersion =
        throw NotImplementedError("HillChartsApi.createVersion is not faked: override it in your fake")

    /**
     * Get one progress update from a todoset's hill chart
     * @param todosetId The todoset ID
     * @param versionId The version ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getVersion(todosetId: Long, versionId: Long, requestOptions: RequestOptions = RequestOptions.Default): HillChartVersion =
        throw NotImplementedError("HillChartsApi.getVersion is not faked: override it in your fake")
}

/**
 * Service for HillCharts operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class HillChartsService(client: AccountClient) : BaseService(client), HillChartsApi {

    /**
     * Get the hill chart for a todoset
     * @param todosetId The todoset ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(todosetId: Long, requestOptions: RequestOptions): HillChart {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "GetHillChart",
            resourceType = "hill_chart",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpGet("/todosets/${todosetId}/hill.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChart>(body)
        }
    }

    /**
     * Track or untrack todolists on a hill chart
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateSettings(todosetId: Long, body: UpdateHillChartSettingsBody, requestOptions: RequestOptions): HillChart {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "UpdateHillChartSettings",
            resourceType = "hill_chart",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpPut("/todosets/${todosetId}/hills/settings.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.tracked?.let { put("tracked", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.untracked?.let { put("untracked", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChart>(body)
        }
    }

    /**
     * List the progress updates on a todoset's hill chart, newest first.
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listVersions(todosetId: Long, options: ListHillChartVersionsOptions?, requestOptions: RequestOptions): ListResult<HillChartVersion> {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "ListHillChartVersions",
            resourceType = "hill_chart_version",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/todosets/${todosetId}/hills/versions.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<HillChartVersion>>(body)
        }
    }

    /**
     * List the progress updates on a todoset's hill chart, newest first. — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listVersions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param todosetId The todoset ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listVersionsPage(todosetId: Long, options: ListHillChartVersionsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<HillChartVersion> {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "ListHillChartVersions",
            resourceType = "hill_chart_version",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/todosets/${todosetId}/hills/versions.json", requestOptions, {
            httpGet("/todosets/${todosetId}/hills/versions.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<HillChartVersion>>(body)
        }
    }

    /**
     * Post a progress update on a todoset's hill chart.
     * @param todosetId The todoset ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createVersion(todosetId: Long, body: CreateHillChartVersionBody, requestOptions: RequestOptions): HillChartVersion {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "CreateHillChartVersion",
            resourceType = "hill_chart_version",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpPost("/todosets/${todosetId}/hills/versions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dots?.let { put("dots", kotlinx.serialization.json.JsonArray(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChartVersion>(body)
        }
    }

    /**
     * Get one progress update from a todoset's hill chart
     * @param todosetId The todoset ID
     * @param versionId The version ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getVersion(todosetId: Long, versionId: Long, requestOptions: RequestOptions): HillChartVersion {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "GetHillChartVersion",
            resourceType = "hill_chart_version",
            isMutation = false,
            projectId = null,
            resourceId = versionId,
        )
        return request(info, requestOptions, {
            httpGet("/todosets/${todosetId}/hills/versions/${versionId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChartVersion>(body)
        }
    }
}
