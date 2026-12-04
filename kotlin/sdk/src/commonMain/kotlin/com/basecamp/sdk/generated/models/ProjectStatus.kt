package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * A project's (or template's) status: BC3's bucket status. Values from bc3
 * app/models/bucket/status.rb (`enum_with_change_tracking :status`). The list
 * filter takes a narrower set (ProjectStatusFilter).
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
value class ProjectStatus(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "active" */
        val ACTIVE: ProjectStatus = ProjectStatus("active")

        /** "drafted" */
        val DRAFTED: ProjectStatus = ProjectStatus("drafted")

        /** "archived" */
        val ARCHIVED: ProjectStatus = ProjectStatus("archived")

        /** "trashed" */
        val TRASHED: ProjectStatus = ProjectStatus("trashed")

        /** "playgrounded" */
        val PLAYGROUNDED: ProjectStatus = ProjectStatus("playgrounded")

        /** "deleted" */
        val DELETED: ProjectStatus = ProjectStatus("deleted")

        /** "importing" */
        val IMPORTING: ProjectStatus = ProjectStatus("importing")

        /** Every value this SDK version knows, in spec order. */
        val entries: List<ProjectStatus> = listOf(
            ACTIVE,
            DRAFTED,
            ARCHIVED,
            TRASHED,
            PLAYGROUNDED,
            DELETED,
            IMPORTING
        )
    }
}
