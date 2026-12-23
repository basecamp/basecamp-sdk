@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Vault entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Vault(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val bucket: TodoBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    val position: Int? = null,
    val parent: RecordingParent? = null,
    @SerialName("documents_count") val documentsCount: Int? = null,
    @SerialName("documents_url") val documentsUrl: String? = null,
    @SerialName("uploads_count") val uploadsCount: Int? = null,
    @SerialName("uploads_url") val uploadsUrl: String? = null,
    @SerialName("vaults_count") val vaultsCount: Int? = null,
    @SerialName("vaults_url") val vaultsUrl: String? = null,
    /**
     * The folder's color label in Docs & Files: white, red, orange, yellow,
     * green, blue, aqua, purple, gray, pink or brown. Null and white both mean
     * no label (BC3 #14775).
     */
    val color: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
