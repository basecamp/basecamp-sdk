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
    @SerialName("app_url") val appUrl: String,
    val content: String,
    val bucket: MyAssignmentBucket,
    val completed: Boolean,
    val type: String,
    val assignees: List<MyAssignmentAssignee>,
    @SerialName("comments_count") val commentsCount: Int,
    @SerialName("has_description") val hasDescription: Boolean,
    val parent: MyAssignmentParent,
    val children: List<MyAssignment>,
    @SerialName("starts_on") val startsOn: CalendarDate? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    /** Present on priority items */
    @SerialName("priority_recording_id") val priorityRecordingId: Long? = null
)
