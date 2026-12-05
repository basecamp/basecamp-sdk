/**
 * Todosets service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";

// =============================================================================
// Types
// =============================================================================

/** Todoset entity from the Basecamp API. */
export type Todoset = components["schemas"]["Todoset"];

// =============================================================================
// Service
// =============================================================================

/**
 * Service for Todosets operations.
 */
export class TodosetsService extends BaseService {

  /**
   * Get a todoset (container for todolists in a project)
   * @param todosetId - The todoset ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todoset
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.todosets.get(123);
   * ```
   */
  async get(todosetId: number, requestOptions?: RequestOptions): Promise<Todoset> {
    const response = await this.request<Todoset>(
      {
        service: "Todosets",
        operation: "GetTodoset",
        resourceType: "todoset",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}.json", {
          ...init,
          params: {
            path: { todosetId },
          },
        })
      , requestOptions
    );
    return response;
  }
}