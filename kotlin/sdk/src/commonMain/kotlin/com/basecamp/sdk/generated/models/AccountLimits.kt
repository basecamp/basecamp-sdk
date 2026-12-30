package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * AccountLimits entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class AccountLimits(
    @SerialName("can_create_projects") val canCreateProjects: Boolean? = null,
    @SerialName("can_pin_projects") val canPinProjects: Boolean? = null,
    @SerialName("can_create_users") val canCreateUsers: Boolean? = null,
    @SerialName("can_upload_files") val canUploadFiles: Boolean? = null,
    /**
     * Whether the plan can archive projects and put them in the trash. When
     * false, ArchiveProject answers 403, and TrashProject deletes the project
     * permanently.
     */
    @SerialName("can_archive_and_trash_projects") val canArchiveAndTrashProjects: Boolean? = null
)
