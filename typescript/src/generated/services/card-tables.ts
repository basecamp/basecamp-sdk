/**
 * CardTables service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";

// =============================================================================
// Types
// =============================================================================

/** CardTable entity from the Basecamp API. */
export type CardTable = components["schemas"]["CardTable"];

// =============================================================================
// Service
// =============================================================================

/**
 * Service for CardTables operations.
 */
export class CardTablesService extends BaseService {

  /**
   * Get a card table by ID
   * @param cardTableId - The card table ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardTable
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.cardTables.get(123);
   * ```
   */
  async get(cardTableId: number, requestOptions?: RequestOptions): Promise<CardTable> {
    const response = await this.request<CardTable>(
      {
        service: "CardTables",
        operation: "GetCardTable",
        resourceType: "card_table",
        isMutation: false,
        resourceId: cardTableId,
      },
      (init) =>
        this.client.GET("/card_tables/{cardTableId}.json", {
          ...init,
          params: {
            path: { cardTableId },
          },
        })
      , requestOptions
    );
    return response;
  }
}