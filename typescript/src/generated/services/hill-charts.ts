/**
 * HillCharts service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";

// =============================================================================
// Types
// =============================================================================


/**
 * Request parameters for updateSettings.
 */
export interface UpdateSettingsHillChartRequest {
  /** Tracked */
  tracked?: number[];
  /** Untracked */
  untracked?: number[];
}

/**
 * Options for listVersions.
 */
export interface ListVersionsHillChartOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listVersionsPage: those of listVersions without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListVersionsPageHillChartOptions extends Omit<ListVersionsHillChartOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createVersion.
 */
export interface CreateVersionHillChartRequest {
  /** A note about the update, as rich text (HTML). */
  description?: string;
  /** Todolists to move, each with its ID and new position. Todolists left
out keep their current position. */
  dots?: components["schemas"]["HillChartDotPosition"][];
  /** People to notify of the update and subscribe to it. If absent, nobody
else is notified. */
  subscriptions?: number[];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for HillCharts operations.
 */
export class HillChartsService extends BaseService {

  /**
   * Get the hill chart for a todoset
   * @param todosetId - The todoset ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The hill_chart
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.hillCharts.get(123);
   * ```
   */
  async get(todosetId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetHillChartResponseContent"]> {
    const response = await this.request<components["schemas"]["GetHillChartResponseContent"]>(
      {
        service: "HillCharts",
        operation: "GetHillChart",
        resourceType: "hill_chart",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/hill.json", {
          ...init,
          params: {
            path: { todosetId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Track or untrack todolists on a hill chart
   * @param todosetId - The todoset ID
   * @param req - Hill_chart update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The hill_chart
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.hillCharts.updateSettings(123, { tracked: [1234] });
   * ```
   */
  async updateSettings(todosetId: number, req: UpdateSettingsHillChartRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateHillChartSettingsResponseContent"]> {
    const response = await this.request<components["schemas"]["UpdateHillChartSettingsResponseContent"]>(
      {
        service: "HillCharts",
        operation: "UpdateHillChartSettings",
        resourceType: "hill_chart",
        isMutation: true,
        resourceId: todosetId,
      },
      (init) =>
        this.client.PUT("/todosets/{todosetId}/hills/settings.json", {
          ...init,
          params: {
            path: { todosetId },
          },
          body: {
            tracked: req.tracked,
            untracked: req.untracked,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List the progress updates on a todoset's hill chart, newest first.
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.hillCharts.listVersions(123);
   *
   * // With options
   * const filtered = await client.hillCharts.listVersions(123, { page: 1 });
   * ```
   */
  async listVersions(todosetId: number, options?: ListVersionsHillChartOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["HillChartVersion"]>> {
    return this.requestPaginated<components["schemas"]["HillChartVersion"]>(
      {
        service: "HillCharts",
        operation: "ListHillChartVersions",
        resourceType: "hill_chart_version",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/hills/versions.json", {
          ...init,
          params: {
            path: { todosetId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the progress updates on a todoset's hill chart, newest first. — one page.
   *
   * The single-page read of {@link listVersions}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.hillCharts.listVersionsPage(123);
   * if (first.next) {
   *   const second = await client.hillCharts.listVersionsPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listVersionsPage(todosetId: number, options?: ListVersionsPageHillChartOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["HillChartVersion"]>> {
    return this.requestPage<components["schemas"]["HillChartVersion"]>(
      {
        service: "HillCharts",
        operation: "ListHillChartVersions",
        resourceType: "hill_chart_version",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/hills/versions.json", {
          ...init,
          params: {
            path: { todosetId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todosets/{todosetId}/hills/versions.json", params: { todosetId } }, requestOptions
    );
  }

  /**
   * Post a progress update on a todoset's hill chart.
   * @param todosetId - The todoset ID
   * @param req - Hill_chart_version creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The hill_chart_version
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.hillCharts.createVersion(123, { description: "Details here" });
   * ```
   */
  async createVersion(todosetId: number, req: CreateVersionHillChartRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateHillChartVersionResponseContent"]> {
    const response = await this.request<components["schemas"]["CreateHillChartVersionResponseContent"]>(
      {
        service: "HillCharts",
        operation: "CreateHillChartVersion",
        resourceType: "hill_chart_version",
        isMutation: true,
        resourceId: todosetId,
      },
      (init) =>
        this.client.POST("/todosets/{todosetId}/hills/versions.json", {
          ...init,
          params: {
            path: { todosetId },
          },
          body: {
            description: req.description,
            dots: req.dots,
            subscriptions: req.subscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get one progress update from a todoset's hill chart
   * @param todosetId - The todoset ID
   * @param versionId - The version ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The hill_chart_version
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.hillCharts.getVersion(123, 123);
   * ```
   */
  async getVersion(todosetId: number, versionId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetHillChartVersionResponseContent"]> {
    const response = await this.request<components["schemas"]["GetHillChartVersionResponseContent"]>(
      {
        service: "HillCharts",
        operation: "GetHillChartVersion",
        resourceType: "hill_chart_version",
        isMutation: false,
        resourceId: versionId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/hills/versions/{versionId}.json", {
          ...init,
          params: {
            path: { todosetId, versionId },
          },
        })
      , requestOptions
    );
    return response;
  }
}