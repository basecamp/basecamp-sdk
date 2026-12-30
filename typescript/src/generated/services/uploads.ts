/**
 * Uploads service for the Basecamp API.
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

/** Upload entity from the Basecamp API. */
export type Upload = components["schemas"]["Upload"];
/** UploadVersion entity from the Basecamp API. */
export type UploadVersion = components["schemas"]["UploadVersion"];

/**
 * Request parameters for update.
 */
export interface UpdateUploadRequest {
  /** Rich text description (HTML) */
  description?: string;
  /** Base name */
  baseName?: string;
}

/**
 * Options for listVersions.
 */
export interface ListVersionsUploadOptions extends PaginationOptions {
}

/**
 * Options for listVersionsPage: those of listVersions without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListVersionsPageUploadOptions extends Omit<ListVersionsUploadOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createVersion.
 */
export interface CreateVersionUploadRequest {
  /** Attachable sgid */
  attachableSgid: string;
  /** Omit to keep the uploaded file's own name. Sending "" also keeps it. */
  baseName?: string;
  /** Presence-aware: omit to carry the previous version's description forward,
send "" to clear it, send a value to set it. */
  description?: string;
  /** Who to notify: "default", "everyone", or "custom" (the people in subscriptions).

Omit both this and subscriptions to notify nobody. A subscriptions array sent
without notify is read as "custom". */
  notify?: string;
  /** People to notify about the replacement and subscribe to the upload. */
  subscriptions?: number[];
}

/**
 * Options for list.
 */
export interface ListUploadOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageUploadOptions extends Omit<ListUploadOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateUploadRequest {
  /** Attachable sgid */
  attachableSgid: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Base name */
  baseName?: string;
  /** People to notify about the new upload and subscribe to it. */
  subscriptions?: number[];
  /** Visible to clients */
  visibleToClients?: boolean;
  /** Who to notify: "default" (the project's subscribers, without clients),
"everyone" (everyone on the project who can see it), or "custom" (the people
in subscriptions). "default" and "everyone" leave out the caller.

Omit both this and subscriptions to notify nobody. A subscriptions array sent
without notify is read as "custom". */
  notify?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Uploads operations.
 */
export class UploadsService extends BaseService {

  /**
   * Get a single upload by id
   * @param uploadId - The upload ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Upload
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.uploads.get(123);
   * ```
   */
  async get(uploadId: number, requestOptions?: RequestOptions): Promise<Upload> {
    const response = await this.request<Upload>(
      {
        service: "Uploads",
        operation: "GetUpload",
        resourceType: "upload",
        isMutation: false,
        resourceId: uploadId,
      },
      (init) =>
        this.client.GET("/uploads/{uploadId}.json", {
          ...init,
          params: {
            path: { uploadId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing upload
   * @param uploadId - The upload ID
   * @param req - Upload update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Upload
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.uploads.update(123, { description: "Details here" });
   * ```
   */
  async update(uploadId: number, req: UpdateUploadRequest, requestOptions?: RequestOptions): Promise<Upload> {
    const response = await this.request<Upload>(
      {
        service: "Uploads",
        operation: "UpdateUpload",
        resourceType: "upload",
        isMutation: true,
        resourceId: uploadId,
      },
      (init) =>
        this.client.PUT("/uploads/{uploadId}.json", {
          ...init,
          params: {
            path: { uploadId },
          },
          body: {
            description: req.description,
            base_name: req.baseName,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List versions of an upload
   * @param uploadId - The upload ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every UploadVersion across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.uploads.listVersions(123);
   * ```
   */
  async listVersions(uploadId: number, options?: ListVersionsUploadOptions, requestOptions?: RequestOptions): Promise<ListResult<UploadVersion>> {
    return this.requestPaginated<UploadVersion>(
      {
        service: "Uploads",
        operation: "ListUploadVersions",
        resourceType: "upload_version",
        isMutation: false,
        resourceId: uploadId,
      },
      (init) =>
        this.client.GET("/uploads/{uploadId}/versions.json", {
          ...init,
          params: {
            path: { uploadId },
          },
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List versions of an upload — one page.
   *
   * The single-page read of {@link listVersions}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param uploadId - The upload ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.uploads.listVersionsPage(123);
   * if (first.next) {
   *   const second = await client.uploads.listVersionsPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listVersionsPage(uploadId: number, options?: ListVersionsPageUploadOptions, requestOptions?: RequestOptions): Promise<Page<UploadVersion>> {
    return this.requestPage<UploadVersion>(
      {
        service: "Uploads",
        operation: "ListUploadVersions",
        resourceType: "upload_version",
        isMutation: false,
        resourceId: uploadId,
      },
      (init) =>
        this.client.GET("/uploads/{uploadId}/versions.json", {
          ...init,
          params: {
            path: { uploadId },
          },
        })
      , options?.continuation, { path: "/uploads/{uploadId}/versions.json", params: { uploadId } }, requestOptions
    );
  }

  /**
   * Replace an upload's file with a new version
   * @param uploadId - The upload ID
   * @param req - Upload_version creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Upload
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.uploads.createVersion(123, { attachableSgid: "example" });
   * ```
   */
  async createVersion(uploadId: number, req: CreateVersionUploadRequest, requestOptions?: RequestOptions): Promise<Upload> {
    if (!req.attachableSgid) {
      throw Errors.validation("Attachable sgid is required");
    }
    const response = await this.request<Upload>(
      {
        service: "Uploads",
        operation: "CreateUploadVersion",
        resourceType: "upload_version",
        isMutation: true,
        resourceId: uploadId,
      },
      (init) =>
        this.client.POST("/uploads/{uploadId}/versions.json", {
          ...init,
          params: {
            path: { uploadId },
          },
          body: {
            attachable_sgid: req.attachableSgid,
            base_name: req.baseName,
            description: req.description,
            notify: req.notify,
            subscriptions: req.subscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List uploads in a vault
   * @param vaultId - The vault ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Upload across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.uploads.list(123);
   *
   * // With options
   * const filtered = await client.uploads.list(123, { page: 1 });
   * ```
   */
  async list(vaultId: number, options?: ListUploadOptions, requestOptions?: RequestOptions): Promise<ListResult<Upload>> {
    return this.requestPaginated<Upload>(
      {
        service: "Uploads",
        operation: "ListUploads",
        resourceType: "upload",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/uploads.json", {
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
   * List uploads in a vault — one page.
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
   * const first = await client.uploads.listPage(123);
   * if (first.next) {
   *   const second = await client.uploads.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(vaultId: number, options?: ListPageUploadOptions, requestOptions?: RequestOptions): Promise<Page<Upload>> {
    return this.requestPage<Upload>(
      {
        service: "Uploads",
        operation: "ListUploads",
        resourceType: "upload",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/uploads.json", {
          ...init,
          params: {
            path: { vaultId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/vaults/{vaultId}/uploads.json", params: { vaultId } }, requestOptions
    );
  }

  /**
   * Create a new upload in a vault
   * @param vaultId - The vault ID
   * @param req - Upload creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Upload
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.uploads.create(123, { attachableSgid: "example" });
   * ```
   */
  async create(vaultId: number, req: CreateUploadRequest, requestOptions?: RequestOptions): Promise<Upload> {
    if (!req.attachableSgid) {
      throw Errors.validation("Attachable sgid is required");
    }
    const response = await this.request<Upload>(
      {
        service: "Uploads",
        operation: "CreateUpload",
        resourceType: "upload",
        isMutation: true,
        resourceId: vaultId,
      },
      (init) =>
        this.client.POST("/vaults/{vaultId}/uploads.json", {
          ...init,
          params: {
            path: { vaultId },
          },
          body: {
            attachable_sgid: req.attachableSgid,
            description: req.description,
            base_name: req.baseName,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
            notify: req.notify,
          },
        })
      , requestOptions
    );
    return response;
  }
}