/**
 * GoogleDocuments service for the Basecamp API.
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

/** GoogleDocument entity from the Basecamp API. */
export type GoogleDocument = components["schemas"]["GoogleDocument"];

/**
 * Request parameters for createGoogleDocument.
 */
export interface CreateGoogleDocumentGoogleDocumentRequest {
  /** Url */
  url: string;
  /** One of "doc", "sheet", "slide", "other". Values from bc3
app/models/google_document.rb (`enum :document_type`). On the way in an
unrecognized value is rejected up front with a field-keyed 422
({"errors": {"document_type": ["is not a valid document type"]}}) rather
than reaching validation.
Open: Basecamp can add a value. A value this SDK does not list still decodes,
keeps its exact string, and is sent back unchanged. */
  documentType: components["schemas"]["GoogleDocumentType"];
  /** Title */
  title?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** active|drafted — defaults to drafted */
  status?: string;
  /** Subscriptions */
  subscriptions?: number[];
  /** Whether the document is visible to the project's clients. Applies only
when creating directly in the tool's vault — an item created inside a
folder inherits the folder's visibility and ignores this. A client caller
always creates client-visible records regardless of what is sent. */
  visibleToClients?: boolean;
}

/**
 * Request parameters for updateGoogleDocument.
 */
export interface UpdateGoogleDocumentGoogleDocumentRequest {
  /** Url */
  url: string;
  /** One of "doc", "sheet", "slide", "other". Values from bc3
app/models/google_document.rb (`enum :document_type`). On the way in an
unrecognized value is rejected up front with a field-keyed 422
({"errors": {"document_type": ["is not a valid document type"]}}) rather
than reaching validation.
Open: Basecamp can add a value. A value this SDK does not list still decodes,
keeps its exact string, and is sent back unchanged. */
  documentType: components["schemas"]["GoogleDocumentType"];
  /** Title */
  title?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Status */
  status?: "active" | "drafted";
  /** Subscriptions */
  subscriptions?: number[];
}

/**
 * Options for listGoogleDocuments.
 */
export interface ListGoogleDocumentsGoogleDocumentOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listGoogleDocumentsPage: those of listGoogleDocuments without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListGoogleDocumentsPageGoogleDocumentOptions extends Omit<ListGoogleDocumentsGoogleDocumentOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for GoogleDocuments operations.
 */
export class GoogleDocumentsService extends BaseService {

  /**
   * Create a new Google document in a vault.
   * @param bucketId - The bucket ID
   * @param vaultId - The vault ID
   * @param req - Google_document creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The GoogleDocument
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.googleDocuments.createGoogleDocument(123, 123, { url: "example", documentType: "doc" });
   * ```
   */
  async createGoogleDocument(bucketId: number, vaultId: number, req: CreateGoogleDocumentGoogleDocumentRequest, requestOptions?: RequestOptions): Promise<GoogleDocument> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    if (!req.documentType) {
      throw Errors.validation("Document type is required");
    }
    const response = await this.request<GoogleDocument>(
      {
        service: "GoogleDocuments",
        operation: "CreateGoogleDocument",
        resourceType: "google_document",
        isMutation: true,
        projectId: bucketId,
        resourceId: vaultId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/vaults/{vaultId}/google_documents.json", {
          ...init,
          params: {
            path: { bucketId, vaultId },
          },
          body: {
            url: req.url,
            document_type: req.documentType,
            title: req.title,
            description: req.description,
            status: req.status,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single Google document by id
   * @param googleDocumentId - The google document ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The GoogleDocument
   *
   * @example
   * ```ts
   * const result = await client.googleDocuments.googleDocument(123);
   * ```
   */
  async googleDocument(googleDocumentId: number, requestOptions?: RequestOptions): Promise<GoogleDocument> {
    const response = await this.request<GoogleDocument>(
      {
        service: "GoogleDocuments",
        operation: "GetGoogleDocument",
        resourceType: "google_document",
        isMutation: false,
        resourceId: googleDocumentId,
      },
      (init) =>
        this.client.GET("/google_documents/{googleDocumentId}.json", {
          ...init,
          params: {
            path: { googleDocumentId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a Google document.
   * @param googleDocumentId - The google document ID
   * @param req - Google_document update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The GoogleDocument
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.googleDocuments.updateGoogleDocument(123, { url: "example", documentType: "doc" });
   * ```
   */
  async updateGoogleDocument(googleDocumentId: number, req: UpdateGoogleDocumentGoogleDocumentRequest, requestOptions?: RequestOptions): Promise<GoogleDocument> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    if (!req.documentType) {
      throw Errors.validation("Document type is required");
    }
    const response = await this.request<GoogleDocument>(
      {
        service: "GoogleDocuments",
        operation: "UpdateGoogleDocument",
        resourceType: "google_document",
        isMutation: true,
        resourceId: googleDocumentId,
      },
      (init) =>
        this.client.PUT("/google_documents/{googleDocumentId}.json", {
          ...init,
          params: {
            path: { googleDocumentId },
          },
          body: {
            url: req.url,
            document_type: req.documentType,
            title: req.title,
            description: req.description,
            status: req.status,
            subscriptions: req.subscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List Google documents in a vault
   * @param vaultId - The vault ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every GoogleDocument across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.googleDocuments.listGoogleDocuments(123);
   *
   * // With options
   * const filtered = await client.googleDocuments.listGoogleDocuments(123, { page: 1 });
   * ```
   */
  async listGoogleDocuments(vaultId: number, options?: ListGoogleDocumentsGoogleDocumentOptions, requestOptions?: RequestOptions): Promise<ListResult<GoogleDocument>> {
    return this.requestPaginated<GoogleDocument>(
      {
        service: "GoogleDocuments",
        operation: "ListGoogleDocuments",
        resourceType: "google_document",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/google_documents.json", {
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
   * List Google documents in a vault — one page.
   *
   * The single-page read of {@link listGoogleDocuments}: exactly one request, no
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
   * const first = await client.googleDocuments.listGoogleDocumentsPage(123);
   * if (first.next) {
   *   const second = await client.googleDocuments.listGoogleDocumentsPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listGoogleDocumentsPage(vaultId: number, options?: ListGoogleDocumentsPageGoogleDocumentOptions, requestOptions?: RequestOptions): Promise<Page<GoogleDocument>> {
    return this.requestPage<GoogleDocument>(
      {
        service: "GoogleDocuments",
        operation: "ListGoogleDocuments",
        resourceType: "google_document",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/google_documents.json", {
          ...init,
          params: {
            path: { vaultId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/vaults/{vaultId}/google_documents.json", params: { vaultId } }, requestOptions
    );
  }
}