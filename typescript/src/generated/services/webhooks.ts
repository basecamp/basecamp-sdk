/**
 * Webhooks service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================

/** Webhook entity from the Basecamp API. */
export type Webhook = components["schemas"]["Webhook"];

/**
 * Options for list.
 */
export interface ListWebhookOptions extends PaginationOptions {
}

/**
 * Request parameters for create.
 */
export interface CreateWebhookRequest {
  /** Payload url */
  payloadUrl: string;
  /** Types */
  types: string[];
  /** Active */
  active?: boolean;
}

/**
 * Request parameters for update.
 */
export interface UpdateWebhookRequest {
  /** Payload url */
  payloadUrl?: string;
  /** Types */
  types?: string[];
  /** Active */
  active?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Webhooks operations.
 */
export class WebhooksService extends BaseService {

  /**
   * List all webhooks for a project
   * @param bucketId - The bucket ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Webhook across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.webhooks.list(123);
   * ```
   */
  async list(bucketId: number, options?: ListWebhookOptions, requestOptions?: RequestOptions): Promise<ListResult<Webhook>> {
    return this.requestPaginated(
      {
        service: "Webhooks",
        operation: "ListWebhooks",
        resourceType: "webhook",
        isMutation: false,
        projectId: bucketId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/webhooks.json", {
          ...init,
          params: {
            path: { bucketId },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Create a new webhook for a project
   * @param bucketId - The bucket ID
   * @param req - Webhook creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Webhook
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.webhooks.create(123, { payloadUrl: "example", types: [1234] });
   * ```
   */
  async create(bucketId: number, req: CreateWebhookRequest, requestOptions?: RequestOptions): Promise<Webhook> {
    if (!req.payloadUrl) {
      throw Errors.validation("Payload url is required");
    }
    if (!req.types) {
      throw Errors.validation("Types is required");
    }
    const response = await this.request(
      {
        service: "Webhooks",
        operation: "CreateWebhook",
        resourceType: "webhook",
        isMutation: true,
        projectId: bucketId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/webhooks.json", {
          ...init,
          params: {
            path: { bucketId },
          },
          body: {
            payload_url: req.payloadUrl,
            types: req.types,
            active: req.active,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single webhook by id
   * @param webhookId - The webhook ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Webhook
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.webhooks.get(123);
   * ```
   */
  async get(webhookId: number, requestOptions?: RequestOptions): Promise<Webhook> {
    const response = await this.request(
      {
        service: "Webhooks",
        operation: "GetWebhook",
        resourceType: "webhook",
        isMutation: false,
        resourceId: webhookId,
      },
      (init) =>
        this.client.GET("/webhooks/{webhookId}", {
          ...init,
          params: {
            path: { webhookId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing webhook
   * @param webhookId - The webhook ID
   * @param req - Webhook update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Webhook
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.webhooks.update(123, { });
   * ```
   */
  async update(webhookId: number, req: UpdateWebhookRequest, requestOptions?: RequestOptions): Promise<Webhook> {
    const response = await this.request(
      {
        service: "Webhooks",
        operation: "UpdateWebhook",
        resourceType: "webhook",
        isMutation: true,
        resourceId: webhookId,
      },
      (init) =>
        this.client.PUT("/webhooks/{webhookId}", {
          ...init,
          params: {
            path: { webhookId },
          },
          body: {
            payload_url: req.payloadUrl,
            types: req.types,
            active: req.active,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a webhook
   * @param webhookId - The webhook ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.webhooks.delete(123);
   * ```
   */
  async delete(webhookId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Webhooks",
        operation: "DeleteWebhook",
        resourceType: "webhook",
        isMutation: true,
        resourceId: webhookId,
      },
      (init) =>
        this.client.DELETE("/webhooks/{webhookId}", {
          ...init,
          params: {
            path: { webhookId },
          },
        })
      , requestOptions
    );
  }
}