/**
 * MessageBoards service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";

// =============================================================================
// Types
// =============================================================================

/** MessageBoard entity from the Basecamp API. */
export type MessageBoard = components["schemas"]["MessageBoard"];

// =============================================================================
// Service
// =============================================================================

/**
 * Service for MessageBoards operations.
 */
export class MessageBoardsService extends BaseService {

  /**
   * Get a message board
   * @param boardId - The board ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The MessageBoard
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.messageBoards.get(123);
   * ```
   */
  async get(boardId: number, requestOptions?: RequestOptions): Promise<MessageBoard> {
    const response = await this.request<MessageBoard>(
      {
        service: "MessageBoards",
        operation: "GetMessageBoard",
        resourceType: "message_board",
        isMutation: false,
        resourceId: boardId,
      },
      (init) =>
        this.client.GET("/message_boards/{boardId}.json", {
          ...init,
          params: {
            path: { boardId },
          },
        })
      , requestOptions
    );
    return response;
  }
}