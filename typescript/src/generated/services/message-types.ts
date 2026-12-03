/**
 * MessageTypes service for the Basecamp API.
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

/** MessageType entity from the Basecamp API. */
export type MessageType = components["schemas"]["MessageType"];

/**
 * Options for list.
 */
export interface ListMessageTypeOptions extends PaginationOptions {
}

/**
 * Request parameters for create.
 */
export interface CreateMessageTypeRequest {
  /** Display name */
  name: string;
  /** Icon identifier */
  icon: string;
}

/**
 * Request parameters for update.
 */
export interface UpdateMessageTypeRequest {
  /** Display name */
  name?: string;
  /** Icon identifier */
  icon?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for MessageTypes operations.
 */
export class MessageTypesService extends BaseService {

  /**
   * List message types in a project
   * @param bucketId - The bucket ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every MessageType across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.messageTypes.list(123);
   * ```
   */
  async list(bucketId: number, options?: ListMessageTypeOptions, requestOptions?: RequestOptions): Promise<ListResult<MessageType>> {
    return this.requestPaginated(
      {
        service: "MessageTypes",
        operation: "ListMessageTypes",
        resourceType: "message_type",
        isMutation: false,
        projectId: bucketId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/categories.json", {
          ...init,
          params: {
            path: { bucketId },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Create a new message type in a project
   * @param bucketId - The bucket ID
   * @param req - Message_type creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The MessageType
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.messageTypes.create(123, { name: "My example", icon: "example" });
   * ```
   */
  async create(bucketId: number, req: CreateMessageTypeRequest, requestOptions?: RequestOptions): Promise<MessageType> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    if (!req.icon) {
      throw Errors.validation("Icon is required");
    }
    const response = await this.request(
      {
        service: "MessageTypes",
        operation: "CreateMessageType",
        resourceType: "message_type",
        isMutation: true,
        projectId: bucketId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/categories.json", {
          ...init,
          params: {
            path: { bucketId },
          },
          body: {
            name: req.name,
            icon: req.icon,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single message type by id
   * @param bucketId - The bucket ID
   * @param typeId - The type ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The MessageType
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.messageTypes.get(123, 123);
   * ```
   */
  async get(bucketId: number, typeId: number, requestOptions?: RequestOptions): Promise<MessageType> {
    const response = await this.request(
      {
        service: "MessageTypes",
        operation: "GetMessageType",
        resourceType: "message_type",
        isMutation: false,
        projectId: bucketId,
        resourceId: typeId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/categories/{typeId}", {
          ...init,
          params: {
            path: { bucketId, typeId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing message type
   * @param bucketId - The bucket ID
   * @param typeId - The type ID
   * @param req - Message_type update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The MessageType
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.messageTypes.update(123, 123, { });
   * ```
   */
  async update(bucketId: number, typeId: number, req: UpdateMessageTypeRequest, requestOptions?: RequestOptions): Promise<MessageType> {
    const response = await this.request(
      {
        service: "MessageTypes",
        operation: "UpdateMessageType",
        resourceType: "message_type",
        isMutation: true,
        projectId: bucketId,
        resourceId: typeId,
      },
      (init) =>
        this.client.PUT("/buckets/{bucketId}/categories/{typeId}", {
          ...init,
          params: {
            path: { bucketId, typeId },
          },
          body: {
            name: req.name,
            icon: req.icon,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a message type
   * @param bucketId - The bucket ID
   * @param typeId - The type ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.messageTypes.delete(123, 123);
   * ```
   */
  async delete(bucketId: number, typeId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MessageTypes",
        operation: "DeleteMessageType",
        resourceType: "message_type",
        isMutation: true,
        projectId: bucketId,
        resourceId: typeId,
      },
      (init) =>
        this.client.DELETE("/buckets/{bucketId}/categories/{typeId}", {
          ...init,
          params: {
            path: { bucketId, typeId },
          },
        })
      , requestOptions
    );
  }
}