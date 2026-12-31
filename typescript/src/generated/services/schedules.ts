/**
 * Schedules service for the Basecamp API.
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

/** ScheduleEntry entity from the Basecamp API. */
export type ScheduleEntry = components["schemas"]["ScheduleEntry"];
/** Schedule entity from the Basecamp API. */
export type Schedule = components["schemas"]["Schedule"];

/**
 * Request parameters for replaceEntry.
 */
export interface ReplaceEntryScheduleRequest {
  /** Summary text */
  summary?: string;
  /** The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
full timestamp otherwise. Same rule as CreateScheduleEntry: send it
verbatim, never parsed and re-rendered. */
  startsAt: string;
  /** The entry's end. See starts_at for the date-vs-timestamp rule. */
  endsAt: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Replaces the entry's participants.

Omitting this member preserves the current participants; sending an empty
array clears them. That guarantee is BC3-side and recent: until
basecamp/bc3#12425, `Schedules::EntriesController#update` called
`replace_participants` unconditionally, so any update omitting the key —
including the shape in BC3's own "Update a schedule entry" doc example —
silently removed every participant and notified each one. The controller
now guards on the request actually addressing participants. */
  participantIds?: number[];
  /** Whether the entry occupies whole days rather than a time range.

Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
`false` default, and the SDK's replace sends an unset one as false, which
turns an all-day entry into a midnight-to-midnight timed one.

Sending an explicit null is worse than omitting it: the column rejects
NULL, so BC3 raises rather than falling back to the default. The same is
true of highlighted. */
  allDay?: boolean;
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** The entry's join link — a video-call URL or similar, up to 2500
characters, validated as a URL when present.

Omitting this member preserves the current join link; sending an empty
string clears it. Read it back as `join_url`, never as `url`: the entry's
`url` is its own Basecamp API URL, written by a partial that renders
before this one, so BC3 emits the join link under a non-colliding key.
Echoing the response's `url` into this member would write the API URL into
the join link. */
  url?: string;
  /** Whether the entry is highlighted on the schedule.

Omitting this member preserves the current highlight; sending false
removes it. Preserved on omission because until basecamp/bc3#12502 the
field was writable but never returned, so no caller could resend it. */
  highlighted?: boolean;
}

/**
 * Request parameters for replaceEntryOccurrence.
 */
export interface ReplaceEntryOccurrenceScheduleRequest {
  /** Left out, it is cleared, and the entry reads back as "Untitled". */
  summary?: string;
  /** The occurrence's new start, as a bare date for an all-day entry or a full
timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim. */
  startsAt: string;
  /** The occurrence's new end. See starts_at for the date-vs-timestamp rule. */
  endsAt: string;
  /** Left out, it is cleared. */
  description?: string;
  /** The people taking part. Left out, everyone is removed. They are subscribed
to what the change applies to; with apply_edits_to_future they become its
only subscribers. */
  participantIds?: number[];
  /** Whether it occupies whole days rather than a time range. Left out, it is
false. */
  allDay?: boolean;
  /** The join link, read back as `join_url`, never as `url`. Left out, it is
cleared. */
  url?: string;
  /** Whether it is highlighted on the schedule. Left out, it is false. */
  highlighted?: boolean;
  /** Apply the change to every later occurrence too. Defaults to this one alone.
Send recurrence_schedule with it, or the series stops recurring here. */
  applyEditsToFuture?: boolean;
  /** The recurrence pattern a schedule entry is created with, or that a series
takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
only with apply_edits_to_future.

BC3 permits exactly these five keys
(`Schedules::Entries::BaseController#base_schedule_entry_params`). The
time of day, start date, duration and end date are derived from
starts_at, ends_at and recurs_until; they appear only in the response.

BC3 discards an invalid pattern, or one with fewer than two occurrences
before recurs_until, and still answers with success and a non-recurring
entry. Check the response's recurrence_schedule. */
  recurrenceSchedule?: components["schemas"]["ScheduleEntryRecurrence"];
  /** The date the recurrence ends, as `YYYY-MM-DD`. Used only with
recurrence_schedule. Left out, the series recurs indefinitely, also when
it had an end date before. (YYYY-MM-DD) */
  recursUntil?: string;
}

/**
 * Request parameters for updateSettings.
 */
export interface UpdateSettingsScheduleRequest {
  /** Include due assignments */
  includeDueAssignments: boolean;
}

/**
 * Options for listEntries.
 */
export interface ListEntriesScheduleOptions extends PaginationOptions {
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listEntriesPage: those of listEntries without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListEntriesPageScheduleOptions extends Omit<ListEntriesScheduleOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createEntry.
 */
export interface CreateEntryScheduleRequest {
  /** Summary text */
  summary: string;
  /** The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the
response renders, and the same two ReplaceScheduleEntry accepts.

Create and replace share one permit list:
`Schedules::Entries::BaseController#base_schedule_entry_params` is what
both `new_schedule_entry_params` and `update_schedule_entry_params` call,
and Schedule::Entry does no format-specific parsing of either bound, so
whatever one operation takes the other takes too.

Treat the value as opaque and send it verbatim. Parsing it into a
date-time type and re-rendering rewrites an all-day entry's bounds into
midnight timestamps, which is why every SDK models it as a string. */
  startsAt: string;
  /** The entry's end. See starts_at for the date-vs-timestamp rule. */
  endsAt: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Participant ids */
  participantIds?: number[];
  /** All day */
  allDay?: boolean;
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** The entry's join link — a video-call URL or similar, up to 2500
characters, validated as a URL when present. A scheme-less value is
normalized to `https://`.

Spell it `url` on the way in and read it back as `join_url`: the response
key `url` is the entry's own Basecamp API URL, written by a partial that
renders before this field, so BC3 emits the join link under a
non-colliding name. Sending `join_url` instead is silently dropped by
strong parameters — the create succeeds with no join link.

Accepted on create since long before it was documented:
`Schedules::Entries::BaseController#base_schedule_entry_params` permits it
and `new_schedule_entry_params` passes it through unchanged for API
requests. Modeling it only on ReplaceScheduleEntry forced callers into a
three-request read-modify-write for a field the create already took — and
create is the notifying write, so participants learned about a video call
before its link existed. */
  url?: string;
  /** Whether the entry is highlighted on the schedule. Defaults to false.

Do not send an explicit null: `schedule_entries.highlighted` is NOT NULL,
so BC3 raises rather than falling back to the default. Omit it instead —
every SDK's request compactor already drops unset members. */
  highlighted?: boolean;
  /** Publication state at creation — `active|drafted`, defaulting to `active`
for an API create.

A top-level parameter, not part of the entry's attributes: `status` is a
Recording column, so `wrap_parameters` leaves it outside the
`schedule_entry` envelope and `Recording::StatusParam#status_param` reads
it directly. On create it accepts `drafted`, `active`, `archived` or
`trashed` and raises `ActionController::BadRequest` — a 400, not a 422 —
for anything else; the two documented values are the two worth sending.

Unlike messages and documents, schedule-entry drafts are not listed by
GetMyDrafts. */
  status?: string;
  /** Subscriptions */
  subscriptions?: number[];
  /** Visible to clients */
  visibleToClients?: boolean;
  /** The recurrence pattern a schedule entry is created with, or that a series
takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
only with apply_edits_to_future.

BC3 permits exactly these five keys
(`Schedules::Entries::BaseController#base_schedule_entry_params`). The
time of day, start date, duration and end date are derived from
starts_at, ends_at and recurs_until; they appear only in the response.

BC3 discards an invalid pattern, or one with fewer than two occurrences
before recurs_until, and still answers with success and a non-recurring
entry. Check the response's recurrence_schedule. */
  recurrenceSchedule?: components["schemas"]["ScheduleEntryRecurrence"];
  /** The date the recurrence ends, as `YYYY-MM-DD`. Omit it to
recur indefinitely. A top-level parameter beside recurrence_schedule, not
a member of it; it reads back as `recurrence_schedule.end_date`. (YYYY-MM-DD) */
  recursUntil?: string;
  /** The time zone a recurring timed entry recurs in, so its occurrences keep
their wall-clock time across daylight-saving changes. A Rails name
("Central Time (US & Canada)") or an IANA identifier ("America/Chicago"),
which BC3 maps to the matching Rails zone. Defaults to the creator's
time zone.

It anchors the recurrence, not the bounds: starts_at and ends_at are
instants on an API request whatever this says, and the zone decides
which local hour and minute recurrence_schedule repeats. BC3 clears it
on an all-day entry, stores it with no effect the API shows on a timed
one-off, and a name it doesn't recognize is dropped without
an error, falling back to the default
(`Schedule::Entry::Recurrable#time_zone_name=` through
`TimeZoneIdentifier.normalize`, then
`Schedules::EntriesController#new_schedule_entry`).

Permitted by `Schedules::Entries::BaseController#base_schedule_entry_params`
but not yet in BC3's API docs, and not in the response: read the zone's
effect back from recurrence_schedule.hour and minute. */
  timeZoneName?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Schedules operations.
 */
export class SchedulesService extends BaseService {

  /**
   * Get a single schedule entry by id.
   * @param entryId - The entry ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ScheduleEntry
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.schedules.getEntry(123);
   * ```
   */
  async getEntry(entryId: number, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "GetScheduleEntry",
        resourceType: "schedule_entry",
        isMutation: false,
        resourceId: entryId,
      },
      (init) =>
        this.client.GET("/schedule_entries/{entryId}.json", {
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
   * Replace a schedule entry with a new complete representation.
   * @param entryId - The entry ID
   * @param req - Schedule_entry request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ScheduleEntry
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.schedules.replaceEntry(123, { startsAt: "example", endsAt: "example" });
   * ```
   */
  async replaceEntry(entryId: number, req: ReplaceEntryScheduleRequest, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    if (!req.startsAt) {
      throw Errors.validation("Starts at is required");
    }
    if (!req.endsAt) {
      throw Errors.validation("Ends at is required");
    }
    // An unset clearable member is sent cleared (x-basecamp-write-semantics
    // explicitClears), so the replace clears it whether or not the server
    // clears what a body omits; a request that sets no member is sent as is.
    const sendClears = [
      req.summary,
      req.startsAt,
      req.endsAt,
      req.description,
      req.participantIds,
      req.allDay,
      req.notify,
      req.url,
      req.highlighted,
    ].some((v) => v != null);
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "ReplaceScheduleEntry",
        resourceType: "schedule_entry",
        isMutation: true,
        resourceId: entryId,
      },
      (init) =>
        this.client.PUT("/schedule_entries/{entryId}.json", {
          ...init,
          params: {
            path: { entryId },
          },
          body: {
            summary: req.summary ?? (sendClears ? "" : undefined),
            starts_at: req.startsAt,
            ends_at: req.endsAt,
            description: req.description ?? (sendClears ? "" : undefined),
            participant_ids: req.participantIds,
            all_day: req.allDay ?? (sendClears ? false : undefined),
            notify: req.notify,
            url: req.url,
            highlighted: req.highlighted,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Sends exactly the members `req` sets, as ReplaceScheduleEntry: nothing unset is
   * filled or cleared, so Basecamp keeps every field the request leaves out. For
   * the SDK's own `update`/`edit` composites; {@link replaceEntry} is the public write.
   * @param entryId - The entry ID
   * @param req - The members to send
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link replaceEntry} returns
   */
  protected async replaceEntryPartial(entryId: number, req: Partial<ReplaceEntryScheduleRequest>, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "ReplaceScheduleEntry",
        resourceType: "schedule_entry",
        isMutation: true,
        resourceId: entryId,
      },
      (init) =>
        this.client.PUT("/schedule_entries/{entryId}.json", {
          ...init,
          params: {
            path: { entryId },
          },
          body: {
            summary: req.summary,
            starts_at: req.startsAt,
            ends_at: req.endsAt,
            description: req.description,
            participant_ids: req.participantIds,
            all_day: req.allDay,
            notify: req.notify,
            url: req.url,
            highlighted: req.highlighted,
          } as components["schemas"]["ReplaceScheduleEntryRequestContent"],
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a specific occurrence of a recurring schedule entry
   * @param entryId - The entry ID
   * @param date - The date
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ScheduleEntry
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.schedules.getEntryOccurrence(123, "example");
   * ```
   */
  async getEntryOccurrence(entryId: number, date: string, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "GetScheduleEntryOccurrence",
        resourceType: "schedule_entry_occurrence",
        isMutation: false,
        resourceId: entryId,
      },
      (init) =>
        this.client.GET("/schedule_entries/{entryId}/occurrences/{date}.json", {
          ...init,
          params: {
            path: { entryId, date },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
   * @param entryId - The entry ID
   * @param date - The date the occurrence falls on now, before the change.
   * @param req - Schedule_entry_occurrence request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ScheduleEntry
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.schedules.replaceEntryOccurrence(123, "example", { startsAt: "example", endsAt: "example" });
   * ```
   */
  async replaceEntryOccurrence(entryId: number, date: string, req: ReplaceEntryOccurrenceScheduleRequest, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    if (!req.startsAt) {
      throw Errors.validation("Starts at is required");
    }
    if (!req.endsAt) {
      throw Errors.validation("Ends at is required");
    }
    if (req.recursUntil && !isCalendarDate(req.recursUntil)) {
      throw Errors.validation("Recurs until must be in YYYY-MM-DD format");
    }
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "ReplaceScheduleEntryOccurrence",
        resourceType: "schedule_entry_occurrence",
        isMutation: true,
        resourceId: entryId,
      },
      (init) =>
        this.client.PUT("/schedule_entries/{entryId}/occurrences/{date}.json", {
          ...init,
          params: {
            path: { entryId, date },
          },
          body: {
            summary: req.summary,
            starts_at: req.startsAt,
            ends_at: req.endsAt,
            description: req.description,
            participant_ids: req.participantIds,
            all_day: req.allDay,
            url: req.url,
            highlighted: req.highlighted,
            apply_edits_to_future: req.applyEditsToFuture,
            recurrence_schedule: req.recurrenceSchedule,
            recurs_until: req.recursUntil,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a schedule
   * @param scheduleId - The schedule ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Schedule
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.schedules.get(123);
   * ```
   */
  async get(scheduleId: number, requestOptions?: RequestOptions): Promise<Schedule> {
    const response = await this.request<Schedule>(
      {
        service: "Schedules",
        operation: "GetSchedule",
        resourceType: "schedule",
        isMutation: false,
        resourceId: scheduleId,
      },
      (init) =>
        this.client.GET("/schedules/{scheduleId}.json", {
          ...init,
          params: {
            path: { scheduleId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update schedule settings
   * @param scheduleId - The schedule ID
   * @param req - Schedule_setting update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Schedule
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.schedules.updateSettings(123, { includeDueAssignments: true });
   * ```
   */
  async updateSettings(scheduleId: number, req: UpdateSettingsScheduleRequest, requestOptions?: RequestOptions): Promise<Schedule> {
    const response = await this.request<Schedule>(
      {
        service: "Schedules",
        operation: "UpdateScheduleSettings",
        resourceType: "schedule_setting",
        isMutation: true,
        resourceId: scheduleId,
      },
      (init) =>
        this.client.PUT("/schedules/{scheduleId}.json", {
          ...init,
          params: {
            path: { scheduleId },
          },
          body: {
            include_due_assignments: req.includeDueAssignments,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List entries on a schedule
   * @param scheduleId - The schedule ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every ScheduleEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.schedules.listEntries(123);
   *
   * // With options
   * const filtered = await client.schedules.listEntries(123, { status: "active" });
   * ```
   */
  async listEntries(scheduleId: number, options?: ListEntriesScheduleOptions, requestOptions?: RequestOptions): Promise<ListResult<ScheduleEntry>> {
    return this.requestPaginated<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "ListScheduleEntries",
        resourceType: "schedule_entrie",
        isMutation: false,
        resourceId: scheduleId,
      },
      (init) =>
        this.client.GET("/schedules/{scheduleId}/entries.json", {
          ...init,
          params: {
            path: { scheduleId },
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List entries on a schedule — one page.
   *
   * The single-page read of {@link listEntries}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param scheduleId - The schedule ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.schedules.listEntriesPage(123);
   * if (first.next) {
   *   const second = await client.schedules.listEntriesPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listEntriesPage(scheduleId: number, options?: ListEntriesPageScheduleOptions, requestOptions?: RequestOptions): Promise<Page<ScheduleEntry>> {
    return this.requestPage<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "ListScheduleEntries",
        resourceType: "schedule_entrie",
        isMutation: false,
        resourceId: scheduleId,
      },
      (init) =>
        this.client.GET("/schedules/{scheduleId}/entries.json", {
          ...init,
          params: {
            path: { scheduleId },
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/schedules/{scheduleId}/entries.json", params: { scheduleId } }, requestOptions
    );
  }

  /**
   * Create a new schedule entry
   * @param scheduleId - The schedule ID
   * @param req - Schedule_entry creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ScheduleEntry
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.schedules.createEntry(123, { summary: "example", startsAt: "example", endsAt: "example" });
   * ```
   */
  async createEntry(scheduleId: number, req: CreateEntryScheduleRequest, requestOptions?: RequestOptions): Promise<ScheduleEntry> {
    if (!req.summary) {
      throw Errors.validation("Summary is required");
    }
    if (!req.startsAt) {
      throw Errors.validation("Starts at is required");
    }
    if (!req.endsAt) {
      throw Errors.validation("Ends at is required");
    }
    if (req.recursUntil && !isCalendarDate(req.recursUntil)) {
      throw Errors.validation("Recurs until must be in YYYY-MM-DD format");
    }
    const response = await this.request<ScheduleEntry>(
      {
        service: "Schedules",
        operation: "CreateScheduleEntry",
        resourceType: "schedule_entry",
        isMutation: true,
        resourceId: scheduleId,
      },
      (init) =>
        this.client.POST("/schedules/{scheduleId}/entries.json", {
          ...init,
          params: {
            path: { scheduleId },
          },
          body: {
            summary: req.summary,
            starts_at: req.startsAt,
            ends_at: req.endsAt,
            description: req.description,
            participant_ids: req.participantIds,
            all_day: req.allDay,
            notify: req.notify,
            url: req.url,
            highlighted: req.highlighted,
            status: req.status,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
            recurrence_schedule: req.recurrenceSchedule,
            recurs_until: req.recursUntil,
            time_zone_name: req.timeZoneName,
          },
        })
      , requestOptions
    );
    return response;
  }
}