package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The external service a cloud file points at, embedded in every cloud file
 * response so clients can render the service's name, supporting text, and
 * example URL without shipping a hard-coded catalogue. Serialized by
 * CloudFile::Service#as_json.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CloudFileService(
    val name: String,
    /** A representative URL for the service, suitable as an input placeholder. */
    @SerialName("example_url") val exampleUrl: String,
    /**
     * Short identifier for the external service — "dropbox", "google_doc",
     * "figma", "other", … Derived from the CloudFile::Service subclass name, so it
     * is always present. `other` accepts any well-formed HTTPS URL.
     */
    val code: String,
    /**
     * Regular expressions the cloud file's `url` is validated against. Sending a
     * `url` that matches none of the selected service's patterns is a 422.
     */
    @SerialName("valid_patterns") val validPatterns: List<String>,
    /**
     * Human-readable hint ("a file or folder on Dropbox"). Absent for services
     * that declare none — CloudFile::Service::Services::Other, for one.
     */
    @SerialName("supporting_text") val supportingText: String? = null
)
