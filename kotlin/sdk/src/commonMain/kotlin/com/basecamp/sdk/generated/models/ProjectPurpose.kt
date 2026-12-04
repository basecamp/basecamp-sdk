package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * What a project is for. Values from bc3 app/models/project/purpose.rb
 * (`enum_with_change_tracking :purpose`).
 * Open: BC3 can add a value, and every SDK decodes one it does not know into an
 * unknown case that keeps the raw string (SPEC.md §10, Open Enums).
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
