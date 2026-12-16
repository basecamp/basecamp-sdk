/**
 * Attachments service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import type { RequestBody } from "../../executor.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================


/**
 * Request parameters for createDirectUpload.
 */
export interface CreateDirectUploadAttachmentRequest {
  /** The file a direct upload will receive. */
  blob: components["schemas"]["DirectUploadBlob"];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Attachments operations.
 */
export class AttachmentsService extends BaseService {

  /**
   * Create an attachment (upload a file for embedding).
   * @param data - Binary file data to upload: bytes, a string, or a RequestBody (a Blob or a stream factory, with optional length and onProgress)
   * @param contentType - MIME type of the file (e.g., "image/png", "application/pdf")
   * @param name - name
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The attachment
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.attachments.create(fileData, "image/png", "name");
   * ```
   */
  async create(data: ArrayBuffer | Uint8Array | string | RequestBody, contentType: string, name: string, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateAttachmentResponseContent"]> {
    const response = await this.request<components["schemas"]["CreateAttachmentResponseContent"]>(
      {
        service: "Attachments",
        operation: "CreateAttachment",
        resourceType: "attachment",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/attachments.json", {
          ...this.rawBody(init, data),
          params: {
            query: { name: name },
            // eslint-disable-next-line @typescript-eslint/no-explicit-any
            header: { "Content-Type": contentType } as any,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Create a direct upload: an attachment awaiting its file, with where to send it.
   * @param req - Direct_upload creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The direct_upload
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.attachments.createDirectUpload({ blob: { filename: "example", byte_size: 1, content_type: "example" } });
   * ```
   */
  async createDirectUpload(req: CreateDirectUploadAttachmentRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateDirectUploadResponseContent"]> {
    if (!req.blob) {
      throw Errors.validation("Blob is required");
    }
    const response = await this.request<components["schemas"]["CreateDirectUploadResponseContent"]>(
      {
        service: "Attachments",
        operation: "CreateDirectUpload",
        resourceType: "direct_upload",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/attachments/direct_uploads.json", {
          ...init,
          body: {
            blob: req.blob,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Upload a direct upload's file. A direct upload takes its file once. Once it is
   * @param attachableSgid - The attachable_sgid CreateDirectUpload returned.
   * @param data - Binary file data to upload: bytes, a string, or a RequestBody (a Blob or a stream factory, with optional length and onProgress)
   * @param contentType - MIME type of the file (e.g., "image/png", "application/pdf")
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.attachments.uploadDirectUpload("example", fileData, "image/png");
   * ```
   */
  async uploadDirectUpload(attachableSgid: string, data: ArrayBuffer | Uint8Array | string | RequestBody, contentType: string, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Attachments",
        operation: "UploadDirectUpload",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/attachments/direct_uploads/{attachableSgid}.json", {
          ...this.rawBody(init, data),
          params: {
            path: { attachableSgid },
            // eslint-disable-next-line @typescript-eslint/no-explicit-any
            header: { "Content-Type": contentType } as any,
          },
        })
      , requestOptions
    );
  }
}