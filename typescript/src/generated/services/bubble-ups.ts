/**
 * BubbleUps service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import type { BubbleUpLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================


/**
 * Request parameters for createBubbleUp.
 */
export interface CreateBubbleUpBubbleUpRequest {
  /** Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
`"now"` for the immediate case. */
  at?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for BubbleUps operations.
 */
export class BubbleUpsService extends BaseService {

  /**
   * Bubble up a recording for the current user, resurfacing it in the current
   * @param recordingId - The recording ID
   * @param req - Bubble_up creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * await client.bubbleUps.createBubbleUp(123, { });
   * ```
   */
  async createBubbleUp(recordingId: number, req: CreateBubbleUpBubbleUpRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "BubbleUps",
        operation: "CreateBubbleUp",
        resourceType: "bubble_up",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/bubble_up.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            at: req.at,
          },
        })
      , requestOptions
    );
  }

  /**
   * Bubble up a recording for the current user, resurfacing it in the current
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a BubbleUp link.
   * @param link - A BubbleUpLink read from a model, or rebuilt with `bubbleUpLink(url)`
   * @param req - The request body, exactly as {@link createBubbleUp} takes it
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a BubbleUp link of this client's origin and account
   */
  async createBubbleUpByLink(link: BubbleUpLink, req: CreateBubbleUpBubbleUpRequest, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "BubbleUp", "bubble_up");
    const info = {
      service: "BubbleUps",
      operation: "CreateBubbleUp",
      resourceType: "bubble_up",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("POST", info, url, init, {
          at: req.at,
        }),
      requestOptions,
    );
  }

  /**
   * Remove the current user's bubble-up from a recording.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.bubbleUps.deleteBubbleUp(123);
   * ```
   */
  async deleteBubbleUp(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "BubbleUps",
        operation: "DeleteBubbleUp",
        resourceType: "bubble_up",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.DELETE("/recordings/{recordingId}/bubble_up.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Remove the current user's bubble-up from a recording.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a BubbleUp link.
   * @param link - A BubbleUpLink read from a model, or rebuilt with `bubbleUpLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a BubbleUp link of this client's origin and account
   */
  async deleteBubbleUpByLink(link: BubbleUpLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "BubbleUp", "bubble_up");
    const info = {
      service: "BubbleUps",
      operation: "DeleteBubbleUp",
      resourceType: "bubble_up",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }
}