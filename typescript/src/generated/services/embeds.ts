/**
 * Embeds service for the Basecamp API.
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


/**
 * Request parameters for create.
 */
export interface CreateEmbedRequest {
  /** The URL of the content to embed. */
  url: string;
}

/**
 * Request parameters for createLinkPreview.
 */
export interface CreateLinkPreviewEmbedRequest {
  /** The address of the page. */
  url: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Embeds operations.
 */
export class EmbedsService extends BaseService {

  /**
   * Create an embed for a URL, or return the one Basecamp already has for it.
   * @param req - Embed creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The embed
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.embeds.create({ url: "example" });
   * ```
   */
  async create(req: CreateEmbedRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateEmbedResponseContent"]> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    const response = await this.request<components["schemas"]["CreateEmbedResponseContent"]>(
      {
        service: "Embeds",
        operation: "CreateEmbed",
        resourceType: "embed",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/embeds.json", {
          ...init,
          body: {
            url: req.url,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get an embed by its sgid.
   * @param sgid - An embed's signed global id, an opaque string.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The embed
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.embeds.get("example");
   * ```
   */
  async get(sgid: string, requestOptions?: RequestOptions): Promise<components["schemas"]["GetEmbedResponseContent"]> {
    const response = await this.request<components["schemas"]["GetEmbedResponseContent"]>(
      {
        service: "Embeds",
        operation: "GetEmbed",
        resourceType: "embed",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/embeds/{sgid}.json", {
          ...init,
          params: {
            path: { sgid },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a web page's title, description and picture, or nothing if it has none.
   * @param req - Link_preview creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The link_preview, or undefined when there is none
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.embeds.createLinkPreview({ url: "example" });
   * ```
   */
  async createLinkPreview(req: CreateLinkPreviewEmbedRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateLinkPreviewResponseContent"] | undefined> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    const response = await this.request<components["schemas"]["CreateLinkPreviewResponseContent"]>(
      {
        service: "Embeds",
        operation: "CreateLinkPreview",
        resourceType: "link_preview",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/unfurl_link.json", {
          ...init,
          body: {
            url: req.url,
          },
        })
      , requestOptions
    );
    return response;
  }
}