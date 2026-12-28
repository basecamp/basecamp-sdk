/**
 * Documents service for the Basecamp API.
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

/** Document entity from the Basecamp API. */
export type Document = components["schemas"]["Document"];

/**
 * Request parameters for replace.
 */
export interface ReplaceDocumentRequest {
  /** Title */
  title?: string;
  /** Text content */
  content?: string;
  /** The `content_version` of the read this update is based on. When the
document's title or content has been edited since, Basecamp answers 409
(ContentVersionConflictError) and saves nothing. Send the version you read,
never one fetched just to send: a fresh version always matches, and the
update then erases the edit it should have stopped at. Omitted, the update
goes through unchecked. */
  contentVersion?: string;
}

/**
 * Options for list.
 */
export interface ListDocumentOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageDocumentOptions extends Omit<ListDocumentOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateDocumentRequest {
  /** Title */
  title: string;
  /** Text content */
  content?: string;
  /** Status */
  status?: "active" | "drafted";
  /** Subscriptions */
  subscriptions?: number[];
  /** Visible to clients */
  visibleToClients?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Documents operations.
 */
export class DocumentsService extends BaseService {

  /**
   * Get a single document by id
   * @param documentId - The document ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Document
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.documents.get(123);
   * ```
   */
  async get(documentId: number, requestOptions?: RequestOptions): Promise<Document> {
    const response = await this.request<Document>(
      {
        service: "Documents",
        operation: "GetDocument",
        resourceType: "document",
        isMutation: false,
        resourceId: documentId,
      },
      (init) =>
        this.client.GET("/documents/{documentId}.json", {
          ...init,
          params: {
            path: { documentId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Replace a document with a new complete representation.
   * @param documentId - The document ID
   * @param req - Document request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Document
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.documents.replace(123, { title: "example" });
   * ```
   */
  async replace(documentId: number, req: ReplaceDocumentRequest, requestOptions?: RequestOptions): Promise<Document> {
    // An unset clearable member is sent cleared (x-basecamp-write-semantics
    // explicitClears), so the replace clears it whether or not the server
    // clears what a body omits; a request that sets no member is sent as is.
    const sendClears = [req.title, req.content].some((v) => v != null);
    const response = await this.request<Document>(
      {
        service: "Documents",
        operation: "ReplaceDocument",
        resourceType: "document",
        isMutation: true,
        resourceId: documentId,
      },
      (init) =>
        this.client.PUT("/documents/{documentId}.json", {
          ...init,
          params: {
            path: { documentId },
          },
          body: {
            title: req.title ?? (sendClears ? "" : undefined),
            content: req.content ?? (sendClears ? "" : undefined),
            content_version: req.contentVersion,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Sends exactly the members `req` sets, as ReplaceDocument: nothing unset is
   * filled or cleared, so Basecamp keeps every field the request leaves out. For
   * the SDK's own `update`/`edit` composites; {@link replace} is the public write.
   * @param documentId - The document ID
   * @param req - The members to send
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link replace} returns
   */
  protected async replacePartial(documentId: number, req: Partial<ReplaceDocumentRequest>, requestOptions?: RequestOptions): Promise<Document> {
    const response = await this.request<Document>(
      {
        service: "Documents",
        operation: "ReplaceDocument",
        resourceType: "document",
        isMutation: true,
        resourceId: documentId,
      },
      (init) =>
        this.client.PUT("/documents/{documentId}.json", {
          ...init,
          params: {
            path: { documentId },
          },
          body: {
            title: req.title,
            content: req.content,
            content_version: req.contentVersion,
          } as components["schemas"]["ReplaceDocumentRequestContent"],
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List documents in a vault
   * @param vaultId - The vault ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Document across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.documents.list(123);
   *
   * // With options
   * const filtered = await client.documents.list(123, { page: 1 });
   * ```
   */
  async list(vaultId: number, options?: ListDocumentOptions, requestOptions?: RequestOptions): Promise<ListResult<Document>> {
    return this.requestPaginated<Document>(
      {
        service: "Documents",
        operation: "ListDocuments",
        resourceType: "document",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/documents.json", {
          ...init,
          params: {
            path: { vaultId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List documents in a vault — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param vaultId - The vault ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.documents.listPage(123);
   * if (first.next) {
   *   const second = await client.documents.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(vaultId: number, options?: ListPageDocumentOptions, requestOptions?: RequestOptions): Promise<Page<Document>> {
    return this.requestPage<Document>(
      {
        service: "Documents",
        operation: "ListDocuments",
        resourceType: "document",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/documents.json", {
          ...init,
          params: {
            path: { vaultId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/vaults/{vaultId}/documents.json", params: { vaultId } }, requestOptions
    );
  }

  /**
   * Create a new document in a vault
   * @param vaultId - The vault ID
   * @param req - Document creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Document
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.documents.create(123, { title: "example" });
   * ```
   */
  async create(vaultId: number, req: CreateDocumentRequest, requestOptions?: RequestOptions): Promise<Document> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    const response = await this.request<Document>(
      {
        service: "Documents",
        operation: "CreateDocument",
        resourceType: "document",
        isMutation: true,
        resourceId: vaultId,
      },
      (init) =>
        this.client.POST("/vaults/{vaultId}/documents.json", {
          ...init,
          params: {
            path: { vaultId },
          },
          body: {
            title: req.title,
            content: req.content,
            status: req.status,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }
}