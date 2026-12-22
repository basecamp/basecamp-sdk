package com.basecamp.sdk

import kotlinx.serialization.json.JsonPrimitive

/**
 * How an update addresses an id it can clear, such as a message's category.
 *
 * The member is an `IdChange?`: null leaves the stored id unchanged, [To] sets
 * it, and [Clear] removes it.
 */
sealed class IdChange {
    /** Remove the id. Sent as `""`, never as `null` (SPEC.md section 18). */
    data object Clear : IdChange()

    /** Set it to [id]. */
    data class To(val id: Long) : IdChange()

    /** The value a request body carries: `""` for [Clear], or the id. */
    internal fun toJson(): JsonPrimitive = when (this) {
        Clear -> JsonPrimitive("")
        is To -> JsonPrimitive(id)
    }
}
