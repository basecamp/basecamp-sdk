/**
 * Recordings service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";

// =============================================================================
// Types
// =============================================================================

/** Recording entity from the Basecamp API. */
export type Recording = components["schemas"]["Recording"];

/**
 * Options for list.
 */
export interface ListRecordingOptions extends PaginationOptions {
  /** Project IDs to filter by */
  bucket?: number[];
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Filter by sort */
  sort?: "created_at" | "updated_at";
  /** Filter by direction */
  direction?: "asc" | "desc";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageRecordingOptions extends Omit<ListRecordingOptions, "maxItems">, PageReadOptions {
  /** Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault Required unless a continuation is given: it carries the query. */
  type?: "Comment" | "Document" | "Door" | "Kanban::Card" | "Kanban::Step" | "Message" | "Question::Answer" | "Schedule::Entry" | "Todo" | "Todolist" | "Upload" | "Vault";
}

/**
 * Request parameters for copy.
 */
export interface CopyRecordingRequest {
  /** The container to copy into, chosen as for MoveRecording's
filing_destination_id: a container of the kind the recording sits in now,
such as a to-do list, in this project or another, for a to-do. For a dock
tool, the destination project's dock. Give this or destination_project_id. */
  filingDestinationId?: number;
  /** The project to copy a dock tool to. Applies to tools only, and wins over
filing_destination_id when a request for a tool gives both. */
  destinationProjectId?: number;
  /** When copying into a vault, a folder inside it to put the copy in. */
  parentId?: number;
  /** Copy the recording's comments too. Defaults to false. */
  includeComments?: boolean;
}

/**
 * Request parameters for moveToVault.
 */
export interface MoveToVaultRecordingRequest {
  /** The destination vault. The recording's current vault keeps it where it is
and changes only its position. */
  parentId: number;
  /** 1-indexed position within the destination vault. Defaults to 1 (first); a
position past the end places it last. */
  position?: number;
}

/**
 * Request parameters for move.
 */
export interface MoveRecordingRequest {
  /** The container to move into, of the kind the recording sits in now: a card
table for a card, a message board for a message, a vault for a document,
upload, cloud file, Google document or folder, a schedule for a schedule
entry, a questionnaire for a check-in question, a question, in this project
or another, for a check-in answer, an inbox for an email forward, a to-do
set for a to-do list, and a to-do list, in this project or another, for a
to-do or to-do list group. For a dock tool, the
destination project's dock. Give this or destination_project_id. */
  filingDestinationId?: number;
  /** The project to move a dock tool to. Applies to tools only, and wins over
filing_destination_id when a request for a tool gives both. */
  destinationProjectId?: number;
  /** When moving into a vault, a folder inside it to put the recording in. */
  parentId?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Recordings operations.
 */
export class RecordingsService extends BaseService {

  /**
   * Get the state of a move or copy started by MoveRecording or CopyRecording.
   * @param filingId - The filing ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The filing
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.recordings.getFiling(123);
   * ```
   */
  async getFiling(filingId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetFilingResponseContent"]> {
    const response = await this.request<components["schemas"]["GetFilingResponseContent"]>(
      {
        service: "Recordings",
        operation: "GetFiling",
        resourceType: "filing",
        isMutation: false,
        resourceId: filingId,
      },
      (init) =>
        this.client.GET("/filings/{filingId}.json", {
          ...init,
          params: {
            path: { filingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List recordings of a given type across projects
   * @param type - Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Recording across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.recordings.list("type");
   *
   * // With options
   * const filtered = await client.recordings.list("type", { bucket: [123] });
   * ```
   */
  async list(type: "Comment" | "Document" | "Door" | "Kanban::Card" | "Kanban::Step" | "Message" | "Question::Answer" | "Schedule::Entry" | "Todo" | "Todolist" | "Upload" | "Vault", options?: ListRecordingOptions, requestOptions?: RequestOptions): Promise<ListResult<Recording>> {
    return this.requestPaginated<Recording>(
      {
        service: "Recordings",
        operation: "ListRecordings",
        resourceType: "recording",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects/recordings.json", {
          ...init,
          params: {
            query: { type: type, bucket: options?.bucket?.join(","), status: options?.status, sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List recordings of a given type across projects — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   *   (`type` is required unless a continuation is given: it carries the query)
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build, or for no continuation and a missing required query option
   *
   * @example
   * ```ts
   * const first = await client.recordings.listPage({ type: "Comment" });
   * if (first.next) {
   *   const second = await client.recordings.listPage({ continuation: first.next });
   * }
   * ```
   */
  async listPage(options?: ListPageRecordingOptions, requestOptions?: RequestOptions): Promise<Page<Recording>> {
    const type = this.requireUnlessContinuation(options?.continuation, "type", options?.type);
    return this.requestPage<Recording>(
      {
        service: "Recordings",
        operation: "ListRecordings",
        resourceType: "recording",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects/recordings.json", {
          ...init,
          params: {
            query: { type: type, bucket: options?.bucket?.join(","), status: options?.status, sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/recordings.json", params: {} }, requestOptions
    );
  }

  /**
   * Get any recording by its id, without knowing its type.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Recording
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.recordings.get(123);
   * ```
   */
  async get(recordingId: number, requestOptions?: RequestOptions): Promise<Recording> {
    const response = await this.request<Recording>(
      {
        service: "Recordings",
        operation: "GetRecording",
        resourceType: "recording",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List the recordings that link to a recording, newest first, up to 20.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of Recording
   *
   * @example
   * ```ts
   * const result = await client.recordings.listBacklinks(123);
   * ```
   */
  async listBacklinks(recordingId: number, requestOptions?: RequestOptions): Promise<Recording[]> {
    const response = await this.request<Recording[]>(
      {
        service: "Recordings",
        operation: "ListBacklinks",
        resourceType: "backlink",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/backlinks.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Start copying a recording into another project; poll GetFiling for the result.
   * @param recordingId - The recording ID
   * @param req - Recording request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The recording
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.recordings.copy(123, { filingDestinationId: 1 });
   * ```
   */
  async copy(recordingId: number, req: CopyRecordingRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CopyRecordingResponseContent"]> {
    const response = await this.request<components["schemas"]["CopyRecordingResponseContent"]>(
      {
        service: "Recordings",
        operation: "CopyRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/copies.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            filing_destination_id: req.filingDestinationId,
            destination_project_id: req.destinationProjectId,
            parent_id: req.parentId,
            include_comments: req.includeComments,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
   * @param recordingId - The recording ID
   * @param req - Recording request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.recordings.moveToVault(123, { parentId: 1 });
   * ```
   */
  async moveToVault(recordingId: number, req: MoveToVaultRecordingRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Recordings",
        operation: "MoveRecordingToVault",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/filing.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            parent_id: req.parentId,
            position: req.position,
          },
        })
      , requestOptions
    );
  }

  /**
   * Start moving a recording into another project; poll GetFiling for the result.
   * @param recordingId - The recording ID
   * @param req - Recording request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The recording
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.recordings.move(123, { filingDestinationId: 1 });
   * ```
   */
  async move(recordingId: number, req: MoveRecordingRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["MoveRecordingResponseContent"]> {
    const response = await this.request<components["schemas"]["MoveRecordingResponseContent"]>(
      {
        service: "Recordings",
        operation: "MoveRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/moves.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            filing_destination_id: req.filingDestinationId,
            destination_project_id: req.destinationProjectId,
            parent_id: req.parentId,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Put a recording's card in the spotlight area on its project or template home page.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Recording
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.recordings.spotlight(123);
   * ```
   */
  async spotlight(recordingId: number, requestOptions?: RequestOptions): Promise<Recording> {
    const response = await this.request<Recording>(
      {
        service: "Recordings",
        operation: "SpotlightRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/spotlight.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Remove a recording from the spotlight area.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.recordings.unspotlight(123);
   * ```
   */
  async unspotlight(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Recordings",
        operation: "UnspotlightRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.DELETE("/recordings/{recordingId}/spotlight.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Unarchive a recording (restore to active status)
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.recordings.unarchive(123);
   * ```
   */
  async unarchive(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Recordings",
        operation: "UnarchiveRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.PUT("/recordings/{recordingId}/status/active.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.recordings.archive(123);
   * ```
   */
  async archive(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Recordings",
        operation: "ArchiveRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.PUT("/recordings/{recordingId}/status/archived.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently). Trashed items can be recovered.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.recordings.trash(123);
   * ```
   */
  async trash(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Recordings",
        operation: "TrashRecording",
        resourceType: "recording",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.PUT("/recordings/{recordingId}/status/trashed.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }
}