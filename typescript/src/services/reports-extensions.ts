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
import { describeValue } from "./merge-safe.js";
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

/**
 * Options for {@link ReportsService.upcomingMerged} and
 * {@link ReportsService.myUpcomingScheduleMerged}. Nothing here is sent on the
 * wire: it changes the order of the merged list and nothing else.
 */
export interface UpcomingMergedOptions {
  /**
   * The IANA zone name (`"America/Los_Angeles"`) the order reads calendar
   * dates in: whether an element started before the window, and when an
   * all-day element starts. Absent means UTC. Resolved with `Intl` before any
   * request; a zone it cannot resolve is a `usage` error.
   */
  timeZone?: string;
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
   * 1. elements whose `starts_at`, as a calendar date in the zone, falls
   *    before `windowStartsOn` sort after all that do not (a bare date is its
   *    own calendar date in every zone);
   * 2. then `starts_at` as an instant — a bare date is the first instant of
   *    that day in the zone (local midnight, or the end of the skipped hour
   *    where the zone skips midnight, as Rails' `Date#in_time_zone` reads it),
   *    a timestamp the instant its offset names, never compared as text;
   * 3. then `id`, ascending;
   * 4. then position in the read, `schedule_entries` before
   *    `recurring_schedule_entry_occurrences`, each in wire order.
   *
   * Nothing is deduplicated: occurrences of one entry share its `id`, so an
   * element's identity is `id` with `starts_at`.
   *
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge
   * @param options - `timeZone`: the IANA zone the order reads calendar dates in, also sent as `time_zone` so the server bounds the window at its midnights; UTC, and nothing sent, when absent
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read unchanged
   * @returns The merged entries and the read's assignables
   * @throws {BasecampError} `usage` before any request when `windowStartsOn` is not a
   *   `YYYY-MM-DD` calendar date, or `options.timeZone` is not a zone `Intl` resolves; `api_error` when a `starts_at` is neither a date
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
    options?: UpcomingMergedOptions,
    requestOptions?: RequestOptions,
  ): Promise<MergedUpcomingSchedule> {
    const windowStart = windowStartDate(windowStartsOn, "upcomingMerged");
    const zone = resolveZone(options?.timeZone, "upcomingMerged");
    const envelope = await this.upcoming(windowStartsOn, windowEndsOn, { timeZone: options?.timeZone }, requestOptions);
    return mergeUpcoming(envelope, windowStart, zone, "GetUpcomingSchedule");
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
   * 1. elements whose `starts_at`, as a calendar date in the zone, falls
   *    before `windowStartsOn` sort after all that do not (a bare date is its
   *    own calendar date in every zone);
   * 2. then `starts_at` as an instant — a bare date is the first instant of
   *    that day in the zone (local midnight, or the end of the skipped hour
   *    where the zone skips midnight, as Rails' `Date#in_time_zone` reads it),
   *    a timestamp the instant its offset names, never compared as text;
   * 3. then `id`, ascending;
   * 4. then position in the read, `schedule_entries` before
   *    `recurring_schedule_entry_occurrences`, each in wire order.
   *
   * Nothing is deduplicated: occurrences of one entry share its `id`, so an
   * element's identity is `id` with `starts_at`.
   *
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`; the server's to judge
   * @param options - `timeZone`: the IANA zone the order reads calendar dates in, also sent as `time_zone` so the server bounds the window at its midnights; UTC, and nothing sent, when absent
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read unchanged
   * @returns The merged entries and the read's assignables
   * @throws {BasecampError} `usage` before any request when `windowStartsOn` is not a
   *   `YYYY-MM-DD` calendar date, or `options.timeZone` is not a zone `Intl` resolves; `api_error` when a `starts_at` is neither a date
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
    options?: UpcomingMergedOptions,
    requestOptions?: RequestOptions,
  ): Promise<MergedUpcomingSchedule> {
    const windowStart = windowStartDate(windowStartsOn, "myUpcomingScheduleMerged");
    const zone = resolveZone(options?.timeZone, "myUpcomingScheduleMerged");
    const envelope = await this.myUpcomingSchedule(windowStartsOn, windowEndsOn, { timeZone: options?.timeZone }, requestOptions);
    return mergeUpcoming(envelope, windowStart, zone, "GetMyUpcomingSchedule");
  }
}

/**
 * The window's first day, validated, or a `usage` error. Only a real
 * `YYYY-MM-DD` calendar date passes: the merge needs the day to tell what
 * started before the window, and a timestamp names no one day.
 */
function windowStartDate(windowStartsOn: unknown, method: string): string {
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
      `${method}: windowStartsOn must be a YYYY-MM-DD calendar date, got ${describeValue(windowStartsOn)}`,
      "pass the window's first day as YYYY-MM-DD, e.g. \"2026-06-01\"",
    );
  }
  return parsed.date;
}

/** How the order reads calendar dates: in UTC, or in the caller's zone. */
interface Zone {
  /** The `YYYY-MM-DD` calendar date an instant (epoch ms) falls on. */
  dateOf(instant: number): string;
  /** The first instant (epoch ms) of a `YYYY-MM-DD` day. */
  startOf(date: string): number;
}

const DAY_MS = 86_400_000;

const UTC_ZONE: Zone = {
  dateOf: (instant) => {
    const d = new Date(instant);
    return ymd(d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate());
  },
  startOf: midnightUTC,
};

/**
 * The caller's zone, or a `usage` error before any request. Absent is UTC.
 * Anything else goes to `Intl`, never `undefined` (which `Intl` reads as the
 * host's zone); `Intl` throws a RangeError for a name it cannot resolve,
 * `""` included.
 */
function resolveZone(timeZone: unknown, method: string): Zone {
  if (timeZone === undefined) return UTC_ZONE;
  let format: Intl.DateTimeFormat | undefined;
  if (typeof timeZone === "string") {
    try {
      format = new Intl.DateTimeFormat("en-US", {
        timeZone,
        hourCycle: "h23",
        era: "short",
        year: "numeric",
        month: "numeric",
        day: "numeric",
        hour: "numeric",
        minute: "numeric",
        second: "numeric",
      });
    } catch {
      format = undefined;
    }
  }
  if (format === undefined) {
    throw Errors.usage(
      `${method}: timeZone must be an IANA time zone name, got ${describeValue(timeZone)}`,
      "pass a zone name such as \"America/Los_Angeles\", or omit timeZone for UTC",
    );
  }
  return intlZone(format);
}

function intlZone(format: Intl.DateTimeFormat): Zone {
  /** Wall-clock fields of an instant in the zone. */
  const wall = (instant: number): Record<string, number> => {
    const fields: Record<string, number> = {};
    let beforeCommonEra = false;
    for (const part of format.formatToParts(instant)) {
      if (part.type === "era") beforeCommonEra = part.value === "BC";
      else if (part.type !== "literal") fields[part.type] = Number(part.value);
    }
    // Intl counts years by era (ISO 0000 is 1 BC); the wire's years are astronomical.
    if (beforeCommonEra) fields["year"] = 1 - fields["year"]!;
    return fields;
  };
  const dateOf = (instant: number): string => {
    const w = wall(instant);
    return ymd(w["year"]!, w["month"]!, w["day"]!);
  };
  /** The zone's UTC offset at an instant, in ms (whole seconds). */
  const offsetAt = (instant: number): number => {
    const w = wall(instant);
    // Date.UTC reads a year of 0–99 as 1900–1999; setUTCFullYear takes the year as written.
    const wallClock = new Date(0);
    wallClock.setUTCFullYear(w["year"]!, w["month"]! - 1, w["day"]!);
    wallClock.setUTCHours(w["hour"]!, w["minute"]!, w["second"]!, 0);
    const local = wallClock.getTime();
    return local - Math.floor(instant / 1000) * 1000;
  };
  const cache = new Map<string, number>();
  const startOf = (date: string): number => {
    const known = cache.get(date);
    if (known !== undefined) return known;
    const midnight = midnightUTC(date);
    // The offsets a day either side of midnight are the two a transition near
    // it moves between; each makes one candidate for local midnight.
    const candidates = [midnight - offsetAt(midnight - DAY_MS), midnight - offsetAt(midnight + DAY_MS)].sort(
      (a, b) => a - b,
    );
    // The earliest that reads back as midnight on the day (an ambiguous
    // midnight resolves to its first occurrence).
    let start = candidates.find((t) => offsetAt(t) === midnight - t);
    if (start === undefined) {
      // Midnight is skipped: the day starts at the transition, the first
      // instant whose local date is the day, found to the second between the
      // candidate before it and the one after it.
      let lo = candidates[0]! / 1000;
      let hi = candidates[1]! / 1000;
      while (hi - lo > 1) {
        const mid = Math.floor((lo + hi) / 2);
        if (dateOf(mid * 1000) < date) lo = mid;
        else hi = mid;
      }
      start = hi * 1000;
    }
    cache.set(date, start);
    return start;
  };
  return { dateOf, startOf };
}

/** Midnight UTC on a `YYYY-MM-DD` day. */
function midnightUTC(date: string): number {
  return Date.parse(`${date}T00:00:00Z`);
}

/** `YYYY-MM-DD`, comparable as text with any other this module builds. */
function ymd(year: number, month: number, day: number): string {
  return `${year < 0 ? "-" : ""}${String(Math.abs(year)).padStart(4, "0")}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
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
  windowStart: string,
  zone: Zone,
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
    const start = parseStart(entry, operation);
    // Calendar dates compared as YYYY-MM-DD text: a bare date is its own day
    // in every zone, a timestamp the day it falls on in the zone.
    // A zone can carry a valid instant out of four-digit years: "10000-01-01" follows
    // every window start, "-0001-12-31" precedes them all.
    const date = start.kind === "date" ? start.date : zone.dateOf(start.instant.getTime());
    const before = date.startsWith("-") || (date.length === windowStart.length && date < windowStart);
    const instant = start.kind === "date" ? zone.startOf(start.date) : start.instant.getTime();
    return { startedBefore: before ? 1 : 0, instant, id: entry.id, position, entry };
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
 * An element's `starts_at`, parsed: a bare date or a timestamp with an
 * offset. Anything else, or an element that is not an object or has no
 * numeric id, fails the call as a statusless `api_error` rather than sorting
 * somewhere.
 */
function parseStart(entry: unknown, operation: string): ReturnType<typeof parseFlexibleTime> {
  const record =
    entry !== null && typeof entry === "object" && !Array.isArray(entry)
      ? (entry as Record<string, unknown>)
      : undefined;
  const startsAt = record?.["starts_at"];
  if (record === undefined || !Number.isInteger(record["id"]) || typeof startsAt !== "string") {
    throw Errors.apiError(
      `${operation} answered a schedule entry without an integer id and a starts_at`,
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
  return parsed;
}
