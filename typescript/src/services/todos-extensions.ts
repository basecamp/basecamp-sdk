import { TodosService as GeneratedTodosService } from "../generated/services/todos.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { ReplaceTodoRequest, Todo } from "../generated/services/todos.js";
import type { components } from "../generated/schema.js";
import { editReadOptions, recordAssignments, seedPersonIds, setMembers } from "./edit-fields.js";

/**
 * Request parameters for update. Every field is optional: a field you leave
 * out is not sent, and Basecamp keeps it as it is. `""` or `[]` clears.
 */
export interface UpdateTodoRequest {
  /** Text content */
  content?: string;
  /** Rich text description (HTML). `""` clears it. */
  description?: string;
  /** Person IDs to assign to. `[]` clears them. */
  assigneeIds?: number[];
  /** Person IDs to notify on completion. `[]` clears them. */
  completionSubscriberIds?: number[];
  /** Whether to send notifications to relevant people. Sent only when true. */
  notify?: boolean;
  /** Due date (YYYY-MM-DD). `""` clears it, and the start date with it. */
  dueOn?: string;
  /** Start date (YYYY-MM-DD). `""` clears it. */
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
 * A todo's writable fields, handed to the `edit` callback and seeded from the
 * read. Only the fields the callback assigns are sent; Basecamp keeps the
 * rest. Clearing a field means assigning it empty (`""` for strings and dates,
 * `[]` for ID lists). A field is sent when the callback assigns it
 * (`t.assigneeIds = [...t.assigneeIds, 7]`) or changes it in place
 * (`t.assigneeIds.push(7)`). `notify` is a directive, not a
 * field: assigned alone it sends nothing.
 */
export interface TodoFields {
  /** Text content (the server rejects an empty one). */
  content: string;
  /** Rich text description (HTML). Assign `""` to clear. */
  description: string;
  /** Complete list of assigned person IDs. Assign `[]` to clear. */
  assigneeIds: number[];
  /** Complete list of person IDs notified on completion. Assign `[]` to clear. */
  completionSubscriberIds: number[];
  /** Due date (YYYY-MM-DD). Assign `""` to clear; the start date goes with it. */
  dueOn: string;
  /** Start date (YYYY-MM-DD). Assign `""` to clear. */
  startsOn: string;
  /**
   * Send directive, not todo state: never populated from the current todo
   * and sent only when true, asking the server to notify assignees about this
   * write. In `edit` it rides along only when a field was assigned too.
   */
  notify: boolean;
  /**
   * Write-only, like `notify`: never populated from the current todo, and
   * sent only when assigned, so leaving it unset keeps the current schedule.
   * A schedule whose `frequency` is `""` stops the to-do repeating.
   */
  repetitionScheduleAttributes?: TodoRepetitionScheduleAttributes;
}

/** The members `update` and `edit` may send, as the replace request names them. */
const MEMBERS = [
  "content",
  "description",
  "assigneeIds",
  "completionSubscriberIds",
  "dueOn",
  "startsOn",
  "notify",
  "repetitionScheduleAttributes",
] as const;

/** The members whose assignment makes `edit` write: every member but the `notify` directive. */
const FIELDS = MEMBERS.filter((key) => key !== "notify");

/**
 * TodosService with `update` and `edit` on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field a to-do update leaves out (bc3#15113), so both
 * send only what the caller set, through the replace operation: hooks observe
 * `ReplaceTodo` (after `GetTodo`, for `edit`). Basecamp settles the dates
 * itself: a start date fills an empty due date, and clearing the due date
 * clears the start date. `replace` is the write of the whole writable state.
 */
export class TodosService extends GeneratedTodosService {
  /**
   * Sets the given fields on a todo in one PUT. A field you leave out is not
   * sent, and Basecamp keeps it; `""` or `[]` clears. A repeating to-do keeps
   * its schedule unless `repetitionScheduleAttributes` is set. A request that
   * sets nothing is sent as it is, an empty body.
   *
   * @param todoId - The todo ID
   * @param req - Fields to set; fields left out are kept
   * @param requestOptions - Per-call request options (SPEC §13)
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
    return this.replacePartial(todoId, wireRequest(req), snapshotRequestOptions(requestOptions));
  }

  /**
   * Edits a todo through a callback: GETs the todo, hands the callback its
   * writable fields seeded from the read, and PUTs only the fields the
   * callback assigned or changed in place. Assigning the value the read returned still sends it.
   * A callback that assigns no field (`notify` alone is not one) sends no
   * PUT, and `edit` returns the todo it read. If the callback throws (or rejects), nothing is written.
   *
   * @param todoId - The todo ID
   * @param fn - Callback that assigns the fields to change
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read and the write
   * @returns The updated Todo, or the todo as read when nothing was assigned
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.edit(123, (t) => {
   *   t.content = `🚨 ${t.content}`;
   *   t.dueOn = ""; // clears the due date (and the start date)
   * });
   * ```
   */
  async edit(
    todoId: number,
    fn: (t: TodoFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<Todo> {
    // The call's one frozen snapshot, used by the read and the write.
    requestOptions = snapshotRequestOptions(requestOptions);
    const current = await this.get(todoId, editReadOptions(requestOptions));
    const fields: TodoFields = {
      content: current.content ?? "",
      description: current.description ?? "",
      assigneeIds: seedPersonIds(current.assignees),
      completionSubscriberIds: seedPersonIds(current.completion_subscribers),
      dueOn: current.due_on ?? "",
      startsOn: current.starts_on ?? "",
      notify: false,
    };
    const { view, edited } = recordAssignments(fields);
    await fn(view);
    const assigned = edited();
    if (!FIELDS.some((key) => assigned.has(key))) return current;
    return this.replacePartial(todoId, wireRequest(setMembers(fields, MEMBERS, assigned)), requestOptions);
  }
}

/**
 * The members to send: each one set, but `notify` only when true, and a
 * schedule without its null members.
 */
function wireRequest(req: Partial<ReplaceTodoRequest>): Partial<ReplaceTodoRequest> {
  const out = setMembers(req, MEMBERS);
  if (out.notify !== true) delete out.notify;
  if (out.repetitionScheduleAttributes) {
    out.repetitionScheduleAttributes = scheduleAttributes(out.repetitionScheduleAttributes);
  }
  return out;
}

/**
 * The schedule as sent: a null member is left out, here and in the schedule,
 * since a composite never puts null on the wire (SPEC.md §18). A `""`
 * frequency (stop repeating) goes out as is.
 */
function scheduleAttributes(value: TodoRepetitionScheduleAttributes): TodoRepetitionScheduleAttributes {
  const drop = <T extends object>(o: T): T =>
    Object.fromEntries(Object.entries(o).filter(([, v]) => v !== null)) as T;
  const attrs = drop(value);
  if (attrs.schedule != null) attrs.schedule = drop(attrs.schedule);
  return attrs;
}
