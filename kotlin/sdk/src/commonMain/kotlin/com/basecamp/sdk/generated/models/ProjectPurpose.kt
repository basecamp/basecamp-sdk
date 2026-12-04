package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * What a project is for. Values from bc3 app/models/project/purpose.rb
 * (`enum_with_change_tracking :purpose`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. Construct one from any string to send a value the
 * SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class ProjectPurpose(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "topic" */
        val TOPIC: ProjectPurpose = ProjectPurpose("topic")

        /** "team" */
        val TEAM: ProjectPurpose = ProjectPurpose("team")

        /** "company_hq" */
        val COMPANY_HQ: ProjectPurpose = ProjectPurpose("company_hq")

        /** "guide" */
        val GUIDE: ProjectPurpose = ProjectPurpose("guide")

        /** Every value this SDK version knows, in spec order. */
        val entries: List<ProjectPurpose> = listOf(
            TOPIC,
            TEAM,
            COMPANY_HQ,
            GUIDE
        )
    }
}
