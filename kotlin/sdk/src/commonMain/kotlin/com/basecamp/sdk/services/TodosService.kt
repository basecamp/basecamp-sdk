package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.Todo
import com.basecamp.sdk.generated.services.ReplaceTodoBody
import com.basecamp.sdk.generated.services.UpdateTodoBody
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject

/**
 * A todo's full writable state, the receiver of the [TodosService.edit]
 * block. The whole object is PUT back to the server, so clearing a field
 * means setting it empty (`""` for strings and dates, `emptyList()` for
 * ID lists) — there is no third state.
 */
class TodoFields internal constructor(
    /** Text content (required; the server rejects an empty one). */
    var content: String,
    /** Rich text description (HTML). Set `""` to clear. */
    var description: String,
    /** Complete list of assigned person IDs. Set `emptyList()` to clear. */
    var assigneeIds: List<Long>,
    /** Complete list of person IDs notified on completion. Set `emptyList()` to clear. */
    var completionSubscriberIds: List<Long>,
    /** Due date (YYYY-MM-DD). Set `""` to clear. */
    var dueOn: String,
    /** Start date (YYYY-MM-DD). Set `""` to clear. */
    var startsOn: String,
    /**
     * Send directive, not todo state: never populated from the current
     * todo and sent only when true, asking the server to notify assignees
     * about this write.
     */
    var notify: Boolean = false,
    /**
     * How the to-do repeats, as written (`repetition_schedule_attributes`:
     * a `schedule` object of `frequency`, `days`, `week_instance`,
     * `week_interval` and `month_interval`, plus `repeats_until`).
     * Write-only, like [notify]: never populated from the current todo, and
     * sent only when set, so leaving it null keeps the current schedule. A
     * schedule whose `frequency` is `""` (`{"schedule":{"frequency":""}}`)
     * stops the to-do repeating.
     */
    var repetitionScheduleAttributes: JsonObject? = null,
)

/**
 * Todos service with merge-safe [update] and read-modify-write [edit] on
 * top of the generated surface (`get`, `replace`, ...).
 *
 * Both compose the public `get` and `replace` methods, so hooks observe
 * the two wire operations (`GetTodo` then `ReplaceTodo`), not a synthetic
 * composite.
 *
 * Neither is atomic: there is no conditional-update signal on this
 * endpoint, so a concurrent write between the GET and PUT is overwritten —
 * last write wins for the whole representation. The window is one
 * round-trip. Use `replace` to overwrite deliberately.
 */
class TodosService(client: AccountClient) :
    com.basecamp.sdk.generated.services.TodosService(client) {

    /**
     * Sets the given fields on a todo and preserves everything else: GETs
     * the current todo, overlays the explicitly-set (non-null) body
     * fields, and PUTs the full representation back. A null field is
     * untouched, guaranteed; an explicitly-passed empty list clears.
     * A repeating to-do keeps its schedule unless
     * [UpdateTodoBody.repetitionScheduleAttributes] is set: the schedule is
     * never sent back, and Basecamp keeps one a PUT doesn't mention. A
     * schedule whose `frequency` is `""` stops the to-do repeating.
     *
     * Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn`
     * clears `startsOn` too, and a `startsOn` on a to-do with no due date
     * becomes its `dueOn` as well. Clearing both dates stops a repeating
     * to-do.
     *
     * Not atomic — see the class docs for the GET→PUT race.
     */
    suspend fun update(
        todoId: Long,
        body: UpdateTodoBody,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): Todo {
        val fields = fieldsFromTodo(get(todoId, requestOptions = requestOptions.forMergeRead()))
        val currentDueOn = fields.dueOn
        body.content?.let { fields.content = it }
        body.description?.let { fields.description = it }
        body.assigneeIds?.let { fields.assigneeIds = it }
        body.completionSubscriberIds?.let { fields.completionSubscriberIds = it }
        body.dueOn?.let { fields.dueOn = it }
        body.startsOn?.let { fields.startsOn = it }
        body.notify?.let { fields.notify = it }
        body.repetitionScheduleAttributes?.let { fields.repetitionScheduleAttributes = it }
        return putFields(todoId, settleDates(fields, currentDueOn), requestOptions)
    }

    /**
     * Applies a read-modify-write block to a todo: GETs the current todo,
     * runs the block with the full writable state ([TodoFields]) as
     * receiver, and PUTs the whole thing back. Clearing a field means
     * setting it empty (`""` / `emptyList()`) — an untouched field keeps
     * its current value. If the block throws, the edit aborts and nothing
     * is written.
     *
     * Dates follow what Basecamp stores (SPEC.md §5): clearing `dueOn`
     * clears `startsOn` too, and a `startsOn` on a to-do with no due date
     * becomes its `dueOn` as well. A repeating to-do keeps its schedule
     * unless the block sets [TodoFields.repetitionScheduleAttributes]; a
     * schedule whose `frequency` is `""` stops it repeating.
     *
     * ```kotlin
     * account.todos.edit(todoId) {
     *     content = "🚨 $content"
     *     dueOn = "" // clearing = setting empty on a full object
     * }
     * ```
     *
     * Not atomic — see the class docs for the GET→PUT race.
     */
    suspend fun edit(todoId: Long, block: TodoFields.() -> Unit): Todo = edit(todoId, RequestOptions.Default, block)

    /**
     * [edit] carrying [requestOptions] to both of its calls, the GET and the
     * PUT. Options come before the block so the trailing-lambda form stays:
     * `edit(todoId, options) { … }`.
     */
    suspend fun edit(todoId: Long, requestOptions: RequestOptions, block: TodoFields.() -> Unit): Todo {
        val fields = fieldsFromTodo(get(todoId, requestOptions = requestOptions.forMergeRead()))
        val currentDueOn = fields.dueOn
        fields.block()
        return putFields(todoId, settleDates(fields, currentDueOn), requestOptions)
    }

    private fun fieldsFromTodo(todo: Todo): TodoFields = TodoFields(
        content = todo.content,
        description = todo.description ?: "",
        assigneeIds = todo.assignees.orEmpty().map { it.id },
        completionSubscriberIds = todo.completionSubscribers.orEmpty().map { it.id },
        // A CalendarDate renders as the YYYY-MM-DD it was read from, so an
        // untouched date is resent byte-identical.
        dueOn = todo.dueOn?.toString() ?: "",
        // A start date with no due date is a legacy row Basecamp heals on its
        // next save by dropping the start date (bc3 `Todo`), so it reads as no
        // start date: a write that leaves it untouched sends neither date.
        startsOn = if (todo.dueOn == null) "" else todo.startsOn?.toString() ?: "",
    )

    /**
     * PUTs the full writable state via `replace`: content, description,
     * both ID lists and both dates are always sent, empties included, so a
     * clear is stated as `""` / `[]` rather than left to the server's
     * clearing of an omitted key; notify only when true; the repetition
     * schedule only when set. After [settleDates] a start date never travels
     * without a due date.
     */
    private suspend fun putFields(todoId: Long, fields: TodoFields, requestOptions: RequestOptions): Todo = replace(
        todoId,
        ReplaceTodoBody(
            content = fields.content,
            description = fields.description,
            assigneeIds = fields.assigneeIds,
            completionSubscriberIds = fields.completionSubscriberIds,
            dueOn = fields.dueOn,
            startsOn = fields.startsOn,
            notify = if (fields.notify) true else null,
            repetitionScheduleAttributes = fields.repetitionScheduleAttributes?.let(::withoutNulls),
        ),
        requestOptions = requestOptions,
    )

    /**
     * Makes the dates the PUT sends the dates Basecamp will store. A to-do
     * with a start date always has a due date: Basecamp's `Todo#starts_on=`
     * fills a blank due date with the start date, and a blank due date
     * clears the start date. So a start date left without a due date means
     * one of two things. When the to-do had a due date ([currentDueOn]), the
     * write cleared it, and the start date goes with it. When it had none,
     * the write set a start date, and the due date becomes that day too.
     */
    private fun settleDates(fields: TodoFields, currentDueOn: String): TodoFields {
        if (fields.dueOn.isEmpty() && fields.startsOn.isNotEmpty()) {
            if (currentDueOn.isNotEmpty()) fields.startsOn = "" else fields.dueOn = fields.startsOn
        }
        return fields
    }
}

/**
 * The schedule as sent: a null member is left out, here and in the schedule,
 * since a composite never puts null on the wire (SPEC.md §18). A `""`
 * frequency (stop repeating) goes out as is.
 */
private fun withoutNulls(attrs: JsonObject): JsonObject = JsonObject(
    attrs.filterValues { it != JsonNull }.mapValues { (key, value) ->
        if (key == "schedule" && value is JsonObject) JsonObject(value.filterValues { it != JsonNull }) else value
    },
)
