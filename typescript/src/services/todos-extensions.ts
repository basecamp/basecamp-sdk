import { TodosService as GeneratedTodosService } from "../generated/services/todos.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { Todo } from "../generated/services/todos.js";
import { mergeReadOptions, requireRecord, writableIdList, writableString } from "./merge-safe.js";

/** The deliberate-overwrite escape hatch named in this composite's error hints. */
const ESCAPE = "replace()";

/**
 * Request parameters for update. Every field is optional: an omitted field
 * is left untouched on the todo, guaranteed. An explicitly-passed empty
 * array is a set (clears the list).
 */
export interface UpdateTodoRequest {
  /** Text content */
  content?: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
  /** Person IDs to notify on completion */
  completionSubscriberIds?: number[];
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Start date (YYYY-MM-DD) */
  startsOn?: string;
}

/**
 * A todo's full writable state, handed to the `edit` callback. The whole
 * object is PUT back to the server, so clearing a field means setting it
 * empty (`""` for strings and dates, `[]` for ID lists) — there is no
 * third state.
 */
export interface TodoFields {
  /** Text content (required; the server rejects an empty one). */
  content: string;
  /** Rich text description (HTML). Set `""` to clear. */
  description: string;
  /** Complete list of assigned person IDs. Set `[]` to clear. */
  assigneeIds: number[];
  /** Complete list of person IDs notified on completion. Set `[]` to clear. */
  completionSubscriberIds: number[];
  /** Due date (YYYY-MM-DD). Set `""` to clear. */
  dueOn: string;
  /** Start date (YYYY-MM-DD). Set `""` to clear. */
  startsOn: string;
  /**
   * Send directive, not todo state: never populated from the current todo
   * and sent only when true, asking the server to notify assignees about
   * this write.
   */
  notify: boolean;
}

/**
 * TodosService with merge-safe `update` and read-modify-write `edit` on
 * top of the generated surface (`get`, `replace`, ...).
 *
 * Both compose the public `get` and `replace` methods, so hooks observe
 * the two wire operations (`GetTodo` then `ReplaceTodo`), not a synthetic
 * composite.
 */
export class TodosService extends GeneratedTodosService {
  /**
   * Sets the given fields on a todo and preserves everything else: GETs
   * the current todo, overlays the explicitly-set request fields, and PUTs
   * the full representation back. An omitted (`undefined`) field is
   * untouched, guaranteed; an explicitly-passed empty array clears.
   * A repeating to-do's schedule is the exception: no field here carries
   * it, and Basecamp ends the repetition on any update until it keeps a
   * schedule the PUT doesn't mention (SPEC.md §5).
   *
   * Not atomic: there is no conditional-update signal on this endpoint, so
   * a concurrent write between the GET and PUT is overwritten — last write
   * wins for the whole representation. The window is one round-trip. Use
   * `replace` to overwrite deliberately.
   *
   * @param todoId - The todo ID
   * @param req - Fields to set; omitted fields are preserved
   * @param requestOptions - Per-call request options (SPEC §13), passed to every generated call this makes
   * @returns The updated Todo
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * // Retitle without touching description, dates, or assignees.
   * await client.todos.update(123, { content: "New title" });
   * ```
   */
  async update(todoId: number, req: UpdateTodoRequest, requestOptions?: RequestOptions): Promise<Todo> {
    // The call's one frozen snapshot, used by every read and write it makes.
    requestOptions = snapshotRequestOptions(requestOptions);
    const fields = await this.currentFields(todoId, requestOptions);
    if (req.content !== undefined) fields.content = req.content;
    if (req.description !== undefined) fields.description = req.description;
    if (req.assigneeIds !== undefined) fields.assigneeIds = req.assigneeIds;
    if (req.completionSubscriberIds !== undefined) {
      fields.completionSubscriberIds = req.completionSubscriberIds;
    }
    if (req.dueOn !== undefined) fields.dueOn = req.dueOn;
    if (req.startsOn !== undefined) fields.startsOn = req.startsOn;
    if (req.notify !== undefined) fields.notify = req.notify;
    return this.putFields(todoId, fields, requestOptions);
  }

  /**
   * Applies a read-modify-write callback to a todo: GETs the current todo,
   * hands the callback the full writable representation, and PUTs the
   * whole thing back. Clearing a field means setting it empty (`""` or
   * `[]`) — an untouched field keeps its current value. If the callback
   * throws (or rejects), the edit aborts and nothing is written.
   *
   * Not atomic: there is no conditional-update signal on this endpoint, so
   * a concurrent write between the GET and PUT is overwritten — last write
   * wins for the whole representation. The window is one round-trip. Use
   * `replace` to overwrite deliberately.
   *
   * @param todoId - The todo ID
   * @param fn - Callback that mutates the todo's writable fields in place
   * @param requestOptions - Per-call request options (SPEC §13), passed to every generated call this makes
   * @returns The updated Todo
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.edit(123, (t) => {
   *   t.content = `🚨 ${t.content}`;
   *   t.dueOn = ""; // clearing = setting empty on a full object
   * });
   * ```
   */
  async edit(
    todoId: number,
    fn: (t: TodoFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<Todo> {
    // The call's one frozen snapshot, used by every read and write it makes.
    requestOptions = snapshotRequestOptions(requestOptions);
    const fields = await this.currentFields(todoId, requestOptions);
    await fn(fields);
    return this.putFields(todoId, fields, requestOptions);
  }

  /**
   * Fetches the todo and derives its full writable state.
   *
   * Every value here is resent in the full-replace PUT, so every value is
   * validated before it is read. `?? ""` coalesces only `null` and `undefined`,
   * so it left corruption wide open: `false`, `0`, `[]`, `{}`, `42`, `true`,
   * `["x"]` and `{a:1}` were all forwarded **verbatim** and written to the
   * todo on a call that never mentioned the field — a broader surface than
   * Python's, which at least collapsed the falsey four to `""`. Nothing below
   * this rejects them: `schema.d.ts` is erased at build time, so `Todo` is a
   * compile-time claim about runtime data. See `merge-safe.ts` and #576.
   */
  private async currentFields(todoId: number, requestOptions?: RequestOptions): Promise<TodoFields> {
    const current = requireRecord(await this.get(todoId, mergeReadOptions(requestOptions)), {
      record: "Todo",
      operation: "GetTodo",
      escape: ESCAPE,
    });
    const opts = { record: "Todo", escape: ESCAPE };
    return {
      content: writableString(current, "content", opts),
      description: writableString(current, "description", opts),
      assigneeIds: writableIdList(current, "assignees", opts),
      completionSubscriberIds: writableIdList(current, "completion_subscribers", opts),
      dueOn: writableString(current, "due_on", opts),
      startsOn: writableString(current, "starts_on", opts),
      notify: false,
    };
  }

  /**
   * PUTs the full writable state via `replace`: content, description, and
   * both ID lists are always sent (empties included, so clears survive);
   * dates are sent only when non-empty (the server clears an omitted date,
   * and `""` is a format error); notify is sent only when true.
   */
  private putFields(todoId: number, f: TodoFields, requestOptions?: RequestOptions): Promise<Todo> {
    return this.replace(todoId, {
      content: f.content,
      description: f.description,
      assigneeIds: f.assigneeIds,
      completionSubscriberIds: f.completionSubscriberIds,
      dueOn: f.dueOn === "" ? undefined : f.dueOn,
      startsOn: f.startsOn === "" ? undefined : f.startsOn,
      notify: f.notify ? true : undefined,
    }, requestOptions);
  }
}
