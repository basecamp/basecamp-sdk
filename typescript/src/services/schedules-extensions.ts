import { SchedulesService as GeneratedSchedulesService } from "../generated/services/schedules.js";
import { BasecampError } from "../errors.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { ReplaceEntryScheduleRequest, ScheduleEntry } from "../generated/services/schedules.js";
import { editReadOptions, recordAssignments, seedPersonIds, setMembers } from "./edit-fields.js";

/**
 * Request parameters for `updateEntry`.
 *
 * Every field is optional: a field you leave out is not sent, and Basecamp
 * keeps it as it is. A field you set is sent, including `{ highlighted: false }`,
 * `{ url: "" }` and `{ participantIds: [] }`, each of which clears.
 */
export interface UpdateScheduleEntryRequest {
  /** Summary text. Omit to leave unchanged; `""` clears it. */
  summary?: string;
  /**
   * When the entry starts — a bare date (`"2026-06-05"`) for an all-day entry,
   * a timestamp otherwise. Omit to leave unchanged.
   */
  startsAt?: string;
  /** When the entry ends, in the same spelling as `startsAt`. Omit to leave unchanged. */
  endsAt?: string;
  /** Rich text description (HTML). Omit to leave unchanged; `""` clears it. */
  description?: string;
  /** Whether the entry occupies whole days. Omit to leave unchanged. */
  allDay?: boolean;
  /** Replaces the entry's participants. Omit to leave them alone; `[]` removes everyone. */
  participantIds?: number[];
  /**
   * The entry's join link — a video-call URL or similar. Omit to leave it
   * alone; `""` clears it. Read back as `join_url`, never as `url`: an entry's
   * `url` is its own Basecamp API URL.
   */
  url?: string;
  /** Whether the entry is highlighted on the schedule. Omit to leave it alone; `false` removes it. */
  highlighted?: boolean;
  /** Whether to notify the relevant people. A directive, not state: sent only when true. */
  notify?: boolean;
}

/**
 * A schedule entry's writable fields, handed to the `editEntry` callback and
 * seeded from the read. Only the fields the callback assigns are sent;
 * Basecamp keeps the rest. Assignment is what counts, not the value:
 * `e.url = e.url` sends the join link, and a change in place
 * (`e.participantIds.push(7)`) is sent too. `notify` is
 * a directive, not a field: assigned alone it sends nothing.
 */
export interface ScheduleEntryFields {
  /** Summary text. Assign `""` to clear — the entry then reads back as "Untitled". */
  summary: string;
  /** Start date or timestamp, exactly as the server spelled it. */
  startsAt: string;
  /** End date or timestamp, exactly as the server spelled it. */
  endsAt: string;
  /** Rich text description (HTML). Assign `""` to clear. */
  description: string;
  /** Whether the entry occupies whole days. */
  allDay: boolean;
  /** Current participants, by person ID. Assign to replace them; `[]` removes everyone. */
  participantIds: number[];
  /** The current join link (the response's `join_url`), or `""`. Assign to change it. */
  url: string;
  /** Whether the entry is currently highlighted. Assign to change it. */
  highlighted: boolean;
  /**
   * Whether to notify the relevant people. Write-only — the API reports no such
   * field, so this reads back `undefined` until you assign to it. Sent only
   * when true, and in `editEntry` only beside an assigned field.
   */
  notify?: boolean;
}

/** The members `updateEntry` and `editEntry` may send. */
const MEMBERS = [
  "summary",
  "startsAt",
  "endsAt",
  "description",
  "allDay",
  "participantIds",
  "url",
  "highlighted",
  "notify",
] as const;

/** The members whose assignment makes `editEntry` write: every member but the `notify` directive. */
const FIELDS = MEMBERS.filter((key) => key !== "notify");

/**
 * SchedulesService with `updateEntry` and `editEntry` on top of the generated
 * surface (`getEntry`, `replaceEntry`, `createEntry`, `listEntries`, ...).
 *
 * Basecamp keeps every field a schedule entry update leaves out (bc3#15113), so
 * both send only what the caller set, through the replace operation. Both read
 * the entry first: hooks observe `GetScheduleEntry`, then
 * `ReplaceScheduleEntry`. `replaceEntry` is the write of the whole writable
 * state, with no read.
 *
 * **Non-recurring entries only.** `ensure_non_recurring_event` 302-redirects
 * both `show` and `update` for a recurring entry to one of its occurrences.
 * No SDK follows a write's redirect, so a PUT to a recurring entry would reach
 * the caller as an unexplained `api_error` (and a browser's opaque redirect
 * hides even its status). The default transport follows the GET's same-origin
 * redirect, so what a read of a recurring entry returns is one occurrence:
 * `updateEntry` and `editEntry` refuse a read carrying a
 * `recurrence_schedule`, or another entry's id, as a `usage` error before any
 * write (and, for `editEntry`, before the callback runs). The read is used
 * only for that refusal in `updateEntry`; nothing from it is written. Use
 * `getEntryOccurrence` to read one occurrence; `replaceEntry` on a recurring
 * entry surfaces the 302 as an `api_error`.
 */
export class SchedulesService extends GeneratedSchedulesService {
  /**
   * Sets the given fields on a schedule entry. It reads the entry first
   * (revalidating, SPEC §18 rule 7) only to refuse a recurring entry, then
   * sends one PUT of exactly the fields set: nothing from the read is written.
   * A field you leave out is not sent, and Basecamp keeps it; an explicit
   * `""`, `false` or `[]` clears. A request that sets nothing is sent as it
   * is, an empty body.
   *
   * @param entryId - The entry ID
   * @param req - Fields to set; fields left out are kept
   * @param requestOptions - Per-call request options (SPEC §13)
   * @returns The updated ScheduleEntry
   * @throws {BasecampError} If a request fails, or as `usage` before any PUT if the read is a recurring entry's or another entry's
   *
   * @example
   * ```ts
   * // Rename without touching the description, times or all-day flag.
   * await client.schedules.updateEntry(123, { summary: "Team Meeting & Kickoff" });
   *
   * // Drop the join link and the highlight; participants are left alone.
   * await client.schedules.updateEntry(123, { url: "", highlighted: false });
   * ```
   */
  async updateEntry(
    entryId: number,
    req: UpdateScheduleEntryRequest,
    requestOptions?: RequestOptions,
  ): Promise<ScheduleEntry> {
    // The call's one frozen snapshot, used by the read and the write.
    requestOptions = snapshotRequestOptions(requestOptions);
    await this.readNonRecurringEntry(entryId, "updateEntry", requestOptions);
    return this.replaceEntryPartial(entryId, wireRequest(req), requestOptions);
  }

  /**
   * Edits a schedule entry through a callback: GETs the entry, hands the
   * callback its writable fields seeded from the read, and PUTs only the
   * fields the callback assigned or changed in place. Assigning the value the
   * read returned still sends it. A callback that assigns no field (`notify` alone is not one)
   * sends no PUT, and `editEntry` returns the entry it read. If the callback
   * throws (or rejects), nothing is written.
   *
   * @param entryId - The entry ID
   * @param fn - Callback that assigns the fields to change
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read and the write
   * @returns The updated ScheduleEntry, or the entry as read when nothing was assigned
   * @throws {BasecampError} If the request fails, or as `usage` before the callback runs if the read is a recurring entry's or another entry's
   *
   * @example
   * ```ts
   * await client.schedules.editEntry(123, (e) => {
   *   e.summary = `🚨 ${e.summary}`;
   *   e.description = ""; // clears the description
   *   // participants, join link and highlight are not assigned, so they stay
   *   // off the wire and Basecamp keeps them.
   * });
   * ```
   */
  async editEntry(
    entryId: number,
    fn: (e: ScheduleEntryFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<ScheduleEntry> {
    // The call's one frozen snapshot, used by the read and the write.
    requestOptions = snapshotRequestOptions(requestOptions);
    const current = await this.readNonRecurringEntry(entryId, "editEntry", requestOptions);
    // `url` is seeded from the response's `join_url`, not its `url`: the
    // latter is the entry's own Basecamp API URL.
    const fields: ScheduleEntryFields = {
      summary: current.summary ?? "",
      startsAt: current.starts_at ?? "",
      endsAt: current.ends_at ?? "",
      description: current.description ?? "",
      allDay: current.all_day ?? false,
      participantIds: seedPersonIds(current.participants),
      url: current.join_url ?? "",
      highlighted: current.highlighted ?? false,
    };
    const { view, edited } = recordAssignments(fields);
    await fn(view);
    const assigned = edited();
    if (!FIELDS.some((key) => assigned.has(key))) return current;
    return this.replaceEntryPartial(entryId, wireRequest(setMembers(fields, MEMBERS, assigned)), requestOptions);
  }

  /**
   * The revalidating read (SPEC §18 rule 7) `updateEntry` and `editEntry` make
   * before writing, refusing as `usage` a recurring entry's read or another
   * entry's. A recurring entry's PUT answers a 302 no SDK follows, which would
   * reach the caller as an unexplained `api_error` (and a browser hides even
   * its status), so both refuse it here, before any write.
   */
  private async readNonRecurringEntry(
    entryId: number,
    method: string,
    requestOptions: RequestOptions | undefined,
  ): Promise<ScheduleEntry> {
    const current = await this.getEntry(entryId, editReadOptions(requestOptions));
    // Recurrence first: an occurrence bc3 redirects to renders its own id, so
    // a recurring entry's read fails both checks and is named for what it is.
    if (current.recurrence_schedule != null) {
      throw new BasecampError(
        "usage",
        `Schedule entry ${entryId} recurs; ${method} serves non-recurring entries only`,
        { hint: "Read one occurrence with getEntryOccurrence, and change it with replaceEntryOccurrence." },
      );
    }
    // Strictly the number addressed: a string, an array or a missing id is
    // not a read this call can tell is this entry's.
    if (current.id !== entryId) {
      const id: unknown = current.id;
      throw new BasecampError(
        "usage",
        `The read of schedule entry ${entryId} answered for ${typeof id === "number" ? `entry ${id}` : "no numeric id"}; ${method} writes only the entry it read`,
        { hint: "Use replaceEntry to write the entry deliberately." },
      );
    }
    return current;
  }
}

/** The members to send: each one set, but `notify` only when true. */
function wireRequest(req: Partial<ReplaceEntryScheduleRequest>): Partial<ReplaceEntryScheduleRequest> {
  const out = setMembers(req, MEMBERS);
  if (out.notify !== true) delete out.notify;
  return out;
}
