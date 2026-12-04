/**
 * Timesheets service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";
import { isCalendarDate } from "../../calendar-date.js";

// =============================================================================
// Types
// =============================================================================

/** TimesheetEntry entity from the Basecamp API. */
export type TimesheetEntry = components["schemas"]["TimesheetEntry"];

/**
 * Options for forProject.
 */
export interface ForProjectTimesheetOptions extends PaginationOptions {
  /** From */
  from?: string;
  /** To */
  to?: string;
  /** Person id */
  personId?: number;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for forProjectPage: those of forProject without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ForProjectPageTimesheetOptions extends Omit<ForProjectTimesheetOptions, "maxItems">, PageReadOptions {}

/**
 * Options for forRecording.
 */
export interface ForRecordingTimesheetOptions extends PaginationOptions {
  /** From */
  from?: string;
  /** To */
  to?: string;
  /** Person id */
  personId?: number;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for forRecordingPage: those of forRecording without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ForRecordingPageTimesheetOptions extends Omit<ForRecordingTimesheetOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateTimesheetRequest {
  /** Date (YYYY-MM-DD) */
  date: string;
  /** Hours */
  hours: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person id */
  personId?: number;
}

/**
 * Options for report.
 */
export interface ReportTimesheetOptions {
  /** From */
  from?: string;
  /** To */
  to?: string;
  /** Person id */
  personId?: number;
}

/**
 * Request parameters for update.
 */
export interface UpdateTimesheetRequest {
  /** Date (YYYY-MM-DD) */
  date?: string;
  /** Hours */
  hours?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person id */
  personId?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Timesheets operations.
 */
export class TimesheetsService extends BaseService {

  /**
   * Get timesheet for a specific project
   * @param projectId - The project ID
   * @param options - Optional query parameters
   * @returns Every TimesheetEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.timesheets.forProject(123);
   * ```
   */
  async forProject(projectId: number, options?: ForProjectTimesheetOptions): Promise<ListResult<TimesheetEntry>> {
    return this.requestPaginated(
      {
        service: "Timesheets",
        operation: "GetProjectTimesheet",
        resourceType: "project_timesheet",
        isMutation: false,
        projectId,
      },
      () =>
        this.client.GET("/projects/{projectId}/timesheet.json", {
          params: {
            path: { projectId },
            query: { from: options?.from, to: options?.to, "person_id": options?.personId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options
    );
  }

  /**
   * Get timesheet for a specific project — one page.
   *
   * The single-page read of {@link forProject}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param projectId - The project ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.timesheets.forProjectPage(123);
   * if (first.next) {
   *   const second = await client.timesheets.forProjectPage(123, { continuation: first.next });
   * }
   * ```
   */
  async forProjectPage(projectId: number, options?: ForProjectPageTimesheetOptions): Promise<Page<TimesheetEntry>> {
    return this.requestPage(
      {
        service: "Timesheets",
        operation: "GetProjectTimesheet",
        resourceType: "project_timesheet",
        isMutation: false,
        projectId,
      },
      () =>
        this.client.GET("/projects/{projectId}/timesheet.json", {
          params: {
            path: { projectId },
            query: { from: options?.from, to: options?.to, "person_id": options?.personId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/{projectId}/timesheet.json", params: { projectId } }
    );
  }

  /**
   * Get timesheet for a specific recording
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @returns Every TimesheetEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.timesheets.forRecording(123);
   * ```
   */
  async forRecording(recordingId: number, options?: ForRecordingTimesheetOptions): Promise<ListResult<TimesheetEntry>> {
    return this.requestPaginated(
      {
        service: "Timesheets",
        operation: "GetRecordingTimesheet",
        resourceType: "recording_timesheet",
        isMutation: false,
        resourceId: recordingId,
      },
      () =>
        this.client.GET("/recordings/{recordingId}/timesheet.json", {
          params: {
            path: { recordingId },
            query: { from: options?.from, to: options?.to, "person_id": options?.personId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options
    );
  }

  /**
   * Get timesheet for a specific recording — one page.
   *
   * The single-page read of {@link forRecording}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param recordingId - The recording ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.timesheets.forRecordingPage(123);
   * if (first.next) {
   *   const second = await client.timesheets.forRecordingPage(123, { continuation: first.next });
   * }
   * ```
   */
  async forRecordingPage(recordingId: number, options?: ForRecordingPageTimesheetOptions): Promise<Page<TimesheetEntry>> {
    return this.requestPage(
      {
        service: "Timesheets",
        operation: "GetRecordingTimesheet",
        resourceType: "recording_timesheet",
        isMutation: false,
        resourceId: recordingId,
      },
      () =>
        this.client.GET("/recordings/{recordingId}/timesheet.json", {
          params: {
            path: { recordingId },
            query: { from: options?.from, to: options?.to, "person_id": options?.personId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/timesheet.json", params: { recordingId } }
    );
  }

  /**
   * Create a timesheet entry on a recording
   * @param recordingId - The recording ID
   * @param req - Timesheet_entry creation parameters
   * @returns The TimesheetEntry
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.timesheets.create(123, { date: "2025-06-01", hours: "example" });
   * ```
   */
  async create(recordingId: number, req: CreateTimesheetRequest): Promise<TimesheetEntry> {
    if (!req.date) {
      throw Errors.validation("Date is required");
    }
    if (!req.hours) {
      throw Errors.validation("Hours is required");
    }
    if (!isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Timesheets",
        operation: "CreateTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: recordingId,
      },
      () =>
        this.client.POST("/recordings/{recordingId}/timesheet/entries.json", {
          params: {
            path: { recordingId },
          },
          body: {
            date: req.date,
            hours: req.hours,
            description: req.description,
            person_id: req.personId,
          },
        })
    );
    return response;
  }

  /**
   * Get account-wide timesheet report
   * @param options - Optional query parameters
   * @returns Array of TimesheetEntry
   *
   * @example
   * ```ts
   * const result = await client.timesheets.report();
   * ```
   */
  async report(options?: ReportTimesheetOptions): Promise<TimesheetEntry[]> {
    const response = await this.request(
      {
        service: "Timesheets",
        operation: "GetTimesheetReport",
        resourceType: "timesheet_report",
        isMutation: false,
      },
      () =>
        this.client.GET("/reports/timesheet.json", {
          params: {
            query: { from: options?.from, to: options?.to, "person_id": options?.personId },
          },
        })
    );
    return response ?? [];
  }

  /**
   * Get a single timesheet entry
   * @param entryId - The entry ID
   * @returns The TimesheetEntry
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.timesheets.get(123);
   * ```
   */
  async get(entryId: number): Promise<TimesheetEntry> {
    const response = await this.request(
      {
        service: "Timesheets",
        operation: "GetTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: false,
        resourceId: entryId,
      },
      () =>
        this.client.GET("/timesheet_entries/{entryId}", {
          params: {
            path: { entryId },
          },
        })
    );
    return response;
  }

  /**
   * Update a timesheet entry
   * @param entryId - The entry ID
   * @param req - Timesheet_entry update parameters
   * @returns The TimesheetEntry
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.timesheets.update(123, { });
   * ```
   */
  async update(entryId: number, req: UpdateTimesheetRequest): Promise<TimesheetEntry> {
    if (req.date && !isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Timesheets",
        operation: "UpdateTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: entryId,
      },
      () =>
        this.client.PUT("/timesheet_entries/{entryId}", {
          params: {
            path: { entryId },
          },
          body: {
            date: req.date,
            hours: req.hours,
            description: req.description,
            person_id: req.personId,
          },
        })
    );
    return response;
  }

  /**
   * Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
   * @param entryId - The entry ID
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.timesheets.destroy(123);
   * ```
   */
  async destroy(entryId: number): Promise<void> {
    await this.request(
      {
        service: "Timesheets",
        operation: "DestroyTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: entryId,
      },
      () =>
        this.client.DELETE("/timesheet_entries/{entryId}", {
          params: {
            path: { entryId },
          },
        })
    );
  }
}