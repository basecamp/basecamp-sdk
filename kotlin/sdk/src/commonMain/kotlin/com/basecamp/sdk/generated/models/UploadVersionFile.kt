package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The file a version event recorded — a reduced projection, not an Upload.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UploadVersionFile(
    val filename: String,
    /**
     * Fetches THIS version's bytes. The upload's own download_url always serves the
     * latest, which is the whole point of the feature.
     */
    @SerialName("download_url") val downloadUrl: String,
    @SerialName("app_download_url") val appDownloadUrl: String,
    /**
     * True for the newest version *event*, and for exactly one element of any
     * non-empty response. The renderer computes it positionally — `event == @events.first` over a reverse-chronological list — so it is a property of
     * ordering, not of what the upload currently points at, and it cannot be
     * zero or plural.
     *
     * That distinction is the whole caveat: `current` does NOT mean "this is the
     * file the upload's own download_url serves". A metadata-only PUT swaps in a
     * recordable carrying the same blob and emits no event, so afterwards no
     * event references the upload's current recordable — and this flag still
     * marks exactly one element, the newest event. bc3 pins that case by name in
     * "exactly one version is current after a metadata-only update".
     */
    val current: Boolean,
    @SerialName("content_type") val contentType: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null
)
