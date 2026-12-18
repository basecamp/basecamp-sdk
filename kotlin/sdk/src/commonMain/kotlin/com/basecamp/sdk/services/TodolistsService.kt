package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.Todolist
import com.basecamp.sdk.generated.services.UpdateTodolistBody
import com.basecamp.sdk.generated.services.UpdateTodolistOrGroupPartialBody

/**
 * A todolist's writable state, the receiver of the [TodolistsService.edit]
 * block.
 *
 * [name] and [description] start as the values the GET read, so the block can
 * inspect them. Only the fields the block assigns are sent: assigning one
 * records it, even when the value is the one already read, and a field the
 * block leaves alone stays off the wire, so Basecamp keeps it. Clearing the
 * description means assigning it `""`.
 */
class TodolistFields internal constructor(
    name: String,
    description: String,
) {
    private val assigned = mutableSetOf<String>()

    /** The list's name. Basecamp rejects an empty one. */
    var name: String = name
        set(value) { assigned += "name"; field = value }

    /** Rich text description (HTML). Assign `""` to clear. */
    var description: String = description
        set(value) { assigned += "description"; field = value }

    /**
     * Write-only: never populated from the current list, because no response
     * says whether a list is tracked. Set `true` to plot the list on the
     * project's hill chart or `false` to take it off; left null, it isn't sent
     * and nothing changes. Set with no other field, it is sent with the name
     * the edit read, since Basecamp refuses it alone. That writes the read
     * name back, so a rename made elsewhere after the read is reverted. To
     * change tracking without touching the name, use
     * `hillCharts.updateSettings(todosetId, UpdateHillChartSettingsBody(tracked = …))`
     * (or `untracked`).
     */
    var trackTodolist: Boolean? = null

    /** The body of what the block assigned: an unassigned field is null, so it stays off the wire. */
    internal fun assignedBody(): UpdateTodolistOrGroupPartialBody = UpdateTodolistOrGroupPartialBody(
        // The one place edit sends a field the block did not assign: Basecamp
        // refuses a body that carries track_todolist alone (400), so a block
        // that assigned only trackTodolist sends the name it read beside it.
        name = name.takeIf { "name" in assigned || (assigned.isEmpty() && trackTodolist != null) },
        description = description.takeIf { "description" in assigned },
        trackTodolist = trackTodolist,
    )
}

/**
 * Todolists service with [update] and [edit] on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field an update leaves out (basecamp/bc3#15113), so
 * [update] is one PUT of the fields the caller set, and [edit] is a GET and a
 * PUT of the fields its block assigned. Both send through the same wire
 * operation as `replace` (`UpdateTodolistOrGroup`), so hooks observe it, not
 * a synthetic composite. `replace` writes the whole writable state: it
 * requires a name and sends an unset description as cleared.
 *
 * The route is polymorphic: the same URI addresses a to-do list or a to-do
 * list *group*, and BC3 renders a group through the todolist partial, so a
 * group reads as a [Todolist] like any list. The structural discriminator is
 * `group_position_url` in place of `groups_url`, never the type string, which
 * is `"Todolist"` for both.
 */
class TodolistsService(client: AccountClient) :
    com.basecamp.sdk.generated.services.TodolistsService(client) {

    /**
     * Sets the given fields on a todolist in one PUT. A null field is not
     * sent, so Basecamp keeps it; an explicit `""` description clears it.
     * [UpdateTodolistBody.trackTodolist] is sent when set, `true` or `false`.
     */
    suspend fun update(
        id: Long,
        body: UpdateTodolistBody,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): Todolist = replacePartial(
        id,
        UpdateTodolistOrGroupPartialBody(
            name = body.name,
            description = body.description,
            trackTodolist = body.trackTodolist,
        ),
        requestOptions = requestOptions,
    )

    /**
     * Edits a todolist through a block: GETs the current list, runs the block
     * with its writable state ([TodolistFields]) as receiver, and PUTs only the
     * fields the block assigned. A field the block leaves alone is not sent, so
     * Basecamp keeps it; clearing the description means assigning it `""`. A
     * block that assigns nothing sends no PUT, and `edit` returns the list it
     * read. If the block throws, nothing is written.
     *
     * ```kotlin
     * account.todolists.edit(todolistId) {
     *     name = "🚨 $name"
     *     description = "" // clears the description
     * }
     * ```
     */
    suspend fun edit(id: Long, block: TodolistFields.() -> Unit): Todolist = edit(id, RequestOptions.Default, block)

    /**
     * [edit] carrying [requestOptions] to both of its calls, the GET and the
     * PUT. Options come before the block so the trailing-lambda form stays.
     */
    suspend fun edit(id: Long, requestOptions: RequestOptions, block: TodolistFields.() -> Unit): Todolist {
        val todolist = get(id, requestOptions = requestOptions.forEditRead())
        val body = TodolistFields(name = todolist.name, description = todolist.description)
            .apply(block)
            .assignedBody()
        return if (body == UpdateTodolistOrGroupPartialBody()) todolist else replacePartial(id, body, requestOptions = requestOptions)
    }
}
