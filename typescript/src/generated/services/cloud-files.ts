/**
 * CloudFiles service for the Basecamp API.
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

/** CloudFile entity from the Basecamp API. */
export type CloudFile = components["schemas"]["CloudFile"];

/**
 * Request parameters for createCloudFile.
 */
export interface CreateCloudFileCloudFileRequest {
  /** Url */
  url: string;
  /** Short identifier for the external service — "dropbox", "google_doc",
"figma", "other", … Derived from the CloudFile::Service subclass name, so it
is always present. `other` accepts any well-formed HTTPS URL. */
  service: string;
  /** Title */
  title?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Subscriptions */
  subscriptions?: number[];
  /** Whether the cloud file is visible to the project's clients. Applies only
when creating directly in the tool's vault — an item created inside a
folder inherits the folder's visibility and ignores this. A client caller
always creates client-visible records regardless of what is sent. */
  visibleToClients?: boolean;
}

/**
 * Request parameters for updateCloudFile.
 */
export interface UpdateCloudFileCloudFileRequest {
  /** Url */
  url: string;
  /** Short identifier for the external service — "dropbox", "google_doc",
"figma", "other", … Derived from the CloudFile::Service subclass name, so it
is always present. `other` accepts any well-formed HTTPS URL. */
  service: string;
  /** Title */
  title?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Subscriptions */
  subscriptions?: number[];
}

/**
 * Options for listCloudFiles.
 */
export interface ListCloudFilesCloudFileOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listCloudFilesPage: those of listCloudFiles without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListCloudFilesPageCloudFileOptions extends Omit<ListCloudFilesCloudFileOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for CloudFiles operations.
 */
export class CloudFilesService extends BaseService {

  /**
   * Create a new cloud file in a vault.
   * @param bucketId - The bucket ID
   * @param vaultId - The vault ID
   * @param req - Cloud_file creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CloudFile
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.cloudFiles.createCloudFile(123, 123, { url: "example", service: "example" });
   * ```
   */
  async createCloudFile(bucketId: number, vaultId: number, req: CreateCloudFileCloudFileRequest, requestOptions?: RequestOptions): Promise<CloudFile> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    if (!req.service) {
      throw Errors.validation("Service is required");
    }
    const response = await this.request<CloudFile>(
      {
        service: "CloudFiles",
        operation: "CreateCloudFile",
        resourceType: "cloud_file",
        isMutation: true,
        projectId: bucketId,
        resourceId: vaultId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/vaults/{vaultId}/cloud_files.json", {
          ...init,
          params: {
            path: { bucketId, vaultId },
          },
          body: {
            url: req.url,
            service: req.service,
            title: req.title,
            description: req.description,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single cloud file by id
   * @param cloudFileId - The cloud file ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CloudFile
   *
   * @example
   * ```ts
   * const result = await client.cloudFiles.cloudFile(123);
   * ```
   */
  async cloudFile(cloudFileId: number, requestOptions?: RequestOptions): Promise<CloudFile> {
    const response = await this.request<CloudFile>(
      {
        service: "CloudFiles",
        operation: "GetCloudFile",
        resourceType: "cloud_file",
        isMutation: false,
        resourceId: cloudFileId,
      },
      (init) =>
        this.client.GET("/cloud_files/{cloudFileId}.json", {
          ...init,
          params: {
            path: { cloudFileId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a cloud file.
   * @param cloudFileId - The cloud file ID
   * @param req - Cloud_file update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The CloudFile
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.cloudFiles.updateCloudFile(123, { url: "example", service: "example" });
   * ```
   */
  async updateCloudFile(cloudFileId: number, req: UpdateCloudFileCloudFileRequest, requestOptions?: RequestOptions): Promise<CloudFile> {
    if (!req.url) {
      throw Errors.validation("Url is required");
    }
    if (!req.service) {
      throw Errors.validation("Service is required");
    }
    const response = await this.request<CloudFile>(
      {
        service: "CloudFiles",
        operation: "UpdateCloudFile",
        resourceType: "cloud_file",
        isMutation: true,
        resourceId: cloudFileId,
      },
      (init) =>
        this.client.PUT("/cloud_files/{cloudFileId}.json", {
          ...init,
          params: {
            path: { cloudFileId },
          },
          body: {
            url: req.url,
            service: req.service,
            title: req.title,
            description: req.description,
            subscriptions: req.subscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List cloud files in a vault
   * @param vaultId - The vault ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every CloudFile across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.cloudFiles.listCloudFiles(123);
   *
   * // With options
   * const filtered = await client.cloudFiles.listCloudFiles(123, { page: 1 });
   * ```
   */
  async listCloudFiles(vaultId: number, options?: ListCloudFilesCloudFileOptions, requestOptions?: RequestOptions): Promise<ListResult<CloudFile>> {
    return this.requestPaginated<CloudFile>(
      {
        service: "CloudFiles",
        operation: "ListCloudFiles",
        resourceType: "cloud_file",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/cloud_files.json", {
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
   * List cloud files in a vault — one page.
   *
   * The single-page read of {@link listCloudFiles}: exactly one request, no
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
   * const first = await client.cloudFiles.listCloudFilesPage(123);
   * if (first.next) {
   *   const second = await client.cloudFiles.listCloudFilesPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listCloudFilesPage(vaultId: number, options?: ListCloudFilesPageCloudFileOptions, requestOptions?: RequestOptions): Promise<Page<CloudFile>> {
    return this.requestPage<CloudFile>(
      {
        service: "CloudFiles",
        operation: "ListCloudFiles",
        resourceType: "cloud_file",
        isMutation: false,
        resourceId: vaultId,
      },
      (init) =>
        this.client.GET("/vaults/{vaultId}/cloud_files.json", {
          ...init,
          params: {
            path: { vaultId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/vaults/{vaultId}/cloud_files.json", params: { vaultId } }, requestOptions
    );
  }
}