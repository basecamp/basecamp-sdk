/**
 * CardColumns service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================

/** CardColumn entity from the Basecamp API. */
export type CardColumn = components["schemas"]["CardColumn"];

/**
 * Request parameters for setColor.
 */
export interface SetColorCardColumnRequest {
  /** Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink, brown */
  color: string;
}

/**
 * Request parameters for update.
 */
export interface UpdateCardColumnRequest {
  /** Title */
  title?: string;
  /** Rich text description (HTML) */
  description?: string;
}

/**
 * Request parameters for create.
 */
export interface CreateCardColumnRequest {
  /** Title */
  title: string;
  /** Rich text description (HTML) */
  description?: string;
}

/**
 * Request parameters for move.
 */
export interface MoveCardColumnRequest {
  /** The column to move. */
  sourceId: number;
  /** The card table the column moves within: the same id as `cardTableId`.
Basecamp refuses any other destination, a column included, with 422. */
  targetId: number;
  /** 1-based slot among the card table's columns, not counting Triage,
Not Now or Done. 1 puts the column first; a slot past the last puts it
last. Default: 1. */
  position?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for CardColumns operations.
 */
export class CardColumnsService extends BaseService {

  /**
   * Set the color of a column
   * @param bucketId - The bucket ID
   * @param columnId - The column ID
   * @param req - Card_column_color request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.setColor(123, 123, { color: "example" });
   * ```
   */
  async setColor(bucketId: number, columnId: number, req: SetColorCardColumnRequest, requestOptions?: RequestOptions): Promise<CardColumn> {
    if (!req.color) {
      throw Errors.validation("Color is required");
    }
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "SetCardColumnColor",
        resourceType: "card_column_color",
        isMutation: true,
        projectId: bucketId,
        resourceId: columnId,
      },
      (init) =>
        this.client.PUT("/buckets/{bucketId}/card_tables/columns/{columnId}/color.json", {
          ...init,
          params: {
            path: { bucketId, columnId },
          },
          body: {
            color: req.color,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Enable on-hold section in a column
   * @param bucketId - The bucket ID
   * @param columnId - The column ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.enableOnHold(123, 123);
   * ```
   */
  async enableOnHold(bucketId: number, columnId: number, requestOptions?: RequestOptions): Promise<CardColumn> {
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "EnableCardColumnOnHold",
        resourceType: "card_column_on_hold",
        isMutation: true,
        projectId: bucketId,
        resourceId: columnId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/card_tables/columns/{columnId}/on_hold.json", {
          ...init,
          params: {
            path: { bucketId, columnId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Disable on-hold section in a column
   * @param bucketId - The bucket ID
   * @param columnId - The column ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.disableOnHold(123, 123);
   * ```
   */
  async disableOnHold(bucketId: number, columnId: number, requestOptions?: RequestOptions): Promise<CardColumn> {
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "DisableCardColumnOnHold",
        resourceType: "card_column_on_hold",
        isMutation: true,
        projectId: bucketId,
        resourceId: columnId,
      },
      (init) =>
        this.client.DELETE("/buckets/{bucketId}/card_tables/columns/{columnId}/on_hold.json", {
          ...init,
          params: {
            path: { bucketId, columnId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a card column by ID
   * @param columnId - The column ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.get(123);
   * ```
   */
  async get(columnId: number, requestOptions?: RequestOptions): Promise<CardColumn> {
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "GetCardColumn",
        resourceType: "card_column",
        isMutation: false,
        resourceId: columnId,
      },
      (init) =>
        this.client.GET("/card_tables/columns/{columnId}.json", {
          ...init,
          params: {
            path: { columnId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing column
   * @param columnId - The column ID
   * @param req - Card_column update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.update(123, { title: "example" });
   * ```
   */
  async update(columnId: number, req: UpdateCardColumnRequest, requestOptions?: RequestOptions): Promise<CardColumn> {
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "UpdateCardColumn",
        resourceType: "card_column",
        isMutation: true,
        resourceId: columnId,
      },
      (init) =>
        this.client.PUT("/card_tables/columns/{columnId}.json", {
          ...init,
          params: {
            path: { columnId },
          },
          body: {
            title: req.title,
            description: req.description,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Subscribe to a card column (watch for changes)
   * @param columnId - The column ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.cardColumns.subscribeToColumn(123);
   * ```
   */
  async subscribeToColumn(columnId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "CardColumns",
        operation: "SubscribeToCardColumn",
        resourceType: "to_card_column",
        isMutation: true,
        resourceId: columnId,
      },
      (init) =>
        this.client.POST("/card_tables/lists/{columnId}/subscription.json", {
          ...init,
          params: {
            path: { columnId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Unsubscribe from a card column (stop watching for changes)
   * @param columnId - The column ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.cardColumns.unsubscribeFromColumn(123);
   * ```
   */
  async unsubscribeFromColumn(columnId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "CardColumns",
        operation: "UnsubscribeFromCardColumn",
        resourceType: "from_card_column",
        isMutation: true,
        resourceId: columnId,
      },
      (init) =>
        this.client.DELETE("/card_tables/lists/{columnId}/subscription.json", {
          ...init,
          params: {
            path: { columnId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Create a column in a card table
   * @param cardTableId - The card table ID
   * @param req - Card_column creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CardColumn
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.cardColumns.create(123, { title: "example" });
   * ```
   */
  async create(cardTableId: number, req: CreateCardColumnRequest, requestOptions?: RequestOptions): Promise<CardColumn> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    const response = await this.request<CardColumn>(
      {
        service: "CardColumns",
        operation: "CreateCardColumn",
        resourceType: "card_column",
        isMutation: true,
        resourceId: cardTableId,
      },
      (init) =>
        this.client.POST("/card_tables/{cardTableId}/columns.json", {
          ...init,
          params: {
            path: { cardTableId },
          },
          body: {
            title: req.title,
            description: req.description,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.
   * @param cardTableId - The card table ID
   * @param req - Card_column request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.cardColumns.move(123, { sourceId: 1, targetId: 1 });
   * ```
   */
  async move(cardTableId: number, req: MoveCardColumnRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "CardColumns",
        operation: "MoveCardColumn",
        resourceType: "card_column",
        isMutation: true,
        resourceId: cardTableId,
      },
      (init) =>
        this.client.POST("/card_tables/{cardTableId}/moves.json", {
          ...init,
          params: {
            path: { cardTableId },
          },
          body: {
            source_id: req.sourceId,
            target_id: req.targetId,
            position: req.position,
          },
        })
      , requestOptions
    );
  }
}