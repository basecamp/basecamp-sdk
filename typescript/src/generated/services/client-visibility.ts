/**
 * ClientVisibility service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";

// =============================================================================
// Types
// =============================================================================

/** Recording entity from the Basecamp API. */
export type Recording = components["schemas"]["Recording"];

/**
 * Request parameters for setVisibility.
 */
export interface SetVisibilityClientVisibilityRequest {
  /** Visible to clients */
  visibleToClients: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for ClientVisibility operations.
 */
export class ClientVisibilityService extends BaseService {

  /**
   * Set client visibility for a recording
   * @param recordingId - The recording ID
   * @param req - Client_visibility request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Recording
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.clientVisibility.setVisibility(123, { visibleToClients: true });
   * ```
   */
  async setVisibility(recordingId: number, req: SetVisibilityClientVisibilityRequest, requestOptions?: RequestOptions): Promise<Recording> {
    const response = await this.request<Recording>(
      {
        service: "ClientVisibility",
        operation: "SetClientVisibility",
        resourceType: "client_visibility",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.PUT("/recordings/{recordingId}/client_visibility.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }
}