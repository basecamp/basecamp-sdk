import { TodolistsService as GeneratedTodolistsService } from "../generated/services/todolists.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { Todolist } from "../generated/services/todolists.js";
import { Errors, truncateErrorMessage } from "../errors.js";
import { mergeReadOptions } from "./merge-safe.js";

/**
 * Renders a value for an error message without ever throwing.
 *
 * The guard's own error path must not fail while explaining a failure.
 * `JSON.stringify` raises `TypeError` on a circular structure, and a value can
 * carry a `toJSON` that throws — either would replace a clean `api_error`/`usage`
 * with an incidental `TypeError` and lose the diagnosis. The type name is always
 * available; the rendering is a bonus, capped per §9 and dropped if it fails.
 */
function describeValue(value: unknown): string {
  const kind = value === null ? "null" : Array.isArray(value) ? "array" : typeof value;
  try {
    const rendered = JSON.stringify(value);
    return rendered === undefined ? kind : `${kind} ${truncateErrorMessage(rendered)}`;
  } catch {
    return kind;
  }
}

/**
 * Level 1 of the wire-to-written-value path: the response must be a JSON object
 * before any field is probed.
 *
 * One level up from the malformed-*field* guards. A successful GET can still
 * return a scalar, an array, or null, and each fails a different way without
 * this: `null.name` throws a raw `TypeError` instead of the documented
 * statusless `api_error`, while a scalar or an **array** yields `undefined` for
 * every key and so gets misdiagnosed one rung down as "name is missing from the
 * response" — a body-shape fault reported as a field fault. The array case is
 * the one that used to fall through silently, and `Array.isArray` is what keeps
 * it caught here.
 *
 * Since #544 the route is modelled as one flat `Todolist` — the `TodolistOrGroup`
 * union and its `{ todolist } | { group }` arms are gone, and with them the
 * middle rung of this path. It is object → scalar now: the body (here) and each
 * writable field (`writableString`). A string has no interior, so there is no
 * third. What is emphatically NOT gone is validation: `schema.d.ts` is erased at
 * build time, so a flat shape gives TypeScript no decoder it did not have
 * before. Structural safety for this SDK is #578.
 *
 * The cast is an assertion about the body's shape only. It claims nothing about
 * the fields, which `writableString` still checks one by one.
 */
function requireTodolistObject(response: unknown, operation: string): Todolist {
  if (typeof response !== "object" || response === null || Array.isArray(response)) {
    throw malformedResponse(
      `${operation} returned ${describeValue(response)} where a todolist object was expected`,
      "The merge-safe update/edit read this record's fields before rewriting them, so a " +
        "non-object body cannot be used. Use replace() to write the record deliberately."
    );
  }
  return response as unknown as Todolist;
}

/**
 * Validates a caller-supplied writable value, the mirror of the read step.
 *
 * `writableString` owns *response* provenance; this owns *caller* provenance,
 * and the two are one rule seen from opposite ends. `edit` hands the caller a
 * mutable `TodolistFields` and the annotation is erased at build time, so a
 * closure assigning `42` or `[]` — trivially reachable from plain JS, or from
 * TypeScript via `as any` — would otherwise walk straight into the full-replace
 * PUT and write it. That is caller misuse, hence `usage`, where the same wrong
 * type arriving from the server is `api_error`.
 */
function callerString(fields: TodolistFields, key: "name" | "description"): string {
  const value: unknown = fields[key];
  if (typeof value !== "string") {
    throw Errors.usage(
      truncateErrorMessage(`todolist ${key} must be a string, got ${describeValue(value)}`),
      "The full writable state is PUT back verbatim, so a non-string would be written to the " +
        'record. Assign a string; use "" to clear.'
    );
  }
  return value;
}

/** Builds the malformed-response error, with the message capped per SPEC §9. */
function malformedResponse(message: string, hint: string) {
  // api_error, not usage: the value arrived in a successful API response, so
  // nothing the caller passed is at fault. Statusless — there is no HTTP status
  // to attribute, the transport succeeded — and non-retryable, because
  // re-requesting cannot repair a malformed body.
  return Errors.apiError(truncateErrorMessage(message), undefined, {
    hint,
    retryable: false,
  });
}

/**
 * Reads a writable string field off a fetched todolist, refusing to pass a
 * malformed one through.
 *
 * **Classification is by origin, not by value.** The same empty string is a
 * caller error when the caller passed it and malformed response data when it
 * came off the wire, so each provenance is checked where it is unambiguous:
 * this read step owns the response, and `putFields` owns the caller. That is
 * why an empty `name` here is an `api_error` while an empty `name` the caller
 * supplied is a `UsageError` — same value, different origin, different fault.
 *
 * **Presence and non-emptiness are two different claims, and only one of them
 * is per-field.** Since #544 `name` and `description` are both `@required` and
 * never null on this shape — BC3's `format_api_content` funnels a blank rich
 * text through `call_pipeline`, which returns `""` rather than nil — so for
 * *both* fields an absent key and an explicit `null` are malformed, and both
 * are refused here before any PUT. Reading either as `""` would put that `""`
 * in the full-replace body and erase the record's real value on a call that
 * never mentioned the field.
 *
 * `nonEmpty` is the *other* claim and holds for `name` alone: BC3
 * presence-validates the attribute, so no real todolist carries an empty one
 * and `""` off the wire is malformed too. `description` has no such validation
 * — a description-less list carries `""`, which is the ordinary case — so an
 * empty description is a real value, preserved and resent verbatim.
 *
 * Anything of the wrong type is malformed either way: `?? ""` only coalesces
 * null and undefined, so a number, boolean, array or object would ride through
 * **verbatim** into the full-replace PUT and overwrite the real value.
 *
 * The type annotation on the GET result is a compile-time claim about runtime
 * data that nothing validates — `schema.d.ts` is erased at build time, so
 * TypeScript has no decoder that rejects a wrong-typed field the way Go's
 * `json.Unmarshal`, Swift's `Codable`, or kotlinx.serialization do. That puts
 * this composite in the same position as the Python and Ruby ones: the check
 * has to be explicit here. The shipped Todos and Cards analogues are #576.
 */
function writableString(
  todolist: Todolist,
  key: "name" | "description",
  opts: { nonEmpty?: boolean } = {}
): string {
  const value: unknown = todolist[key];
  if (!(key in todolist) || value === undefined) {
    throw malformedResponse(
      `todolist ${key} is missing from the response`,
      `${key} is required on every todolist, so a body without one is a malformed response, ` +
        "not an empty value to preserve. The merge-safe update/edit PUT the full writable " +
        "state back, so reading it as empty would erase the record's real value."
    );
  }
  if (value === null) {
    throw malformedResponse(
      `todolist ${key} is null in the response`,
      `${key} is required and never null, so a null one is a malformed response, not an empty ` +
        "value to preserve. The merge-safe update/edit PUT the full writable state back, so " +
        "reading it as empty would erase the record's real value."
    );
  }
  if (typeof value !== "string") {
    throw malformedResponse(
      `todolist ${key} is not a string: ${describeValue(value)}`,
      "The merge-safe update/edit resend this field verbatim, so a malformed value would " +
        "overwrite the current one. Use replace() to write the record deliberately."
    );
  }
  if (opts.nonEmpty && value === "") {
    throw malformedResponse(
      `todolist ${key} is empty in the response`,
      `${key} is presence-validated server-side, so an empty one is a malformed response. ` +
        "The caller did not ask to clear it."
    );
  }
  return value;
}

/**
 * Request parameters for update. Every field is optional: an omitted field
 * is left untouched on the todolist, guaranteed. An explicitly-passed empty
 * string is a set (clears the description).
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
 * A todolist's full writable state, handed to the `edit` callback. The whole
 * object is PUT back to the server, so clearing the description means setting
 * it empty (`""`) — there is no third state. `trackTodolist` is the one member
 * that isn't list state.
 */
export interface TodolistFields {
  /** Display name (required; the server rejects a missing one with a 422). */
  name: string;
  /** Rich text description (HTML). Set `""` to clear. */
  description: string;
  /**
   * Write-only: never populated from the current list, because no response says
   * whether a list is tracked. Set `true` to plot the list on the project's hill
   * chart or `false` to take it off; unset, it isn't sent and nothing changes.
   */
  trackTodolist?: boolean;
}

/**
 * TodolistsService with merge-safe `update` and read-modify-write `edit` on
 * top of the generated surface (`get`, `replace`, ...).
 *
 * `PUT /{accountId}/todolists/{id}` is a full replace: BC3's
 * `TodolistsController#update` rebuilds the recordable from only the permitted
 * params, so a sparse PUT that omits `description` erases it, and one that
 * omits `name` is a 422 — the attribute is presence-validated server-side, so
 * omitting it is never a preserve. The list's writable state is exactly
 * `{name, description}`; `track_todolist` is an instruction about the hill
 * chart that the server leaves alone when a PUT omits it.
 *
 * The route serves a to-do list and a to-do list group alike, and since #544
 * both are the one flat `Todolist` shape — BC3's
 * `todolists/groups/{index,show}.json.jbuilder` render
 * `todolists/_todolist.json.jbuilder`, so a group reports `"type": "Todolist"`
 * and carries `description`/`description_attachments` like any list. Nothing
 * here branches on the variant; where it matters at all, discrimination is
 * structural (`groups_url` for a Todoset parent, `group_position_url` for a
 * Todolist parent), never the `type` string.
 *
 * Both methods compose the public `get` and `replace` methods, so hooks
 * observe the two wire operations (`GetTodolistOrGroup` then
 * `UpdateTodolistOrGroup`), not a synthetic composite.
 */
export class TodolistsService extends GeneratedTodolistsService {
  /**
   * Sets the given fields on a todolist and preserves everything else: GETs
   * the current todolist, overlays the explicitly-set request fields, and PUTs
   * the full representation back. An omitted (`undefined`) field is untouched,
   * guaranteed; an explicitly-passed `""` clears the description.
   *
   * Not atomic: there is no conditional-update signal on this endpoint, so a
   * concurrent write between the GET and PUT is overwritten — last write wins
   * for the whole representation. The window is one round-trip. Use `replace`
   * to overwrite deliberately.
   *
   * @param id - The todolist ID
   * @param req - Fields to set; omitted fields are preserved
   * @param requestOptions - Per-call request options (SPEC §13), passed to every generated call this makes
   * @returns The updated Todolist
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * // Rename without erasing the description.
   * await client.todolists.update(123, { name: "Hardware" });
   * ```
   */
  async update(id: number, req: UpdateTodolistRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    // The call's one frozen snapshot, used by every read and write it makes.
    requestOptions = snapshotRequestOptions(requestOptions);
    const fields = await this.currentFields(id, requestOptions);
    if (req.name !== undefined) fields.name = req.name;
    if (req.description !== undefined) fields.description = req.description;
    if (req.trackTodolist !== undefined) fields.trackTodolist = req.trackTodolist;
    return this.putFields(id, fields, requestOptions);
  }

  /**
   * Applies a read-modify-write callback to a todolist: GETs the current
   * todolist, hands the callback its full writable representation, and PUTs
   * the whole thing back. Clearing the description means setting it empty
   * (`""`) — an untouched field keeps its current value. If the callback
   * throws (or rejects), the edit aborts and nothing is written.
   *
   * Not atomic: there is no conditional-update signal on this endpoint, so a
   * concurrent write between the GET and PUT is overwritten — last write wins
   * for the whole representation. The window is one round-trip. Use `replace`
   * to overwrite deliberately.
   *
   * @param id - The todolist ID
   * @param fn - Callback that mutates the todolist's writable fields in place
   * @param requestOptions - Per-call request options (SPEC §13), passed to every generated call this makes
   * @returns The updated Todolist
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todolists.edit(123, (t) => {
   *   t.name = `🚨 ${t.name}`;
   *   t.description = ""; // clearing = setting empty on a full object
   * });
   * ```
   */
  async edit(
    id: number,
    fn: (t: TodolistFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<Todolist> {
    // The call's one frozen snapshot, used by every read and write it makes.
    requestOptions = snapshotRequestOptions(requestOptions);
    const fields = await this.currentFields(id, requestOptions);
    await fn(fields);
    return this.putFields(id, fields, requestOptions);
  }

  /** Fetches the todolist and derives its full writable state. */
  private async currentFields(id: number, requestOptions?: RequestOptions): Promise<TodolistFields> {
    const current = requireTodolistObject(await this.get(id, undefined, mergeReadOptions(requestOptions)), "GetTodolistOrGroup");
    return {
      name: writableString(current, "name", { nonEmpty: true }),
      description: writableString(current, "description"),
    };
  }

  /**
   * PUTs the full writable state via `replace`. Name and description are always sent:
   * description included when empty, because on a full-replace endpoint `""`
   * is how a clear is expressed — never JSON null (SPEC §18 body compaction),
   * and never by omission, which would leave the field to the server's own
   * clear-by-default and read as an accident rather than an intent.
   * `trackTodolist` goes out only when the caller set it; null reads as unset,
   * since the server would take it as `false`.
   */
  private async putFields(id: number, f: TodolistFields, requestOptions?: RequestOptions): Promise<Todolist> {
    // The caller's side of the origin rule. `currentFields` already rejected an
    // empty name coming off the wire, so by here an empty one can only have been
    // supplied by the caller — genuine misuse, since BC3 presence-validates the
    // attribute and a full write has no state that clears it. Guarding in the
    // composite rather than leaning on the generated `replace()` also aligns
    // this path with the other five SDKs; `replace()` keeps its own
    // `Errors.validation` for direct callers, where the name really is theirs.
    const name = callerString(f, "name");
    const description = callerString(f, "description");
    if (name === "") {
      throw Errors.usage(
        "todolist name must not be empty",
        "BC3 presence-validates the name, so a full write cannot clear it. Pass a non-empty " +
          "name, or use replace() if you mean to write the record verbatim."
      );
    }
    // The PUT answers with the written record, which is handed straight back to
    // the caller as a `Todolist`; check its shape too rather than let an array
    // or a scalar out under that type.
    return requireTodolistObject(
      await this.replace(id, { name, description, trackTodolist: f.trackTodolist ?? undefined }, requestOptions),
      "UpdateTodolistOrGroup"
    );
  }
}
