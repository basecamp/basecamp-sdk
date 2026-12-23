package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A selectable search filter option. `key` is the value passed back as a
 * filter parameter (null represents the default "everything" option); `value`
 * is the human-readable label.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class SearchType(
    /**
     * Always present on the wire; `null` for the default "everything" option.
     * `@required` models the presence; nullability of the value is layered on in
     * the OpenAPI (smithy-build.json jsonAdd -> type: ["string", "null"]) since
     * Smithy has no native required-and-nullable.
     */
    val key: String?,
    val value: String
)
