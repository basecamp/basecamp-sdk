/**
 * Cards service for the Basecamp API.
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
import { isCalendarDate } from "../../calendar-date.js";

// =============================================================================
// Types
// =============================================================================

/** Card entity from the Basecamp API. */
export type Card = components["schemas"]["Card"];

/**
 * Request parameters for updateVerbatim.
 */
export interface UpdateVerbatimCardRequest {
  /** Title */
  title?: string;
  /** Text content */
  content?: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
  /** Notify people newly assigned through assignee_ids in this same request.
Off unless true, and has no effect without assignee_ids: people already
assigned are not notified again. */
  notify?: boolean;
}

/**
 * Request parameters for assign.
 */
export interface AssignCardRequest {
  /** The id of the person to assign, as a string, or `me` for the current
person. Replaces everyone assigned to the card now. */
  assigneeId: string;
}

/**
 * Request parameters for move.
 */
export interface MoveCardRequest {
  /** Any column in the card's project, on this or another card table, or a
wormhole id to send the card to another project. */
  columnId: number;
  /** 1-indexed position within the destination column. Defaults to 1 (top). */
  position?: number;
}

/**
 * Options for list.
 */
export interface ListCardOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageCardOptions extends Omit<ListCardOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateCardRequest {
  /** Title */
  title: string;
  /** Text content */
  content?: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** People to assign to the new card. BC3 keeps only the ids it finds among
the card table's reachable people and silently drops the rest. */
  assigneeIds?: number[];
  /** Notify the people assigned through assignee_ids. Off unless true. */
  notify?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Cards operations.
 */
export class CardsService extends BaseService {

  /**
   * Get a card by ID
   * @param cardId - The card ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Card
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.cards.get(123);
   * ```
   */
  async get(cardId: number, requestOptions?: RequestOptions): Promise<Card> {
    const response = await this.request<Card>(
      {
        service: "Cards",
        operation: "GetCard",
        resourceType: "card",
        isMutation: false,
        resourceId: cardId,
      },
      (init) =>
        this.client.GET("/card_tables/cards/{cardId}.json", {
          ...init,
          params: {
            path: { cardId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing card
   * @param cardId - The card ID
   * @param req - Card update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Card
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.cards.updateVerbatim(123, { title: "example" });
   * ```
   */
  async updateVerbatim(cardId: number, req: UpdateVerbatimCardRequest, requestOptions?: RequestOptions): Promise<Card> {
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Card>(
      {
        service: "Cards",
        operation: "UpdateCard",
        resourceType: "card",
        isMutation: true,
        resourceId: cardId,
      },
      (init) =>
        this.client.PUT("/card_tables/cards/{cardId}.json", {
          ...init,
          params: {
            path: { cardId },
          },
          body: {
            title: req.title,
            content: req.content,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
            notify: req.notify,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Assign a card to one person, replacing its assignees and notifying the new one.
   * @param cardId - The card ID
   * @param req - Card request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Card
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.cards.assign(123, { assigneeId: "example" });
   * ```
   */
  async assign(cardId: number, req: AssignCardRequest, requestOptions?: RequestOptions): Promise<Card> {
    if (!req.assigneeId) {
      throw Errors.validation("Assignee id is required");
    }
    const response = await this.request<Card>(
      {
        service: "Cards",
        operation: "AssignCard",
        resourceType: "card",
        isMutation: true,
        resourceId: cardId,
      },
      (init) =>
        this.client.POST("/card_tables/cards/{cardId}/assignments.json", {
          ...init,
          params: {
            path: { cardId },
          },
          body: {
            assignee_id: req.assigneeId,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
   * @param cardId - The card ID
   * @param req - Card request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.cards.move(123, { columnId: 1 });
   * ```
   */
  async move(cardId: number, req: MoveCardRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Cards",
        operation: "MoveCard",
        resourceType: "card",
        isMutation: true,
        resourceId: cardId,
      },
      (init) =>
        this.client.POST("/card_tables/cards/{cardId}/moves.json", {
          ...init,
          params: {
            path: { cardId },
          },
          body: {
            column_id: req.columnId,
            position: req.position,
          },
        })
      , requestOptions
    );
  }

  /**
   * List cards in a column
   * @param columnId - The column ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Card across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.cards.list(123);
   *
   * // With options
   * const filtered = await client.cards.list(123, { page: 1 });
   * ```
   */
  async list(columnId: number, options?: ListCardOptions, requestOptions?: RequestOptions): Promise<ListResult<Card>> {
    return this.requestPaginated<Card>(
      {
        service: "Cards",
        operation: "ListCards",
        resourceType: "card",
        isMutation: false,
        resourceId: columnId,
      },
      (init) =>
        this.client.GET("/card_tables/lists/{columnId}/cards.json", {
          ...init,
          params: {
            path: { columnId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List cards in a column — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param columnId - The column ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.cards.listPage(123);
   * if (first.next) {
   *   const second = await client.cards.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(columnId: number, options?: ListPageCardOptions, requestOptions?: RequestOptions): Promise<Page<Card>> {
    return this.requestPage<Card>(
      {
        service: "Cards",
        operation: "ListCards",
        resourceType: "card",
        isMutation: false,
        resourceId: columnId,
      },
      (init) =>
        this.client.GET("/card_tables/lists/{columnId}/cards.json", {
          ...init,
          params: {
            path: { columnId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/card_tables/lists/{columnId}/cards.json", params: { columnId } }, requestOptions
    );
  }

  /**
   * Create a card in a column
   * @param columnId - The column ID
   * @param req - Card creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Card
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.cards.create(123, { title: "example" });
   * ```
   */
  async create(columnId: number, req: CreateCardRequest, requestOptions?: RequestOptions): Promise<Card> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Card>(
      {
        service: "Cards",
        operation: "CreateCard",
        resourceType: "card",
        isMutation: true,
        resourceId: columnId,
      },
      (init) =>
        this.client.POST("/card_tables/lists/{columnId}/cards.json", {
          ...init,
          params: {
            path: { columnId },
          },
          body: {
            title: req.title,
            content: req.content,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
            notify: req.notify,
          },
        })
      , requestOptions
    );
    return response;
  }
}