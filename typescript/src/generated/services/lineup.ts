/**
 * Lineup service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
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
   * @returns Array of LineupMarker
   *
   * @example
   * ```ts
   * const result = await client.lineup.listLineupMarkers();
   * ```
   */
  async listLineupMarkers(): Promise<LineupMarker[]> {
    const response = await this.request(
      {
        service: "Lineup",
        operation: "ListLineupMarkers",
        resourceType: "lineup_marker",
        isMutation: false,
      },
      () =>
        this.client.GET("/lineup/markers.json", {
        })
    );
    return response ?? [];
  }

  /**
   * Create a new lineup marker. Returns the created marker.
   * @param req - Lineup_marker creation parameters
   * @returns The LineupMarker
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.lineup.create({ name: "My example", date: "2025-06-01" });
   * ```
   */
  async create(req: CreateLineupRequest): Promise<LineupMarker> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    if (!req.date) {
      throw Errors.validation("Date is required");
    }
    if (!isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Lineup",
        operation: "CreateLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
      },
      () =>
        this.client.POST("/lineup/markers.json", {
          body: {
            name: req.name,
            date: req.date,
          },
        })
    );
    return response;
  }

  /**
   * Update an existing lineup marker. Returns the updated marker.
   * @param markerId - The marker ID
   * @param req - Lineup_marker update parameters
   * @returns The LineupMarker
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.lineup.update(123, { });
   * ```
   */
  async update(markerId: number, req: UpdateLineupRequest): Promise<LineupMarker> {
    if (req.date && !isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Lineup",
        operation: "UpdateLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
        resourceId: markerId,
      },
      () =>
        this.client.PUT("/lineup/markers/{markerId}", {
          params: {
            path: { markerId },
          },
          body: {
            name: req.name,
            date: req.date,
          },
        })
    );
    return response;
  }

  /**
   * Delete a lineup marker
   * @param markerId - The marker ID
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.lineup.delete(123);
   * ```
   */
  async delete(markerId: number): Promise<void> {
    await this.request(
      {
        service: "Lineup",
        operation: "DeleteLineupMarker",
        resourceType: "lineup_marker",
        isMutation: true,
        resourceId: markerId,
      },
      () =>
        this.client.DELETE("/lineup/markers/{markerId}", {
          params: {
            path: { markerId },
          },
        })
    );
  }
}