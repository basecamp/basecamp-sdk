package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmField
import kotlin.jvm.JvmStatic
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/**
 * A project's (or template's) status: BC3's bucket status. Values from bc3
 * app/models/bucket/status.rb (`enum_with_change_tracking :status`). The list
 * filter takes a narrower set (ProjectStatusFilter).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `ProjectStatus("x")` (Kotlin) or `ProjectStatus.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = ProjectStatus.Serializer::class)
class ProjectStatus private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is ProjectStatus && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "active" */
        @JvmField
        val ACTIVE: ProjectStatus = ProjectStatus("active")

        /** "drafted" */
        @JvmField
        val DRAFTED: ProjectStatus = ProjectStatus("drafted")

        /** "archived" */
        @JvmField
        val ARCHIVED: ProjectStatus = ProjectStatus("archived")

        /** "trashed" */
        @JvmField
        val TRASHED: ProjectStatus = ProjectStatus("trashed")

        /** "playgrounded" */
        @JvmField
        val PLAYGROUNDED: ProjectStatus = ProjectStatus("playgrounded")

        /** "deleted" */
        @JvmField
        val DELETED: ProjectStatus = ProjectStatus("deleted")

        /** "importing" */
        @JvmField
        val IMPORTING: ProjectStatus = ProjectStatus("importing")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<ProjectStatus> = listOf(
            ACTIVE,
            DRAFTED,
            ARCHIVED,
            TRASHED,
            PLAYGROUNDED,
            DELETED,
            IMPORTING
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): ProjectStatus = entries.firstOrNull { it.value == value } ?: ProjectStatus(value)

        /** Kotlin spelling of [of]: `ProjectStatus("x")`. */
        operator fun invoke(value: String): ProjectStatus = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<ProjectStatus> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.ProjectStatus", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: ProjectStatus) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): ProjectStatus = of(decoder.decodeString())
    }
}
