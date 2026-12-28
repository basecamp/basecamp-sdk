/**
 * Timesheets service for the Basecamp API.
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
  /** First day of the report, `YYYY-MM-DD`; requires end_date, and BC3 answers 400 without it or for a date it can't parse. Omit both for the last month. */
  startDate?: string;
  /** Last day of the report, `YYYY-MM-DD`; read only with start_date, and ignored without it. */
  endDate?: string;
  /** Only entries for these people: team members (not clients) the caller can see. Other ids are dropped, and if none remain the report is not filtered by person. */
  peopleIds?: number[];
  /** Only entries in these projects. Ids the caller can't see are dropped, and if none remain the report is not filtered by project. */
  bucketIds?: number[];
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
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every TimesheetEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.timesheets.forProject(123);
   * ```
   */
  async forProject(projectId: number, options?: ForProjectTimesheetOptions, requestOptions?: RequestOptions): Promise<ListResult<TimesheetEntry>> {
    return this.requestPaginated<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "GetProjectTimesheet",
        resourceType: "project_timesheet",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/timesheet.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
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
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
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
  async forProjectPage(projectId: number, options?: ForProjectPageTimesheetOptions, requestOptions?: RequestOptions): Promise<Page<TimesheetEntry>> {
    return this.requestPage<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "GetProjectTimesheet",
        resourceType: "project_timesheet",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/timesheet.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/{projectId}/timesheet.json", params: { projectId } }, requestOptions
    );
  }

  /**
   * Get timesheet for a specific recording
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every TimesheetEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.timesheets.forRecording(123);
   * ```
   */
  async forRecording(recordingId: number, options?: ForRecordingTimesheetOptions, requestOptions?: RequestOptions): Promise<ListResult<TimesheetEntry>> {
    return this.requestPaginated<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "GetRecordingTimesheet",
        resourceType: "recording_timesheet",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/timesheet.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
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
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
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
  async forRecordingPage(recordingId: number, options?: ForRecordingPageTimesheetOptions, requestOptions?: RequestOptions): Promise<Page<TimesheetEntry>> {
    return this.requestPage<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "GetRecordingTimesheet",
        resourceType: "recording_timesheet",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/timesheet.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/timesheet.json", params: { recordingId } }, requestOptions
    );
  }

  /**
   * Create a timesheet entry on a recording
   * @param recordingId - The recording ID
   * @param req - Timesheet_entry creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The TimesheetEntry
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.timesheets.create(123, { date: "2025-06-01", hours: "example" });
   * ```
   */
  async create(recordingId: number, req: CreateTimesheetRequest, requestOptions?: RequestOptions): Promise<TimesheetEntry> {
    if (!req.date) {
      throw Errors.validation("Date is required");
    }
    if (!req.hours) {
      throw Errors.validation("Hours is required");
    }
    if (!isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "CreateTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/timesheet/entries.json", {
          ...init,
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
      , requestOptions
    );
    return response;
  }

  /**
   * Get account-wide timesheet report
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of TimesheetEntry
   *
   * @example
   * ```ts
   * const result = await client.timesheets.report();
   * ```
   */
  async report(options?: ReportTimesheetOptions, requestOptions?: RequestOptions): Promise<TimesheetEntry[]> {
    const response = await this.request<TimesheetEntry[]>(
      {
        service: "Timesheets",
        operation: "GetTimesheetReport",
        resourceType: "timesheet_report",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/timesheet.json", {
          ...init,
          params: {
            query: { "start_date": options?.startDate, "end_date": options?.endDate, "people_ids[]": options?.peopleIds, "bucket_ids[]": options?.bucketIds },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Get a single timesheet entry
   * @param entryId - The entry ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The TimesheetEntry
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.timesheets.get(123);
   * ```
   */
  async get(entryId: number, requestOptions?: RequestOptions): Promise<TimesheetEntry> {
    const response = await this.request<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "GetTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: false,
        resourceId: entryId,
      },
      (init) =>
        this.client.GET("/timesheet_entries/{entryId}.json", {
          ...init,
          params: {
            path: { entryId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a timesheet entry
   * @param entryId - The entry ID
   * @param req - Timesheet_entry update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The TimesheetEntry
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.timesheets.update(123, { date: "2025-06-01" });
   * ```
   */
  async update(entryId: number, req: UpdateTimesheetRequest, requestOptions?: RequestOptions): Promise<TimesheetEntry> {
    if (req.date && !isCalendarDate(req.date)) {
      throw Errors.validation("Date must be in YYYY-MM-DD format");
    }
    const response = await this.request<TimesheetEntry>(
      {
        service: "Timesheets",
        operation: "UpdateTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: entryId,
      },
      (init) =>
        this.client.PUT("/timesheet_entries/{entryId}.json", {
          ...init,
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
      , requestOptions
    );
    return response;
  }

  /**
   * Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
   * @param entryId - The entry ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.timesheets.destroy(123);
   * ```
   */
  async destroy(entryId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Timesheets",
        operation: "DestroyTimesheetEntry",
        resourceType: "timesheet_entry",
        isMutation: true,
        resourceId: entryId,
      },
      (init) =>
        this.client.DELETE("/timesheet_entries/{entryId}.json", {
          ...init,
          params: {
            path: { entryId },
          },
        })
      , requestOptions
    );
  }
}