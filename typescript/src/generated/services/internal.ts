/**
 * Internal service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";

// =============================================================================
// Types
// =============================================================================


/**
 * Options for navigationPings.
 */
export interface NavigationPingsInternalOptions {
  /** How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range. */
  limit?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Internal operations.
 *
 * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
 */
export class InternalService extends BaseService {

  /**
   * Get the navigation menu's assignments: the current user's prioritized
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
   * @returns The navigation_assignment
   *
   * @example
   * ```ts
   * const result = await client.internal.navigationAssignments();
   * ```
   */
  async navigationAssignments(): Promise<components["schemas"]["GetNavigationAssignmentsResponseContent"]> {
    const response = await this.request(
      {
        service: "Internal",
        operation: "GetNavigationAssignments",
        resourceType: "navigation_assignment",
        isMutation: false,
      },
      () =>
        this.client.GET("/my/navigation/assignment.json", {
        })
    );
    return response;
  }

  /**
   * Get the navigation menu's Pings: the current user's unread Pings and, when
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
   * @param options - Optional query parameters
   * @returns The navigation_ping
   *
   * @example
   * ```ts
   * const result = await client.internal.navigationPings();
   * ```
   */
  async navigationPings(options?: NavigationPingsInternalOptions): Promise<components["schemas"]["GetNavigationPingsResponseContent"]> {
    const response = await this.request(
      {
        service: "Internal",
        operation: "GetNavigationPings",
        resourceType: "navigation_ping",
        isMutation: false,
      },
      () =>
        this.client.GET("/my/navigation/pings.json", {
          params: {
            query: { limit: options?.limit },
          },
        })
    );
    return response;
  }
}