import { TodolistsService as GeneratedTodolistsService } from "../generated/services/todolists.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { Todolist } from "../generated/services/todolists.js";
import { editReadOptions, recordAssignments, setMembers } from "./edit-fields.js";

/**
 * Request parameters for update. Every field is optional: a field you leave
 * out is not sent, and Basecamp keeps it as it is. `""` clears the
 * description.
 */
export interface UpdateTodolistRequest {
  /** Display name. Omit to leave unchanged. */
  name?: string;
  /** Rich text description (HTML). Omit to leave unchanged; `""` clears it. */
  description?: string;
  /**
   * `true` plots the list on the project's hill chart, `false` takes it off.
   * Sent only when set, so leaving it out leaves the list as it is.
   */
  trackTodolist?: boolean;
}

/**
 * A todolist's writable fields, handed to the `edit` callback and seeded from
 * the read. Only the fields the callback assigns are sent; Basecamp keeps the
 * rest. Clearing the description means assigning it `""`.
 */
export interface TodolistFields {
  /** Display name (the server rejects an empty one with a 422). */
  name: string;
  /** Rich text description (HTML). Assign `""` to clear. */
  description: string;
  /**
   * Write-only: never populated from the current list, because no response says
   * whether a list is tracked. Assign `true` to plot the list on the project's
   * hill chart or `false` to take it off; unassigned, it isn't sent and nothing
   * changes. In `edit`, assigned without `name` or `description`, it is sent
   * beside the list's name as read, because Basecamp refuses a body that
   * carries only this directive.
   */
  trackTodolist?: boolean;
}

/** The members `update` and `edit` may send. */
const MEMBERS = ["name", "description", "trackTodolist"] as const;

/** The stored fields: assigning one makes `edit` write. `trackTodolist` is a directive. */
const FIELDS = ["name", "description"] as const;

/**
 * TodolistsService with `update` and `edit` on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field a to-do list update leaves out (bc3#15113), so
 * both send only what the caller set, through the replace operation: hooks
 * observe `UpdateTodolistOrGroup` (after `GetTodolistOrGroup`, for `edit`).
 * `replace` is the write of the whole writable state.
 *
 * The route serves a to-do list and a to-do list group alike, and both are the
 * one flat `Todolist` shape; nothing here branches on the variant.
 */
export class TodolistsService extends GeneratedTodolistsService {
  /**
   * Sets the given fields on a todolist in one PUT. A field you leave out is
   * not sent, and Basecamp keeps it; `""` clears the description. A request
   * that sets nothing is sent as it is, an empty body.
   *
   * @param id - The todolist ID
   * @param req - Fields to set; fields left out are kept
   * @param requestOptions - Per-call request options (SPEC §13)
   * @returns The updated Todolist
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * // Rename without touching the description.
   * await client.todolists.update(123, { name: "Hardware" });
   * ```
   */
  async update(id: number, req: UpdateTodolistRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    return this.replacePartial(id, setMembers(req, MEMBERS), snapshotRequestOptions(requestOptions));
  }

  /**
   * Edits a todolist through a callback: GETs the todolist, hands the callback
   * its writable fields seeded from the read, and PUTs only the fields the
   * callback assigned or changed in place. Assigning the value the read
   * returned still sends it.
   * A callback that assigns nothing sends no PUT, and `edit` returns the
   * todolist it read. `trackTodolist` assigned alone is sent beside the name
   * as read (Basecamp refuses a track-only body). If the callback throws (or
   * rejects), nothing is written.
   *
   * @param id - The todolist ID
   * @param fn - Callback that assigns the fields to change
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read and the write
   * @returns The updated Todolist, or the todolist as read when nothing was assigned
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todolists.edit(123, (t) => {
   *   t.name = `🚨 ${t.name}`;
   *   t.description = ""; // clears the description
   * });
   * ```
   */
  async edit(
    id: number,
    fn: (t: TodolistFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<Todolist> {
    // The call's one frozen snapshot, used by the read and the write.
    requestOptions = snapshotRequestOptions(requestOptions);
    const current = await this.get(id, undefined, editReadOptions(requestOptions));
    const fields: TodolistFields = { name: current.name ?? "", description: current.description ?? "" };
    const { view, edited } = recordAssignments(fields);
    await fn(view);
    const assigned = edited();
    const assignedField = FIELDS.some((key) => assigned.has(key));
    const toggles = assigned.has("trackTodolist") && fields.trackTodolist != null;
    if (!assignedField && !toggles) return current;
    // The one place edit sends a field the callback did not assign: Basecamp
    // answers a body carrying only track_todolist with a 400, so a toggle on
    // its own goes beside the name as read, which changes nothing stored.
    const send = assignedField ? assigned : new Set([...assigned, "name"]);
    return this.replacePartial(id, setMembers(fields, MEMBERS, send), requestOptions);
  }
}
