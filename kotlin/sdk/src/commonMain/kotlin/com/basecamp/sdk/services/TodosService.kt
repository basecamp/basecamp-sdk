package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.Todo
import com.basecamp.sdk.generated.services.ReplaceTodoPartialBody
import com.basecamp.sdk.generated.services.UpdateTodoBody
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject

/**
 * A todo's writable state, the receiver of the [TodosService.edit] block.
 *
 * Every field starts as the value the GET read, so the block can inspect it.
 * Only the fields the block assigns are sent: assigning one records it, even
 * when the value is the one already read, and a field the block leaves alone
 * stays off the wire, so Basecamp keeps it. Clearing a field means assigning
 * it empty (`""` for strings and dates, `emptyList()` for ID lists).
 *
 * An ID list changed in place, through a cast to `MutableList` or from Java,
 * is sent too: each list is compared with a copy of its seed taken before the
 * block, as SPEC §18 has `edit` send what the block assigned **or changed**.
 */
class TodoFields internal constructor(
    content: String,
    description: String,
    assigneeIds: List<Long>,
    completionSubscriberIds: List<Long>,
    dueOn: String,
    startsOn: String,
) {
    private val assigned = mutableSetOf<String>()

    // Copies of the seeded lists, so a change made in place is found.
    private val seedAssigneeIds = assigneeIds.toList()
    private val seedCompletionSubscriberIds = completionSubscriberIds.toList()

    /** Text content. Basecamp rejects an empty one. */
    var content: String = content
        set(value) { assigned += "content"; field = value }

    /** Rich text description (HTML). Assign `""` to clear. */
    var description: String = description
        set(value) { assigned += "description"; field = value }

    /** Complete list of assigned person IDs. Assign `emptyList()` to clear. */
    var assigneeIds: List<Long> = assigneeIds.toMutableList()
        set(value) { assigned += "assignee_ids"; field = value }

    /** Complete list of person IDs notified on completion. Assign `emptyList()` to clear. */
    var completionSubscriberIds: List<Long> = completionSubscriberIds.toMutableList()
        set(value) { assigned += "completion_subscriber_ids"; field = value }

    /**
     * Due date (YYYY-MM-DD). Assign `""` to clear; Basecamp then clears the
     * start date too.
     */
    var dueOn: String = dueOn
        set(value) { assigned += "due_on"; field = value }

    /**
     * Start date (YYYY-MM-DD). Assign `""` to clear. Basecamp fills an empty
     * due date with a start date it is given.
     */
    var startsOn: String = startsOn
        set(value) { assigned += "starts_on"; field = value }

    /**
     * Send directive, not todo state: never populated from the current
     * todo and sent only when true, asking the server to notify assignees
     * about this write. It rides along with a field the block assigned: a
     * block that sets only this sends nothing.
     */
    var notify: Boolean = false

    /**
     * How the to-do repeats, as written (`repetition_schedule_attributes`:
     * a `schedule` object of `frequency`, `days`, `week_instance`,
     * `week_interval` and `month_interval`, plus `repeats_until`).
     * Write-only, like [notify]: never populated from the current todo, and
     * sent only when set, so leaving it null keeps the current schedule. A
     * schedule whose `frequency` is `""` (`{"schedule":{"frequency":""}}`)
     * stops the to-do repeating. One with no `schedule.frequency`, once its
     * nulls are dropped, is not sent: it would stop the to-do repeating too.
     */
    var repetitionScheduleAttributes: JsonObject? = null

    /** The body of what the block assigned: an unassigned field is null, so it stays off the wire. */
    internal fun assignedBody(): ReplaceTodoPartialBody = ReplaceTodoPartialBody(
        content = content.takeIf { "content" in assigned },
        description = description.takeIf { "description" in assigned },
        assigneeIds = assigneeIds.takeIf { "assignee_ids" in assigned || it != seedAssigneeIds },
        completionSubscriberIds = completionSubscriberIds.takeIf {
            "completion_subscriber_ids" in assigned || it != seedCompletionSubscriberIds
        },
        dueOn = dueOn.takeIf { "due_on" in assigned },
        startsOn = startsOn.takeIf { "starts_on" in assigned },
        notify = if (notify) true else null,
        repetitionScheduleAttributes = repetitionScheduleAttributes?.let(::sendableSchedule),
    )
}

/**
 * Todos service with [update] and [edit] on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field an update leaves out (basecamp/bc3#15113), so
 * [update] is one PUT of the fields the caller set, and [edit] is a GET and a
 * PUT of the fields its block assigned. Both send through the same wire
 * operation as `replace` (`ReplaceTodo`), so hooks observe it, not a
 * synthetic composite. `replace` writes the whole writable state: it sends
 * every field the caller leaves unset as cleared.
 */
class TodosService(client: AccountClient) :
    com.basecamp.sdk.generated.services.TodosService(client) {

    /**
     * Sets the given fields on a todo in one PUT. A null field is not sent,
     * so Basecamp keeps it; an explicit empty value (`""`, `emptyList()`)
     * clears. [UpdateTodoBody.notify] is sent only when true.
     *
     * Basecamp settles the dates: clearing `dueOn` clears `startsOn` too, and
     * a `startsOn` on a to-do with no due date becomes its `dueOn` as well.
     * A repeating to-do keeps its schedule unless
     * [UpdateTodoBody.repetitionScheduleAttributes] is set; a schedule whose
     * `frequency` is `""` stops the to-do repeating. One with no
     * `schedule.frequency`, once its nulls are dropped, is not sent.
     */
    suspend fun update(
        todoId: Long,
        body: UpdateTodoBody,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): Todo = replacePartial(
        todoId,
        ReplaceTodoPartialBody(
            content = body.content,
            description = body.description,
            assigneeIds = body.assigneeIds,
            completionSubscriberIds = body.completionSubscriberIds,
            notify = if (body.notify == true) true else null,
            dueOn = body.dueOn,
            startsOn = body.startsOn,
            repetitionScheduleAttributes = body.repetitionScheduleAttributes?.let(::sendableSchedule),
        ),
        requestOptions = requestOptions,
    )

    /**
     * Edits a todo through a block: GETs the current todo, runs the block
     * with its writable state ([TodoFields]) as receiver, and PUTs only the
     * fields the block assigned. A field the block leaves alone is not sent,
     * so Basecamp keeps it; clearing one means assigning it empty (`""` /
     * `emptyList()`). A block that assigns nothing sends no PUT, and `edit`
     * returns the todo it read. If the block throws, nothing is written.
     *
     * ```kotlin
     * account.todos.edit(todoId) {
     *     content = "🚨 $content"
     *     dueOn = "" // clears the due date (and Basecamp clears the start date)
     * }
     * ```
     */
    suspend fun edit(todoId: Long, block: TodoFields.() -> Unit): Todo = edit(todoId, RequestOptions.Default, block)

    /**
     * [edit] carrying [requestOptions] to both of its calls, the GET and the
     * PUT. Options come before the block so the trailing-lambda form stays:
     * `edit(todoId, options) { … }`.
     */
    suspend fun edit(todoId: Long, requestOptions: RequestOptions, block: TodoFields.() -> Unit): Todo {
        val todo = get(todoId, requestOptions = requestOptions.forEditRead())
        val body = fieldsFromTodo(todo).apply(block).assignedBody()
        // notify is a directive, not stored state: it rides along with a
        // stored field and never by itself decides that edit writes.
        return if (body.copy(notify = null) == ReplaceTodoPartialBody()) {
            todo
        } else {
            replacePartial(todoId, body, requestOptions = requestOptions)
        }
    }

    private fun fieldsFromTodo(todo: Todo): TodoFields = TodoFields(
        content = todo.content,
        description = todo.description ?: "",
        assigneeIds = todo.assignees.orEmpty().map { it.id },
        completionSubscriberIds = todo.completionSubscribers.orEmpty().map { it.id },
        // A CalendarDate renders as the YYYY-MM-DD it was read from.
        dueOn = todo.dueOn?.toString() ?: "",
        // A start date with no due date is a legacy row Basecamp heals on its
        // next save by dropping the start date (bc3 `Todo`), so it reads as no
        // start date.
        startsOn = if (todo.dueOn == null) "" else todo.startsOn?.toString() ?: "",
    )
}

/**
 * The schedule as sent: a null member is left out, here and in the schedule,
 * since a composite never puts null on the wire (SPEC.md §18). A `""`
 * frequency (stop repeating) goes out as is.
 *
 * A schedule left with no `schedule.frequency` is not sent at all, as if
 * unset. Basecamp replaces the schedule whenever the key is present, so
 * `{"repetition_schedule_attributes":{}}` would stop the to-do repeating, a
 * stop nobody asked for. Swift can't build that body, since its schedule and
 * frequency are required members, and the spec requires both too.
 */
private fun sendableSchedule(attrs: JsonObject): JsonObject? {
    val sent = JsonObject(
        attrs.filterValues { it != JsonNull }.mapValues { (key, value) ->
            if (key == "schedule" && value is JsonObject) JsonObject(value.filterValues { it != JsonNull }) else value
        },
    )
    val schedule = sent["schedule"] as? JsonObject
    return sent.takeIf { schedule?.get("frequency") != null }
}
