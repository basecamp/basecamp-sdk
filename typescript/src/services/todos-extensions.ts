import { TodosService as GeneratedTodosService } from "../generated/services/todos.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { Todo } from "../generated/services/todos.js";
import type { components } from "../generated/schema.js";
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
  /**
   * How the to-do repeats. Sent only when set, so leaving it out keeps the
   * current schedule. A schedule whose `frequency` is `""` stops the to-do
   * repeating.
   */
  repetitionScheduleAttributes?: TodoRepetitionScheduleAttributes;
}

/** How a to-do repeats, as written. */
export type TodoRepetitionScheduleAttributes = components["schemas"]["TodoRepetitionScheduleAttributes"];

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
  /**
   * Write-only, like `notify`: never populated from the current todo, and
   * sent only when set, so leaving it unset keeps the current schedule. A
   * schedule whose `frequency` is `""` stops the to-do repeating.
   */
  repetitionScheduleAttributes?: TodoRepetitionScheduleAttributes;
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
   * A repeating to-do keeps its schedule unless `repetitionScheduleAttributes`
   * is set: the schedule is never sent back, and Basecamp keeps one a PUT
   * doesn't mention.
   *
   * Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn` clears
   * `startsOn` too, and a `startsOn` on a to-do with no due date becomes its
   * `dueOn` as well. Clearing both dates stops a repeating to-do.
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
    const currentDueOn = fields.dueOn;
    if (req.content !== undefined) fields.content = req.content;
    if (req.description !== undefined) fields.description = req.description;
    if (req.assigneeIds !== undefined) fields.assigneeIds = req.assigneeIds;
    if (req.completionSubscriberIds !== undefined) {
      fields.completionSubscriberIds = req.completionSubscriberIds;
    }
    if (req.dueOn !== undefined) fields.dueOn = req.dueOn;
    if (req.startsOn !== undefined) fields.startsOn = req.startsOn;
    if (req.notify !== undefined) fields.notify = req.notify;
    // null reads as unset, as nil and None do in the Ruby and Python
    // composites: a composite never sends null (SPEC.md §18), and Basecamp
    // would take it as a stop.
    if (req.repetitionScheduleAttributes != null) {
      fields.repetitionScheduleAttributes = req.repetitionScheduleAttributes;
    }
    return this.putFields(todoId, settleDates(fields, currentDueOn), requestOptions);
  }

  /**
   * Applies a read-modify-write callback to a todo: GETs the current todo,
   * hands the callback the full writable representation, and PUTs the
   * whole thing back. Clearing a field means setting it empty (`""` or
   * `[]`) — an untouched field keeps its current value. If the callback
   * throws (or rejects), the edit aborts and nothing is written.
   *
   * Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn` clears
   * `startsOn` too, and a `startsOn` on a to-do with no due date becomes its
   * `dueOn` as well. A repeating to-do keeps its schedule unless the
   * callback sets `repetitionScheduleAttributes`.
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
    const currentDueOn = fields.dueOn;
    await fn(fields);
    return this.putFields(todoId, settleDates(fields, currentDueOn), requestOptions);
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
    const dueOn = writableString(current, "due_on", opts);
    // Validated even when it is then dropped, so a malformed value still refuses the write.
    const startsOn = writableString(current, "starts_on", opts);
    return {
      content: writableString(current, "content", opts),
      description: writableString(current, "description", opts),
      assigneeIds: writableIdList(current, "assignees", opts),
      completionSubscriberIds: writableIdList(current, "completion_subscribers", opts),
      dueOn,
      // A start date with no due date is a legacy row Basecamp heals on its
      // next save by dropping the start date (bc3 `Todo`), so it reads as no
      // start date: a write that leaves it untouched sends neither date.
      startsOn: dueOn === "" ? "" : startsOn,
      notify: false,
    };
  }

  /**
   * PUTs the full writable state via `replace`: content, description, and
   * both ID lists are always sent (empties included, so clears survive);
   * dates are sent only when non-empty (the server clears an omitted date,
   * so omission is how a date is cleared); notify is sent only when true.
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
      repetitionScheduleAttributes: scheduleAttributes(f.repetitionScheduleAttributes),
    }, requestOptions);
  }
}

/**
 * The schedule as sent: a null member is left out, here and in the schedule,
 * since a composite never puts null on the wire (SPEC.md §18). A `""`
 * frequency (stop repeating) goes out as is.
 */
function scheduleAttributes(
  value: TodoRepetitionScheduleAttributes | null | undefined,
): TodoRepetitionScheduleAttributes | undefined {
  if (value == null) return undefined;
  const drop = <T extends object>(o: T): T =>
    Object.fromEntries(Object.entries(o).filter(([, v]) => v !== null)) as T;
  const attrs = drop(value);
  if (attrs.schedule != null) attrs.schedule = drop(attrs.schedule);
  return attrs;
}

/**
 * Makes the dates the PUT sends the dates Basecamp will store. A to-do with a
 * start date always has a due date: Basecamp's `Todo#starts_on=` fills a blank
 * due date with the start date, and a blank due date clears the start date.
 * So a start date left without a due date means one of two things. When the
 * to-do had a due date, the write cleared it, and the start date goes with it.
 * When it had none, the write set a start date, and the due date becomes that
 * day too.
 */
function settleDates(f: TodoFields, currentDueOn: string): TodoFields {
  if (f.dueOn === "" && f.startsOn !== "") {
    if (currentDueOn !== "") f.startsOn = "";
    else f.dueOn = f.startsOn;
  }
  return f;
}
