/**
 * Lineup service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { Errors } from "../../errors.js";
import { isCalendarDate } from "../../calendar-date.js";

// =============================================================================
// Types
// =============================================================================

/** LineupMarker entity from the Basecamp API. */
export type LineupMarker = components["schemas"]["LineupMarker"];

/**
 * Request parameters for create.
 */
export interface CreateLineupRequest {
  /** Display name */
  name: string;
  /** Date (YYYY-MM-DD) */
  date: string;
}

/**
 * Request parameters for update.
 */
export interface UpdateLineupRequest {
  /** Display name */
  name?: string;
  /** Date (YYYY-MM-DD) */
  date?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Lineup operations.
 */
export class LineupService extends BaseService {

  /**
   * List all lineup markers for the account
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of LineupMarker
   *
   * @example
   * ```ts
   * const result = await client.lineup.listLineupMarkers();
   * ```
   */
  async listLineupMarkers(requestOptions?: RequestOptions): Promise<LineupMarker[]> {
    const response = await this.request<LineupMarker[]>(
      {
        service: "Lineup",
        operation: "ListLineupMarkers",
        resourceType: "lineup_marker",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/lineup/markers.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Create a new lineup marker. Returns the created marker.
   * @param req - Lineup_marker creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The LineupMarker
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.lineup.create({ name: "My example", date: "2025-06-01" });
   * ```
   */
  async create(req: CreateLineupRequest, requestOptions?: RequestOptions): Promise<LineupMarker> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    if (!req.date) {
      throw Errors.validation("Date is required");
    }
    if (!isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request<LineupMarker>(
      {
        service: "Lineup",
        operation: "CreateLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/lineup/markers.json", {
          ...init,
          body: {
            name: req.name,
            date: req.date,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing lineup marker. Returns the updated marker.
   * @param markerId - The marker ID
   * @param req - Lineup_marker update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The LineupMarker
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.lineup.update(123, { name: "My example" });
   * ```
   */
  async update(markerId: number, req: UpdateLineupRequest, requestOptions?: RequestOptions): Promise<LineupMarker> {
    if (req.date && !isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request<LineupMarker>(
      {
        service: "Lineup",
        operation: "UpdateLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
        resourceId: markerId,
      },
      (init) =>
        this.client.PUT("/lineup/markers/{markerId}.json", {
          ...init,
          params: {
            path: { markerId },
          },
          body: {
            name: req.name,
            date: req.date,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a lineup marker
   * @param markerId - The marker ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.lineup.delete(123);
   * ```
   */
  async delete(markerId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Lineup",
        operation: "DeleteLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
        resourceId: markerId,
      },
      (init) =>
        this.client.DELETE("/lineup/markers/{markerId}.json", {
          ...init,
          params: {
            path: { markerId },
          },
        })
      , requestOptions
    );
  }
}