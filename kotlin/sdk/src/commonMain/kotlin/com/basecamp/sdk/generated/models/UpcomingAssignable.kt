package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * A dated to-do, card or step as the upcoming-schedule report renders it.
 *
 * Rendered by `app/views/api/schedules/calendar/_assignable.json.jbuilder`,
 * which — like the calendar entry partial — writes its own keys instead of
 * rendering `recordings/_recording`. Nothing else in the API returns this
 * shape.
 *
 * The member that bites: BC3 emits the item's text under `content`, not
 * `title`. The previous model of this report declared `title`, so the field
 * callers most wanted was permanently absent while a key that was always
 * present went unmodelled.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpcomingAssignable(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    /** The item's own Basecamp API URL. */
    val url: String,
    @SerialName("app_url") val appUrl: String,
    /**
     * The item's kind, LOWERCASE and singular: "todo", "card" or "step".
     * `short_recordable_name` demodulizes and downcases the recordable class,
     * so this does not match the CamelCase `type` other recording projections
     * carry.
     */
    val type: String,
    /**
     * The item's text — `recordable.title`. Spelled `content`, not `title`:
     * this partial names it after the Todo/Card content attribute rather than
     * the recording's title.
     */
    val content: String,
    /** Present and possibly empty, never absent. */
    val assignees: List<UpcomingSchedulePerson>,
    val bucket: UpcomingScheduleBucket,
    val parent: UpcomingAssignableParent,
    /**
     * Where to POST/PUT the item's completion.
     *
     * Only the to-do branch is an absolute URL: BC3 renders
     * `completion_bucket_todo_url` for a to-do and
     * `bucket_step_completions_path` for everything else, and a `_path` helper
     * emits no host. Resolve this against the account base rather than assuming
     * it is absolute.
     */
    @SerialName("completion_url") val completionUrl: String,
    val completed: Boolean,
    /** Whether the item repeats. */
    val repeating: Boolean,
    @SerialName("comments_count") val commentsCount: Int,
    /**
     * The item's start date, `null` unless this is a to-do that has one:
     * Kanban cards and steps both define `starts_on` as a literal nil to
     * duck-type Todo, and the partial reads it unconditionally.
     *
     * The key is in fact always present. It is modeled optional-and-nullable
     * anyway, matching the deliberate treatment of `Todo.starts_on` and
     * `Todo`/`Card.due_on` (see the fifth-g pass in
     * `scripts/enhance-openapi-go-types.sh`): the static SDKs then type it
     * `string | null | undefined`, which accepts the null this really sends and
     * also tolerates a partial payload. Nullability rides that same pass, which
     * is what keeps the Go type `types.Date` rather than a bare string.
     */
    @SerialName("starts_on") val startsOn: CalendarDate? = null,
    /**
     * The item's due date, `null` when it has none. Optional-and-nullable for
     * the same reason as starts_on.
     */
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    val completion: UpcomingAssignableCompletion? = null
)
