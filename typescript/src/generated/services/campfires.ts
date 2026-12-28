/**
 * Campfires service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import type { RequestBody } from "../../executor.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================

/** Chatbot entity from the Basecamp API. */
export type Chatbot = components["schemas"]["Chatbot"];
/** Campfire entity from the Basecamp API. */
export type Campfire = components["schemas"]["Campfire"];
/** CampfireLine entity from the Basecamp API. */
export type CampfireLine = components["schemas"]["CampfireLine"];

/**
 * Options for listChatbots.
 */
export interface ListChatbotsCampfireOptions extends PaginationOptions {
}

/**
 * Options for listChatbotsPage: those of listChatbots without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListChatbotsPageCampfireOptions extends Omit<ListChatbotsCampfireOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createChatbot.
 */
export interface CreateChatbotCampfireRequest {
  /** Service name */
  serviceName: string;
  /** Command url */
  commandUrl?: string;
}

/**
 * Request parameters for updateChatbot.
 */
export interface UpdateChatbotCampfireRequest {
  /** Service name */
  serviceName: string;
  /** Command url */
  commandUrl?: string;
}

/**
 * Options for list.
 */
export interface ListCampfireOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageCampfireOptions extends Omit<ListCampfireOptions, "maxItems">, PageReadOptions {}

/**
 * Options for listLines.
 */
export interface ListLinesCampfireOptions extends PaginationOptions {
  /** Filter by sort */
  sort?: "created_at" | "updated_at";
  /** Filter by direction */
  direction?: "asc" | "desc";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listLinesPage: those of listLines without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListLinesPageCampfireOptions extends Omit<ListLinesCampfireOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createLine.
 */
export interface CreateLineCampfireRequest {
  /** The message. Required unless `type` is `upload`, which ignores it. */
  content?: string;
  /** Content type */
  contentType?: string;
  /** The ID of the line this one replies to. It must be a line in the same
Campfire (or Ping) that is not trashed or deleted, or the create answers
422 (BC3 #14461). */
  originalId?: number;
  /** The part of the original line being replied to, kept with the reply.
Only used with `original_id`. */
  excerpt?: string;
  /** A unique string the caller generates for this line, up to 255
characters. Repeating a create with the same `uuid` and `content_type`
answers 201 with the line the first attempt created, instead of creating
another; lines are matched per person within a Campfire for one day.
While the first attempt is still running, a repeat can answer 422; send
it again. Without a `uuid`, every request creates a line. */
  uuid?: string;
  /** What to post, when it isn't text: `upload` for one line of files already
uploaded, or `integration_command` for a chatbot's command. Leave it out
for text. */
  type?: string;
  /** The label of a line of files, such as "2 images". Required with a `type`
of `upload`, and only used with it. */
  name?: string;
  /** The `attachable_sgid` of each file, from CreateAttachment. Only used with
a `type` of `upload`. A file that can't be used is left off; when none
can, the create answers 422. */
  sgid?: string[];
  /** The chatbot's name. Required with a `type` of `integration_command`, and
only used with it. `content` is then the message as typed, such as
"!deploy beta". */
  serviceName?: string;
  /** The words after the chatbot's name, such as "beta" in "!deploy beta".
Only used with a `type` of `integration_command`. */
  command?: string;
}

/**
 * Request parameters for updateLine.
 */
export interface UpdateLineCampfireRequest {
  /** The new line content, interpreted as rich text (HTML) */
  content: string;
}

/**
 * Options for listUploads.
 */
export interface ListUploadsCampfireOptions extends PaginationOptions {
  /** Filter by sort */
  sort?: "created_at" | "updated_at";
  /** Filter by direction */
  direction?: "asc" | "desc";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listUploadsPage: those of listUploads without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListUploadsPageCampfireOptions extends Omit<ListUploadsCampfireOptions, "maxItems">, PageReadOptions {}

/**
 * Options for createUpload.
 */
export interface CreateUploadCampfireOptions {
  /** A unique string the caller generates for this upload, up to 255
characters, as on CreateCampfireLine: the line carries it back, and
repeating the upload with it within a day answers with the line the first
attempt created. */
  uuid?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Campfires operations.
 */
export class CampfiresService extends BaseService {

  /**
   * List all chatbots for a campfire
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Chatbot across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.campfires.listChatbots(123, 123);
   * ```
   */
  async listChatbots(bucketId: number, campfireId: number, options?: ListChatbotsCampfireOptions, requestOptions?: RequestOptions): Promise<ListResult<Chatbot>> {
    return this.requestPaginated<Chatbot>(
      {
        service: "Campfires",
        operation: "ListChatbots",
        resourceType: "chatbot",
        isMutation: false,
        projectId: bucketId,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/chats/{campfireId}/integrations.json", {
          ...init,
          params: {
            path: { bucketId, campfireId },
          },
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List all chatbots for a campfire — one page.
   *
   * The single-page read of {@link listChatbots}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.campfires.listChatbotsPage(123, 123);
   * if (first.next) {
   *   const second = await client.campfires.listChatbotsPage(123, 123, { continuation: first.next });
   * }
   * ```
   */
  async listChatbotsPage(bucketId: number, campfireId: number, options?: ListChatbotsPageCampfireOptions, requestOptions?: RequestOptions): Promise<Page<Chatbot>> {
    return this.requestPage<Chatbot>(
      {
        service: "Campfires",
        operation: "ListChatbots",
        resourceType: "chatbot",
        isMutation: false,
        projectId: bucketId,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/chats/{campfireId}/integrations.json", {
          ...init,
          params: {
            path: { bucketId, campfireId },
          },
        })
      , options?.continuation, { path: "/buckets/{bucketId}/chats/{campfireId}/integrations.json", params: { bucketId, campfireId } }, requestOptions
    );
  }

  /**
   * Create a new chatbot for a campfire
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param req - Chatbot creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Chatbot
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.campfires.createChatbot(123, 123, { serviceName: "example" });
   * ```
   */
  async createChatbot(bucketId: number, campfireId: number, req: CreateChatbotCampfireRequest, requestOptions?: RequestOptions): Promise<Chatbot> {
    if (!req.serviceName) {
      throw Errors.validation("Service name is required");
    }
    const response = await this.request<Chatbot>(
      {
        service: "Campfires",
        operation: "CreateChatbot",
        resourceType: "chatbot",
        isMutation: true,
        projectId: bucketId,
        resourceId: campfireId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/chats/{campfireId}/integrations.json", {
          ...init,
          params: {
            path: { bucketId, campfireId },
          },
          body: {
            service_name: req.serviceName,
            command_url: req.commandUrl,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a chatbot by ID
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param chatbotId - The chatbot ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Chatbot
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.campfires.getChatbot(123, 123, 123);
   * ```
   */
  async getChatbot(bucketId: number, campfireId: number, chatbotId: number, requestOptions?: RequestOptions): Promise<Chatbot> {
    const response = await this.request<Chatbot>(
      {
        service: "Campfires",
        operation: "GetChatbot",
        resourceType: "chatbot",
        isMutation: false,
        projectId: bucketId,
        resourceId: chatbotId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}.json", {
          ...init,
          params: {
            path: { bucketId, campfireId, chatbotId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing chatbot
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param chatbotId - The chatbot ID
   * @param req - Chatbot update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Chatbot
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.campfires.updateChatbot(123, 123, 123, { serviceName: "example" });
   * ```
   */
  async updateChatbot(bucketId: number, campfireId: number, chatbotId: number, req: UpdateChatbotCampfireRequest, requestOptions?: RequestOptions): Promise<Chatbot> {
    if (!req.serviceName) {
      throw Errors.validation("Service name is required");
    }
    const response = await this.request<Chatbot>(
      {
        service: "Campfires",
        operation: "UpdateChatbot",
        resourceType: "chatbot",
        isMutation: true,
        projectId: bucketId,
        resourceId: chatbotId,
      },
      (init) =>
        this.client.PUT("/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}.json", {
          ...init,
          params: {
            path: { bucketId, campfireId, chatbotId },
          },
          body: {
            service_name: req.serviceName,
            command_url: req.commandUrl,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a chatbot
   * @param bucketId - The bucket ID
   * @param campfireId - The campfire ID
   * @param chatbotId - The chatbot ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.campfires.deleteChatbot(123, 123, 123);
   * ```
   */
  async deleteChatbot(bucketId: number, campfireId: number, chatbotId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Campfires",
        operation: "DeleteChatbot",
        resourceType: "chatbot",
        isMutation: true,
        projectId: bucketId,
        resourceId: chatbotId,
      },
      (init) =>
        this.client.DELETE("/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}.json", {
          ...init,
          params: {
            path: { bucketId, campfireId, chatbotId },
          },
        })
      , requestOptions
    );
  }

  /**
   * List all campfires across the account
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Campfire across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.campfires.list();
   *
   * // With options
   * const filtered = await client.campfires.list({ page: 1 });
   * ```
   */
  async list(options?: ListCampfireOptions, requestOptions?: RequestOptions): Promise<ListResult<Campfire>> {
    return this.requestPaginated<Campfire>(
      {
        service: "Campfires",
        operation: "ListCampfires",
        resourceType: "campfire",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/chats.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all campfires across the account — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.campfires.listPage();
   * if (first.next) {
   *   const second = await client.campfires.listPage({ continuation: first.next });
   * }
   * ```
   */
  async listPage(options?: ListPageCampfireOptions, requestOptions?: RequestOptions): Promise<Page<Campfire>> {
    return this.requestPage<Campfire>(
      {
        service: "Campfires",
        operation: "ListCampfires",
        resourceType: "campfire",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/chats.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/chats.json", params: {} }, requestOptions
    );
  }

  /**
   * Get a campfire by ID
   * @param campfireId - The campfire ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Campfire
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.campfires.get(123);
   * ```
   */
  async get(campfireId: number, requestOptions?: RequestOptions): Promise<Campfire> {
    const response = await this.request<Campfire>(
      {
        service: "Campfires",
        operation: "GetCampfire",
        resourceType: "campfire",
        isMutation: false,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}.json", {
          ...init,
          params: {
            path: { campfireId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all lines (messages) in a campfire
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every CampfireLine across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.campfires.listLines(123);
   *
   * // With options
   * const filtered = await client.campfires.listLines(123, { sort: "created_at" });
   * ```
   */
  async listLines(campfireId: number, options?: ListLinesCampfireOptions, requestOptions?: RequestOptions): Promise<ListResult<CampfireLine>> {
    return this.requestPaginated<CampfireLine>(
      {
        service: "Campfires",
        operation: "ListCampfireLines",
        resourceType: "campfire_line",
        isMutation: false,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}/lines.json", {
          ...init,
          params: {
            path: { campfireId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all lines (messages) in a campfire — one page.
   *
   * The single-page read of {@link listLines}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.campfires.listLinesPage(123);
   * if (first.next) {
   *   const second = await client.campfires.listLinesPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listLinesPage(campfireId: number, options?: ListLinesPageCampfireOptions, requestOptions?: RequestOptions): Promise<Page<CampfireLine>> {
    return this.requestPage<CampfireLine>(
      {
        service: "Campfires",
        operation: "ListCampfireLines",
        resourceType: "campfire_line",
        isMutation: false,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}/lines.json", {
          ...init,
          params: {
            path: { campfireId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/chats/{campfireId}/lines.json", params: { campfireId } }, requestOptions
    );
  }

  /**
   * Create a new line (message) in a campfire
   * @param campfireId - The campfire ID
   * @param req - Campfire_line creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CampfireLine, or undefined when there is none
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.campfires.createLine(123, { content: "Hello world" });
   * ```
   */
  async createLine(campfireId: number, req: CreateLineCampfireRequest, requestOptions?: RequestOptions): Promise<CampfireLine | undefined> {
    const response = await this.request<CampfireLine>(
      {
        service: "Campfires",
        operation: "CreateCampfireLine",
        resourceType: "campfire_line",
        isMutation: true,
        resourceId: campfireId,
      },
      (init) =>
        this.client.POST("/chats/{campfireId}/lines.json", {
          ...init,
          params: {
            path: { campfireId },
          },
          body: {
            content: req.content,
            content_type: req.contentType,
            original_id: req.originalId,
            excerpt: req.excerpt,
            uuid: req.uuid,
            type: req.type,
            name: req.name,
            sgid: req.sgid,
            service_name: req.serviceName,
            command: req.command,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a campfire line by ID
   * @param campfireId - The campfire ID
   * @param lineId - The line ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CampfireLine
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.campfires.getLine(123, 123);
   * ```
   */
  async getLine(campfireId: number, lineId: number, requestOptions?: RequestOptions): Promise<CampfireLine> {
    const response = await this.request<CampfireLine>(
      {
        service: "Campfires",
        operation: "GetCampfireLine",
        resourceType: "campfire_line",
        isMutation: false,
        resourceId: lineId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}/lines/{lineId}.json", {
          ...init,
          params: {
            path: { campfireId, lineId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing campfire line; the content is always treated as rich text (HTML).
   * @param campfireId - The campfire ID
   * @param lineId - The line ID
   * @param req - Campfire_line update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CampfireLine
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.campfires.updateLine(123, 123, { content: "Hello world" });
   * ```
   */
  async updateLine(campfireId: number, lineId: number, req: UpdateLineCampfireRequest, requestOptions?: RequestOptions): Promise<CampfireLine> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<CampfireLine>(
      {
        service: "Campfires",
        operation: "UpdateCampfireLine",
        resourceType: "campfire_line",
        isMutation: true,
        resourceId: lineId,
      },
      (init) =>
        this.client.PUT("/chats/{campfireId}/lines/{lineId}.json", {
          ...init,
          params: {
            path: { campfireId, lineId },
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
   * Delete a campfire line; allowed for the line's creator or an admin.
   * @param campfireId - The campfire ID
   * @param lineId - The line ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.campfires.deleteLine(123, 123);
   * ```
   */
  async deleteLine(campfireId: number, lineId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Campfires",
        operation: "DeleteCampfireLine",
        resourceType: "campfire_line",
        isMutation: true,
        resourceId: lineId,
      },
      (init) =>
        this.client.DELETE("/chats/{campfireId}/lines/{lineId}.json", {
          ...init,
          params: {
            path: { campfireId, lineId },
          },
        })
      , requestOptions
    );
  }

  /**
   * List uploaded files in a campfire
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every CampfireLine across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.campfires.listUploads(123);
   *
   * // With options
   * const filtered = await client.campfires.listUploads(123, { sort: "created_at" });
   * ```
   */
  async listUploads(campfireId: number, options?: ListUploadsCampfireOptions, requestOptions?: RequestOptions): Promise<ListResult<CampfireLine>> {
    return this.requestPaginated<CampfireLine>(
      {
        service: "Campfires",
        operation: "ListCampfireUploads",
        resourceType: "campfire_upload",
        isMutation: false,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}/uploads.json", {
          ...init,
          params: {
            path: { campfireId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List uploaded files in a campfire — one page.
   *
   * The single-page read of {@link listUploads}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param campfireId - The campfire ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.campfires.listUploadsPage(123);
   * if (first.next) {
   *   const second = await client.campfires.listUploadsPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listUploadsPage(campfireId: number, options?: ListUploadsPageCampfireOptions, requestOptions?: RequestOptions): Promise<Page<CampfireLine>> {
    return this.requestPage<CampfireLine>(
      {
        service: "Campfires",
        operation: "ListCampfireUploads",
        resourceType: "campfire_upload",
        isMutation: false,
        resourceId: campfireId,
      },
      (init) =>
        this.client.GET("/chats/{campfireId}/uploads.json", {
          ...init,
          params: {
            path: { campfireId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/chats/{campfireId}/uploads.json", params: { campfireId } }, requestOptions
    );
  }

  /**
   * Upload a file to a campfire
   * @param campfireId - The campfire ID
   * @param data - Binary file data to upload: bytes, a string, or a RequestBody (a Blob or a stream factory, with optional length and onProgress)
   * @param contentType - MIME type of the file (e.g., "image/png", "application/pdf")
   * @param name - Filename for the uploaded file (e.g. "report.pdf").
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CampfireLine
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.campfires.createUpload(123, fileData, "image/png", "name");
   * ```
   */
  async createUpload(campfireId: number, data: ArrayBuffer | Uint8Array | string | RequestBody, contentType: string, name: string, options?: CreateUploadCampfireOptions, requestOptions?: RequestOptions): Promise<CampfireLine> {
    const response = await this.request<CampfireLine>(
      {
        service: "Campfires",
        operation: "CreateCampfireUpload",
        resourceType: "campfire_upload",
        isMutation: true,
        resourceId: campfireId,
      },
      (init) =>
        this.client.POST("/chats/{campfireId}/uploads.json", {
          ...this.rawBody(init, data),
          params: {
            path: { campfireId },
            query: { name: name, uuid: options?.uuid },
            // eslint-disable-next-line @typescript-eslint/no-explicit-any
            header: { "Content-Type": contentType } as any,
          },
        })
      , requestOptions
    );
    return response;
  }
}