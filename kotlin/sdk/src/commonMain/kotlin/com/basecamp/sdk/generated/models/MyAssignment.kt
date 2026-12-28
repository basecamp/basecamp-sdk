package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * MyAssignment entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyAssignment(
    val id: Long,
    /** The assignment's web address, to open in Basecamp or a browser. */
    @SerialName("app_url") val appUrl: String,
    /** The assignment's title, as plain text. A to-do's is cut to 100 characters. */
    val content: String,
    val bucket: MyAssignmentBucket,
    val completed: Boolean,
    /**
     * `todo`, `card` or `step`, in lower case: not the `type` a `Recording` has,
     * such as `Todo` or `Kanban::Card`.
     */
    val type: String,
    val assignees: List<MyAssignmentAssignee>,
    @SerialName("comments_count") val commentsCount: Int,
    @SerialName("has_description") val hasDescription: Boolean,
    val parent: MyAssignmentParent,
    /**
     * The steps on this to-do or card that are part of the same list, such as the
     * ones assigned to you. Not every step it has. A card can be listed only
     * because a step on it is yours, so check `assignees` before calling the card
     * itself yours.
     */
    val children: List<MyAssignment>,
    @SerialName("starts_on") val startsOn: CalendarDate? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    /** Present on priority items */
    @SerialName("priority_recording_id") val priorityRecordingId: Long? = null
)
