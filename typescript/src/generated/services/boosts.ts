/**
 * Boosts service for the Basecamp API.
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

// =============================================================================
// Types
// =============================================================================

/** Boost entity from the Basecamp API. */
export type Boost = components["schemas"]["Boost"];

/**
 * Request parameters for update.
 */
export interface UpdateBoostRequest {
  /** Text content */
  content: string;
}

/**
 * Options for listForRecording.
 */
export interface ListForRecordingBoostOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listForRecordingPage: those of listForRecording without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListForRecordingPageBoostOptions extends Omit<ListForRecordingBoostOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createForRecording.
 */
export interface CreateForRecordingBoostRequest {
  /** Text content */
  content: string;
}

/**
 * Options for listForEvent.
 */
export interface ListForEventBoostOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listForEventPage: those of listForEvent without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListForEventPageBoostOptions extends Omit<ListForEventBoostOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createForEvent.
 */
export interface CreateForEventBoostRequest {
  /** Text content */
  content: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Boosts operations.
 */
export class BoostsService extends BaseService {

  /**
   * Get a single boost
   * @param boostId - The boost ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Boost
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.boosts.get(123);
   * ```
   */
  async get(boostId: number, requestOptions?: RequestOptions): Promise<Boost> {
    const response = await this.request<Boost>(
      {
        service: "Boosts",
        operation: "GetBoost",
        resourceType: "boost",
        isMutation: false,
        resourceId: boostId,
      },
      (init) =>
        this.client.GET("/boosts/{boostId}.json", {
          ...init,
          params: {
            path: { boostId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Replace the content of a boost. Only the boost's creator may update it: an
   * @param boostId - The boost ID
   * @param req - Boost update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Boost
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.boosts.update(123, { content: "Hello world" });
   * ```
   */
  async update(boostId: number, req: UpdateBoostRequest, requestOptions?: RequestOptions): Promise<Boost> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<Boost>(
      {
        service: "Boosts",
        operation: "UpdateBoost",
        resourceType: "boost",
        isMutation: true,
        resourceId: boostId,
      },
      (init) =>
        this.client.PUT("/boosts/{boostId}.json", {
          ...init,
          params: {
            path: { boostId },
          },
          body: {
            content: req.content,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a boost
   * @param boostId - The boost ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.boosts.delete(123);
   * ```
   */
  async delete(boostId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Boosts",
        operation: "DeleteBoost",
        resourceType: "boost",
        isMutation: true,
        resourceId: boostId,
      },
      (init) =>
        this.client.DELETE("/boosts/{boostId}.json", {
          ...init,
          params: {
            path: { boostId },
          },
        })
      , requestOptions
    );
  }

  /**
   * List boosts on a recording
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Boost across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.boosts.listForRecording(123);
   *
   * // With options
   * const filtered = await client.boosts.listForRecording(123, { page: 1 });
   * ```
   */
  async listForRecording(recordingId: number, options?: ListForRecordingBoostOptions, requestOptions?: RequestOptions): Promise<ListResult<Boost>> {
    return this.requestPaginated<Boost>(
      {
        service: "Boosts",
        operation: "ListRecordingBoosts",
        resourceType: "recording_boost",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List boosts on a recording — one page.
   *
   * The single-page read of {@link listForRecording}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param recordingId - The recording ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.boosts.listForRecordingPage(123);
   * if (first.next) {
   *   const second = await client.boosts.listForRecordingPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listForRecordingPage(recordingId: number, options?: ListForRecordingPageBoostOptions, requestOptions?: RequestOptions): Promise<Page<Boost>> {
    return this.requestPage<Boost>(
      {
        service: "Boosts",
        operation: "ListRecordingBoosts",
        resourceType: "recording_boost",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/boosts.json", params: { recordingId } }, requestOptions
    );
  }

  /**
   * Create a boost on a recording
   * @param recordingId - The recording ID
   * @param req - Recording_boost creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Boost
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.boosts.createForRecording(123, { content: "Hello world" });
   * ```
   */
  async createForRecording(recordingId: number, req: CreateForRecordingBoostRequest, requestOptions?: RequestOptions): Promise<Boost> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<Boost>(
      {
        service: "Boosts",
        operation: "CreateRecordingBoost",
        resourceType: "recording_boost",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            content: req.content,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
   * @param recordingId - The recording ID
   * @param eventId - The event ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Boost across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.boosts.listForEvent(123, 123);
   *
   * // With options
   * const filtered = await client.boosts.listForEvent(123, 123, { page: 1 });
   * ```
   */
  async listForEvent(recordingId: number, eventId: number, options?: ListForEventBoostOptions, requestOptions?: RequestOptions): Promise<ListResult<Boost>> {
    return this.requestPaginated<Boost>(
      {
        service: "Boosts",
        operation: "ListEventBoosts",
        resourceType: "event_boost",
        isMutation: false,
        resourceId: eventId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/events/{eventId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId, eventId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404. — one page.
   *
   * The single-page read of {@link listForEvent}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param recordingId - The recording ID
   * @param eventId - The event ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.boosts.listForEventPage(123, 123);
   * if (first.next) {
   *   const second = await client.boosts.listForEventPage(123, 123, { continuation: first.next });
   * }
   * ```
   */
  async listForEventPage(recordingId: number, eventId: number, options?: ListForEventPageBoostOptions, requestOptions?: RequestOptions): Promise<Page<Boost>> {
    return this.requestPage<Boost>(
      {
        service: "Boosts",
        operation: "ListEventBoosts",
        resourceType: "event_boost",
        isMutation: false,
        resourceId: eventId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/events/{eventId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId, eventId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/events/{eventId}/boosts.json", params: { recordingId, eventId } }, requestOptions
    );
  }

  /**
   * Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
   * @param recordingId - The recording ID
   * @param eventId - The event ID
   * @param req - Event_boost creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Boost
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.boosts.createForEvent(123, 123, { content: "Hello world" });
   * ```
   */
  async createForEvent(recordingId: number, eventId: number, req: CreateForEventBoostRequest, requestOptions?: RequestOptions): Promise<Boost> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<Boost>(
      {
        service: "Boosts",
        operation: "CreateEventBoost",
        resourceType: "event_boost",
        isMutation: true,
        resourceId: eventId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/events/{eventId}/boosts.json", {
          ...init,
          params: {
            path: { recordingId, eventId },
          },
          body: {
            content: req.content,
          },
        })
      , requestOptions
    );
    return response;
  }
}