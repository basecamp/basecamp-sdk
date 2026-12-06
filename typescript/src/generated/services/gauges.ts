/**
 * Gauges service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================


/**
 * Request parameters for updateGaugeNeedle.
 */
export interface UpdateGaugeNeedleGaugeRequest {
  /** Gauge needle */
  gaugeNeedle: components["schemas"]["GaugeNeedleUpdatePayload"];
}

/**
 * Request parameters for toggleGauge.
 */
export interface ToggleGaugeGaugeRequest {
  /** Gauge */
  gauge: components["schemas"]["GaugeTogglePayload"];
}

/**
 * Options for listGaugeNeedles.
 */
export interface ListGaugeNeedlesGaugeOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listGaugeNeedlesPage: those of listGaugeNeedles without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListGaugeNeedlesPageGaugeOptions extends Omit<ListGaugeNeedlesGaugeOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createGaugeNeedle.
 */
export interface CreateGaugeNeedleGaugeRequest {
  /** Gauge needle */
  gaugeNeedle: components["schemas"]["GaugeNeedlePayload"];
  /** Who to notify: "everyone", "default" (the project's existing
subscribers), or "custom" (the people in `subscriptions`). Omit for
nobody: bc3 defaults `notify` to "custom", which with no `subscriptions`
notifies no one, and any unrecognized value (`Subscribers#find_subscribers`
accepts exactly these three) falls through to nobody as well. */
  notify?: string;
  /** Array of people IDs to notify (only used when notify is "custom") */
  subscriptions?: number[];
}

/**
 * Options for listGauges.
 */
export interface ListGaugesGaugeOptions extends PaginationOptions {
  /** Comma-separated list of project IDs. When provided, results are returned
in the order specified instead of by risk level. */
  bucketIds?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listGaugesPage: those of listGauges without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListGaugesPageGaugeOptions extends Omit<ListGaugesGaugeOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Gauges operations.
 */
export class GaugesService extends BaseService {

  /**
   * Get a gauge needle by ID
   * @param needleId - The needle ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The gauge_needle
   *
   * @example
   * ```ts
   * const result = await client.gauges.gaugeNeedle(123);
   * ```
   */
  async gaugeNeedle(needleId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetGaugeNeedleResponseContent"]> {
    const response = await this.request<components["schemas"]["GetGaugeNeedleResponseContent"]>(
      {
        service: "Gauges",
        operation: "GetGaugeNeedle",
        resourceType: "gauge_needle",
        isMutation: false,
        resourceId: needleId,
      },
      (init) =>
        this.client.GET("/gauge_needles/{needleId}.json", {
          ...init,
          params: {
            path: { needleId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a gauge needle's description. Position and color are immutable.
   * @param needleId - The needle ID
   * @param req - Gauge_needle update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The gauge_needle
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.gauges.updateGaugeNeedle(123, { gaugeNeedle: { description: "Details here" } });
   * ```
   */
  async updateGaugeNeedle(needleId: number, req: UpdateGaugeNeedleGaugeRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateGaugeNeedleResponseContent"]> {
    if (!req.gaugeNeedle) {
      throw Errors.validation("Gauge needle is required");
    }
    const response = await this.request<components["schemas"]["UpdateGaugeNeedleResponseContent"]>(
      {
        service: "Gauges",
        operation: "UpdateGaugeNeedle",
        resourceType: "gauge_needle",
        isMutation: true,
        resourceId: needleId,
      },
      (init) =>
        this.client.PUT("/gauge_needles/{needleId}.json", {
          ...init,
          params: {
            path: { needleId },
          },
          body: {
            gauge_needle: req.gaugeNeedle,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Destroy a gauge needle
   * @param needleId - The needle ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.gauges.destroyGaugeNeedle(123);
   * ```
   */
  async destroyGaugeNeedle(needleId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Gauges",
        operation: "DestroyGaugeNeedle",
        resourceType: "resource",
        isMutation: true,
        resourceId: needleId,
      },
      (init) =>
        this.client.DELETE("/gauge_needles/{needleId}.json", {
          ...init,
          params: {
            path: { needleId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Enable or disable the gauge for a project. Only project admins can toggle gauges.
   * @param projectId - The project ID
   * @param req - Resource request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.gauges.toggleGauge(123, { gauge: { enabled: true } });
   * ```
   */
  async toggleGauge(projectId: number, req: ToggleGaugeGaugeRequest, requestOptions?: RequestOptions): Promise<void> {
    if (!req.gauge) {
      throw Errors.validation("Gauge is required");
    }
    await this.request(
      {
        service: "Gauges",
        operation: "ToggleGauge",
        resourceType: "resource",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}/gauge.json", {
          ...init,
          params: {
            path: { projectId },
          },
          body: {
            gauge: req.gauge,
          },
        })
      , requestOptions
    );
  }

  /**
   * List gauge needles for a project, ordered newest first.
   * @param projectId - The project ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.gauges.listGaugeNeedles(123);
   *
   * // With options
   * const filtered = await client.gauges.listGaugeNeedles(123, { page: 1 });
   * ```
   */
  async listGaugeNeedles(projectId: number, options?: ListGaugeNeedlesGaugeOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["GaugeNeedle"]>> {
    return this.requestPaginated<components["schemas"]["GaugeNeedle"]>(
      {
        service: "Gauges",
        operation: "ListGaugeNeedles",
        resourceType: "gauge_needle",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/gauge/needles.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List gauge needles for a project, ordered newest first. — one page.
   *
   * The single-page read of {@link listGaugeNeedles}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param projectId - The project ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.gauges.listGaugeNeedlesPage(123);
   * if (first.next) {
   *   const second = await client.gauges.listGaugeNeedlesPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listGaugeNeedlesPage(projectId: number, options?: ListGaugeNeedlesPageGaugeOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["GaugeNeedle"]>> {
    return this.requestPage<components["schemas"]["GaugeNeedle"]>(
      {
        service: "Gauges",
        operation: "ListGaugeNeedles",
        resourceType: "gauge_needle",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/gauge/needles.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/{projectId}/gauge/needles.json", params: { projectId } }, requestOptions
    );
  }

  /**
   * Create a gauge needle (progress update) for a project
   * @param projectId - The project ID
   * @param req - Gauge_needle creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The gauge_needle
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.gauges.createGaugeNeedle(123, { gaugeNeedle: { position: 1 } });
   * ```
   */
  async createGaugeNeedle(projectId: number, req: CreateGaugeNeedleGaugeRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateGaugeNeedleResponseContent"]> {
    if (!req.gaugeNeedle) {
      throw Errors.validation("Gauge needle is required");
    }
    const response = await this.request<components["schemas"]["CreateGaugeNeedleResponseContent"]>(
      {
        service: "Gauges",
        operation: "CreateGaugeNeedle",
        resourceType: "gauge_needle",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.POST("/projects/{projectId}/gauge/needles.json", {
          ...init,
          params: {
            path: { projectId },
          },
          body: {
            gauge_needle: req.gaugeNeedle,
            notify: req.notify,
            subscriptions: req.subscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List gauges across all projects the authenticated user has access to.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.gauges.listGauges();
   *
   * // With options
   * const filtered = await client.gauges.listGauges({ bucketIds: "example" });
   * ```
   */
  async listGauges(options?: ListGaugesGaugeOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["Gauge"]>> {
    return this.requestPaginated<components["schemas"]["Gauge"]>(
      {
        service: "Gauges",
        operation: "ListGauges",
        resourceType: "gauge",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/gauges.json", {
          ...init,
          params: {
            query: { "bucket_ids": options?.bucketIds, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List gauges across all projects the authenticated user has access to. — one page.
   *
   * The single-page read of {@link listGauges}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.gauges.listGaugesPage();
   * if (first.next) {
   *   const second = await client.gauges.listGaugesPage({ continuation: first.next });
   * }
   * ```
   */
  async listGaugesPage(options?: ListGaugesPageGaugeOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["Gauge"]>> {
    return this.requestPage<components["schemas"]["Gauge"]>(
      {
        service: "Gauges",
        operation: "ListGauges",
        resourceType: "gauge",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/gauges.json", {
          ...init,
          params: {
            query: { "bucket_ids": options?.bucketIds, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/reports/gauges.json", params: {} }, requestOptions
    );
  }
}