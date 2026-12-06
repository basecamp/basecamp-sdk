/**
 * Tools service for the Basecamp API.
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

/** Tool entity from the Basecamp API. */
export type Tool = components["schemas"]["Tool"];

/**
 * Request parameters for create.
 */
export interface CreateToolRequest {
  /** Tool type to add to the project dock. Values: Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault. */
  toolType: string;
  /** Title for the new tool. When omitted, Basecamp assigns the next available default title for the tool type. */
  title?: string;
  /** Create the tool already visible to clients. Honored only for tool types that manage their own client visibility (Chat::Transcript, Kanban::Board), which otherwise start hidden; every other tool type ignores it and inherits the project default. */
  visibleToClients?: boolean;
}

/**
 * Request parameters for update.
 */
export interface UpdateToolRequest {
  /** Title */
  title: string;
}

/**
 * Request parameters for reposition.
 */
export interface RepositionToolRequest {
  /** Position for ordering (1-based) */
  position: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Tools operations.
 */
export class ToolsService extends BaseService {

  /**
   * Create a tool in a project dock
   * @param bucketId - The bucket ID
   * @param req - Tool creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Tool
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.tools.create(123, { toolType: "example" });
   * ```
   */
  async create(bucketId: number, req: CreateToolRequest, requestOptions?: RequestOptions): Promise<Tool> {
    if (!req.toolType) {
      throw Errors.validation("Tool type is required");
    }
    const response = await this.request<Tool>(
      {
        service: "Tools",
        operation: "CreateTool",
        resourceType: "tool",
        isMutation: true,
        projectId: bucketId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/dock/tools.json", {
          ...init,
          params: {
            path: { bucketId },
          },
          body: {
            tool_type: req.toolType,
            title: req.title,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a dock tool by id
   * @param toolId - The tool ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Tool
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.tools.get(123);
   * ```
   */
  async get(toolId: number, requestOptions?: RequestOptions): Promise<Tool> {
    const response = await this.request<Tool>(
      {
        service: "Tools",
        operation: "GetTool",
        resourceType: "tool",
        isMutation: false,
        resourceId: toolId,
      },
      (init) =>
        this.client.GET("/dock/tools/{toolId}.json", {
          ...init,
          params: {
            path: { toolId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update (rename) an existing tool
   * @param toolId - The tool ID
   * @param req - Tool update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Tool
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.tools.update(123, { title: "example" });
   * ```
   */
  async update(toolId: number, req: UpdateToolRequest, requestOptions?: RequestOptions): Promise<Tool> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    const response = await this.request<Tool>(
      {
        service: "Tools",
        operation: "UpdateTool",
        resourceType: "tool",
        isMutation: true,
        resourceId: toolId,
      },
      (init) =>
        this.client.PUT("/dock/tools/{toolId}.json", {
          ...init,
          params: {
            path: { toolId },
          },
          body: {
            title: req.title,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool.
   * @param toolId - The tool ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.tools.delete(123);
   * ```
   */
  async delete(toolId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Tools",
        operation: "DeleteTool",
        resourceType: "tool",
        isMutation: true,
        resourceId: toolId,
      },
      (init) =>
        this.client.DELETE("/dock/tools/{toolId}.json", {
          ...init,
          params: {
            path: { toolId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Enable a tool (show it on the project dock)
   * @param toolId - The tool ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.tools.enable(123);
   * ```
   */
  async enable(toolId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Tools",
        operation: "EnableTool",
        resourceType: "tool",
        isMutation: true,
        resourceId: toolId,
      },
      (init) =>
        this.client.POST("/recordings/{toolId}/position.json", {
          ...init,
          params: {
            path: { toolId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Reposition a tool on the project dock
   * @param toolId - The tool ID
   * @param req - Tool request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.tools.reposition(123, { position: 1 });
   * ```
   */
  async reposition(toolId: number, req: RepositionToolRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Tools",
        operation: "RepositionTool",
        resourceType: "tool",
        isMutation: true,
        resourceId: toolId,
      },
      (init) =>
        this.client.PUT("/recordings/{toolId}/position.json", {
          ...init,
          params: {
            path: { toolId },
          },
          body: {
            position: req.position,
          },
        })
      , requestOptions
    );
  }

  /**
   * Disable a tool (hide it from the project dock)
   * @param toolId - The tool ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.tools.disable(123);
   * ```
   */
  async disable(toolId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Tools",
        operation: "DisableTool",
        resourceType: "tool",
        isMutation: true,
        resourceId: toolId,
      },
      (init) =>
        this.client.DELETE("/recordings/{toolId}/position.json", {
          ...init,
          params: {
            path: { toolId },
          },
        })
      , requestOptions
    );
  }
}