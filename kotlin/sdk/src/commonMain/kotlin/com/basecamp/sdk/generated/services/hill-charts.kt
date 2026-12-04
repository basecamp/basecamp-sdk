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
     */
    suspend fun get(todosetId: Long): HillChart =
        throw NotImplementedError("HillChartsApi.get is not faked: override it in your fake")

    /**
     * Track or untrack todolists on a hill chart
     * @param todosetId The todoset ID
     * @param body Request body
     */
    suspend fun updateSettings(todosetId: Long, body: UpdateHillChartSettingsBody): HillChart =
        throw NotImplementedError("HillChartsApi.updateSettings is not faked: override it in your fake")

    /**
     * List the progress updates on a todoset's hill chart, newest first.
     * @param todosetId The todoset ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listVersions(todosetId: Long, options: ListHillChartVersionsOptions? = null): ListResult<HillChartVersion> =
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
     */
    suspend fun listVersionsPage(todosetId: Long, options: ListHillChartVersionsPageOptions? = null, continuation: String? = null): Page<HillChartVersion> =
        throw NotImplementedError("HillChartsApi.listVersionsPage is not faked: override it in your fake")

    /**
     * Post a progress update on a todoset's hill chart.
     * @param todosetId The todoset ID
     * @param body Request body
     */
    suspend fun createVersion(todosetId: Long, body: CreateHillChartVersionBody): HillChartVersion =
        throw NotImplementedError("HillChartsApi.createVersion is not faked: override it in your fake")

    /**
     * Get one progress update from a todoset's hill chart
     * @param todosetId The todoset ID
     * @param versionId The version ID
     */
    suspend fun getVersion(todosetId: Long, versionId: Long): HillChartVersion =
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
     */
    override suspend fun get(todosetId: Long): HillChart {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "GetHillChart",
            resourceType = "hill_chart",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, {
            httpGet("/todosets/${todosetId}/hill.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChart>(body)
        }
    }

    /**
     * Track or untrack todolists on a hill chart
     * @param todosetId The todoset ID
     * @param body Request body
     */
    override suspend fun updateSettings(todosetId: Long, body: UpdateHillChartSettingsBody): HillChart {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "UpdateHillChartSettings",
            resourceType = "hill_chart",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, {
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
     */
    override suspend fun listVersions(todosetId: Long, options: ListHillChartVersionsOptions?): ListResult<HillChartVersion> {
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
        return requestPaginated(info, options?.toPaginationOptions(), {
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
     */
    override suspend fun listVersionsPage(todosetId: Long, options: ListHillChartVersionsPageOptions?, continuation: String?): Page<HillChartVersion> {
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
        return requestPage(info, continuation, "/todosets/${todosetId}/hills/versions.json", {
            httpGet("/todosets/${todosetId}/hills/versions.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<HillChartVersion>>(body)
        }
    }

    /**
     * Post a progress update on a todoset's hill chart.
     * @param todosetId The todoset ID
     * @param body Request body
     */
    override suspend fun createVersion(todosetId: Long, body: CreateHillChartVersionBody): HillChartVersion {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "CreateHillChartVersion",
            resourceType = "hill_chart_version",
            isMutation = true,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, {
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
     */
    override suspend fun getVersion(todosetId: Long, versionId: Long): HillChartVersion {
        val info = OperationInfo(
            service = "HillCharts",
            operation = "GetHillChartVersion",
            resourceType = "hill_chart_version",
            isMutation = false,
            projectId = null,
            resourceId = versionId,
        )
        return request(info, {
            httpGet("/todosets/${todosetId}/hills/versions/${versionId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<HillChartVersion>(body)
        }
    }
}
