/**
 * CardSteps service for the Basecamp API.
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

/** Subtask entity from the Basecamp API. */
export type Subtask = components["schemas"]["Subtask"];
/** @deprecated renamed to Subtask, the same Kanban::Step record. */
export type CardStep = Subtask;

/**
 * Request parameters for reposition.
 */
export interface RepositionCardStepRequest {
  /** Source id */
  sourceId: number;
  /** The 1-based position to move it to (1 = top), the same `reposition_to`
a to-do uses. bc3's doc said "Zero indexed" until BC3 #12659 corrected
it; the server never was. */
  position: number;
}

/**
 * Request parameters for create.
 */
export interface CreateCardStepRequest {
  /** Title */
  title: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
}

/**
 * Request parameters for update.
 */
export interface UpdateCardStepRequest {
  /** Title */
  title?: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
}

/**
 * Request parameters for setCompletion.
 */
export interface SetCompletionCardStepRequest {
  /** Set to "on" to complete the step, "" (empty) to uncomplete */
  completion: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for CardSteps operations.
 */
export class CardStepsService extends BaseService {

  /**
   * Reposition a step within a card
   * @param cardId - The card ID
   * @param req - Card_step request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.cardSteps.reposition(123, { sourceId: 1, position: 1 });
   * ```
   */
  async reposition(cardId: number, req: RepositionCardStepRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "CardSteps",
        operation: "RepositionCardStep",
        resourceType: "card_step",
        isMutation: true,
        resourceId: cardId,
      },
      (init) =>
        this.client.POST("/card_tables/cards/{cardId}/positions.json", {
          ...init,
          params: {
            path: { cardId },
          },
          body: {
            source_id: req.sourceId,
            position: req.position,
          },
        })
      , requestOptions
    );
  }

  /**
   * Create a step on a card
   * @param cardId - The card ID
   * @param req - Card_step creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.cardSteps.create(123, { title: "example" });
   * ```
   */
  async create(cardId: number, req: CreateCardStepRequest, requestOptions?: RequestOptions): Promise<Subtask> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Subtask>(
      {
        service: "CardSteps",
        operation: "CreateCardStep",
        resourceType: "card_step",
        isMutation: true,
        resourceId: cardId,
      },
      (init) =>
        this.client.POST("/card_tables/cards/{cardId}/steps.json", {
          ...init,
          params: {
            path: { cardId },
          },
          body: {
            title: req.title,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a step by ID
   * @param stepId - The step ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.cardSteps.get(123);
   * ```
   */
  async get(stepId: number, requestOptions?: RequestOptions): Promise<Subtask> {
    const response = await this.request<Subtask>(
      {
        service: "CardSteps",
        operation: "GetCardStep",
        resourceType: "card_step",
        isMutation: false,
        resourceId: stepId,
      },
      (init) =>
        this.client.GET("/card_tables/steps/{stepId}.json", {
          ...init,
          params: {
            path: { stepId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing step
   * @param stepId - The step ID
   * @param req - Card_step update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.cardSteps.update(123, { title: "example" });
   * ```
   */
  async update(stepId: number, req: UpdateCardStepRequest, requestOptions?: RequestOptions): Promise<Subtask> {
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Subtask>(
      {
        service: "CardSteps",
        operation: "UpdateCardStep",
        resourceType: "card_step",
        isMutation: true,
        resourceId: stepId,
      },
      (init) =>
        this.client.PUT("/card_tables/steps/{stepId}.json", {
          ...init,
          params: {
            path: { stepId },
          },
          body: {
            title: req.title,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
   * @param stepId - The step ID
   * @param req - Card_step_completion request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.cardSteps.setCompletion(123, { completion: "example" });
   * ```
   */
  async setCompletion(stepId: number, req: SetCompletionCardStepRequest, requestOptions?: RequestOptions): Promise<Subtask> {
    if (!req.completion) {
      throw Errors.validation("Completion is required");
    }
    const response = await this.request<Subtask>(
      {
        service: "CardSteps",
        operation: "SetCardStepCompletion",
        resourceType: "card_step_completion",
        isMutation: true,
        resourceId: stepId,
      },
      (init) =>
        this.client.PUT("/card_tables/steps/{stepId}/completions.json", {
          ...init,
          params: {
            path: { stepId },
          },
          body: {
            completion: req.completion,
          },
        })
      , requestOptions
    );
    return response;
  }
}