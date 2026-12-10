/**
 * `ReportsService.upcomingMerged` and `ReportsService.myUpcomingScheduleMerged`
 * — the upcoming schedule as one list (SPEC §18 "Merged Upcoming Schedule").
 *
 * `GetUpcomingSchedule` and `GetMyUpcomingSchedule` answer non-recurring
 * entries and recurring occurrences in two arrays, each sorted on its own, so a
 * caller reading only `schedule_entries` loses every repeating event and one
 * concatenating the two gets a list out of start order. These composites make
 * the one generated read and merge the two arrays the way bc3's web calendar
 * does.
 *
 * Hand-written composition over the generated service (SPEC §18): no wire
 * request of its own, no synthetic operation identity — hooks see
 * `GetUpcomingSchedule` / `GetMyUpcomingSchedule` (rule 3). It lives in
 * `src/services/*-extensions.ts` and is wired in `client.ts`, the placement
 * §18 rule 5 designates for TypeScript.
 */

import { Errors, truncateErrorMessage } from "../errors.js";
import { parseFlexibleTime } from "../flexible-time.js";
import { ReportsService as GeneratedReportsService } from "../generated/services/reports.js";
import type { components } from "../generated/schema.js";
import type { RequestOptions } from "../request-options.js";

/** One element of the merged list: an entry or an occurrence, exactly as decoded. */
export type UpcomingScheduleEntry = components["schemas"]["UpcomingScheduleEntry"];
/** A to-do, card or step due in the window, exactly as decoded. */
export type UpcomingAssignable = components["schemas"]["UpcomingAssignable"];

/**
 * What {@link ReportsService.upcomingMerged} and
 * {@link ReportsService.myUpcomingScheduleMerged} answer.
 *
 * Keys are the wire spelling, as on every result type in this SDK: the
 * generated types are the API's own snake_case shapes.
 */
export interface MergedUpcomingSchedule {
  /**
   * `schedule_entries` and `recurring_schedule_entry_occurrences` merged, in
   * bc3's upcoming-first order. Not deduplicated: every occurrence of one
   * repeating entry carries that entry's `id`, so an element's identity here
   * is `id` with `starts_at`, never `id` alone.
   */
  schedule_entries: UpcomingScheduleEntry[];
  /** The read's own `assignables`, untouched, in wire order. */
  assignables: UpcomingAssignable[];
}

type UpcomingEnvelope = components["schemas"]["GetUpcomingScheduleResponseContent"];

const MALFORMED_HINT = "the response is malformed; the upcoming schedule cannot be merged from it";

/**
 * ReportsService with the merged upcoming-schedule reads on top of the
 * generated surface (`upcoming`, `myUpcomingSchedule`, `progress`, ...).
 */
export class ReportsService extends GeneratedReportsService {
  /**
   * The account's upcoming schedule with its non-recurring entries and
   * recurring occurrences merged into one list.
   *
   * Makes exactly one `GetUpcomingSchedule` read with the caller's request
   * options, cache policy included (a read-only composite, SPEC §18 rule 7). A
   * failed read is this call's error, unchanged.
   *
   * **Order** is bc3's `Recording::Scheduled#upcoming_first_key`
   * (`app/models/recording/scheduled.rb`), applied at every length:
   * 1. elements whose `starts_at`, as a UTC calendar date, falls before
   *    `windowStartsOn` sort after all that do not;
   * 2. then `starts_at` as an instant — a bare date is midnight UTC that day, a
   *    timestamp the instant its offset names, never compared as text;
   * 3. then `id`, ascending;
   * 4. then position in the read, `schedule_entries` before
   *    `recurring_schedule_entry_occurrences`, each in wire order.
   *
   * Nothing is deduplicated: occurrences of one entry share its `id`, so an
   * element's identity is `id` with `starts_at`.
   *
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read unchanged
   * @returns The merged entries and the read's assignables
   * @throws {BasecampError} `usage` before any request when `windowStartsOn` is not a
   *   `YYYY-MM-DD` calendar date; `api_error` when a `starts_at` is neither a date
   *   nor a timestamp; otherwise the read's own error
   *
   * @example
   * ```ts
   * const { schedule_entries } = await client.reports.upcomingMerged("2026-06-01", "2026-06-30");
   * ```
   */
  async upcomingMerged(
    windowStartsOn: string,
    windowEndsOn: string,
    requestOptions?: RequestOptions,
  ): Promise<MergedUpcomingSchedule> {
    const windowStart = windowStartInstant(windowStartsOn, "upcomingMerged");
    const envelope = await this.upcoming(windowStartsOn, windowEndsOn, requestOptions);
    return mergeUpcoming(envelope, windowStart, "GetUpcomingSchedule");
  }

  /**
   * The current user's own upcoming schedule with its non-recurring entries
   * and recurring occurrences merged into one list.
   *
   * Makes exactly one `GetMyUpcomingSchedule` read with the caller's request
   * options, cache policy included (SPEC §18 rule 7). A failed read is this
   * call's error, unchanged.
   *
   * **Order** is bc3's `Recording::Scheduled#upcoming_first_key`
   * (`app/models/recording/scheduled.rb`), applied at every length:
   * 1. elements whose `starts_at`, as a UTC calendar date, falls before
   *    `windowStartsOn` sort after all that do not;
   * 2. then `starts_at` as an instant — a bare date is midnight UTC that day, a
   *    timestamp the instant its offset names, never compared as text;
   * 3. then `id`, ascending;
   * 4. then position in the read, `schedule_entries` before
   *    `recurring_schedule_entry_occurrences`, each in wire order.
   *
   * Nothing is deduplicated: occurrences of one entry share its `id`, so an
   * element's identity is `id` with `starts_at`.
   *
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read unchanged
   * @returns The merged entries and the read's assignables
   * @throws {BasecampError} `usage` before any request when `windowStartsOn` is not a
   *   `YYYY-MM-DD` calendar date; `api_error` when a `starts_at` is neither a date
   *   nor a timestamp; otherwise the read's own error
   *
   * @example
   * ```ts
   * const { schedule_entries } = await client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30");
   * ```
   */
  async myUpcomingScheduleMerged(
    windowStartsOn: string,
    windowEndsOn: string,
    requestOptions?: RequestOptions,
  ): Promise<MergedUpcomingSchedule> {
    const windowStart = windowStartInstant(windowStartsOn, "myUpcomingScheduleMerged");
    const envelope = await this.myUpcomingSchedule(windowStartsOn, windowEndsOn, requestOptions);
    return mergeUpcoming(envelope, windowStart, "GetMyUpcomingSchedule");
  }
}

/**
 * The window's first day as midnight UTC, in epoch milliseconds, or a `usage`
 * error. Only a real `YYYY-MM-DD` calendar date passes: the merge needs the
 * day to tell what started before the window, and a timestamp names no one day.
 */
function windowStartInstant(windowStartsOn: unknown, method: string): number {
  let parsed: ReturnType<typeof parseFlexibleTime> | undefined;
  if (typeof windowStartsOn === "string") {
    try {
      parsed = parseFlexibleTime(windowStartsOn);
    } catch {
      parsed = undefined;
    }
  }
  if (parsed?.kind !== "date") {
    throw Errors.usage(
      `${method}: windowStartsOn must be a YYYY-MM-DD calendar date, got ${JSON.stringify(windowStartsOn)}`,
      "pass the window's first day as YYYY-MM-DD, e.g. \"2026-06-01\"",
    );
  }
  return midnightUTC(parsed.date);
}

/** Midnight UTC on a `YYYY-MM-DD` day. A date-only ISO string parses as UTC. */
function midnightUTC(date: string): number {
  return Date.parse(`${date}T00:00:00Z`);
}

/** One element with its full sort key. */
interface Keyed {
  startedBefore: number;
  instant: number;
  id: number;
  position: number;
  entry: UpcomingScheduleEntry;
}

function mergeUpcoming(
  envelope: UpcomingEnvelope,
  windowStart: number,
  operation: string,
): MergedUpcomingSchedule {
  const entries = wireArray<UpcomingScheduleEntry>(envelope, "schedule_entries", operation);
  const occurrences = wireArray<UpcomingScheduleEntry>(
    envelope,
    "recurring_schedule_entry_occurrences",
    operation,
  );
  const assignables = wireArray<UpcomingAssignable>(envelope, "assignables", operation);

  const keyed: Keyed[] = [...entries, ...occurrences].map((entry, position) => {
    const instant = startInstant(entry, operation);
    // The UTC calendar date of starts_at is before the window's first day
    // exactly when the instant is before that day's midnight UTC.
    return { startedBefore: instant < windowStart ? 1 : 0, instant, id: entry.id, position, entry };
  });

  // A full key, so the order does not lean on the sort's stability.
  keyed.sort(
    (a, b) =>
      a.startedBefore - b.startedBefore ||
      a.instant - b.instant ||
      a.id - b.id ||
      a.position - b.position,
  );

  return { schedule_entries: keyed.map((k) => k.entry), assignables };
}

/** An envelope array, or a statusless `api_error` for a body that lacks one. */
function wireArray<T>(envelope: unknown, key: string, operation: string): T[] {
  const value =
    envelope !== null && typeof envelope === "object" && !Array.isArray(envelope)
      ? (envelope as Record<string, unknown>)[key]
      : undefined;
  if (!Array.isArray(value)) {
    throw Errors.apiError(`${operation} answered no ${key} array`, undefined, {
      retryable: false,
      hint: MALFORMED_HINT,
    });
  }
  return value as T[];
}

/**
 * An element's `starts_at` as epoch milliseconds: a bare date is midnight UTC
 * (bc3's `in_time_zone` on a UTC host), a timestamp the instant it names.
 * Anything else, or an element that is not an object or has no numeric id,
 * fails the call as a statusless `api_error` rather than sorting somewhere.
 */
function startInstant(entry: unknown, operation: string): number {
  const record =
    entry !== null && typeof entry === "object" && !Array.isArray(entry)
      ? (entry as Record<string, unknown>)
      : undefined;
  const startsAt = record?.["starts_at"];
  if (record === undefined || typeof record["id"] !== "number" || typeof startsAt !== "string") {
    throw Errors.apiError(
      `${operation} answered a schedule entry without a numeric id and a starts_at`,
      undefined,
      { retryable: false, hint: MALFORMED_HINT },
    );
  }
  let parsed: ReturnType<typeof parseFlexibleTime>;
  try {
    parsed = parseFlexibleTime(startsAt);
  } catch {
    throw Errors.apiError(
      truncateErrorMessage(
        `${operation} answered schedule entry ${record["id"]} with a starts_at that is neither a date nor a timestamp: ${JSON.stringify(startsAt)}`,
      ),
      undefined,
      { retryable: false, hint: MALFORMED_HINT },
    );
  }
  return parsed.kind === "date" ? midnightUTC(parsed.date) : parsed.instant.getTime();
}
