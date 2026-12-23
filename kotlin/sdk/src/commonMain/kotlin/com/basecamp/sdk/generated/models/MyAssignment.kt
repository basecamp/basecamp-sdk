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
    @SerialName("app_url") val appUrl: String? = null,
    val content: String? = null,
    @SerialName("starts_on") val startsOn: CalendarDate? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    val bucket: MyAssignmentBucket? = null,
    val completed: Boolean? = null,
    val type: String? = null,
    val assignees: List<MyAssignmentAssignee>? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("has_description") val hasDescription: Boolean? = null,
    /** Present on priority items */
    @SerialName("priority_recording_id") val priorityRecordingId: Long? = null,
    val parent: MyAssignmentParent? = null,
    val children: List<MyAssignment>? = null
)
