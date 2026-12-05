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
 * What a project is for. Values from bc3 app/models/project/purpose.rb
 * (`enum_with_change_tracking :purpose`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `ProjectPurpose("x")` (Kotlin) or `ProjectPurpose.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = ProjectPurpose.Serializer::class)
class ProjectPurpose private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is ProjectPurpose && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "topic" */
        @JvmField
        val TOPIC: ProjectPurpose = ProjectPurpose("topic")

        /** "team" */
        @JvmField
        val TEAM: ProjectPurpose = ProjectPurpose("team")

        /** "company_hq" */
        @JvmField
        val COMPANY_HQ: ProjectPurpose = ProjectPurpose("company_hq")

        /** "guide" */
        @JvmField
        val GUIDE: ProjectPurpose = ProjectPurpose("guide")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<ProjectPurpose> = listOf(
            TOPIC,
            TEAM,
            COMPANY_HQ,
            GUIDE
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): ProjectPurpose = entries.firstOrNull { it.value == value } ?: ProjectPurpose(value)

        /** Kotlin spelling of [of]: `ProjectPurpose("x")`. */
        operator fun invoke(value: String): ProjectPurpose = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<ProjectPurpose> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.ProjectPurpose", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: ProjectPurpose) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): ProjectPurpose = of(decoder.decodeString())
    }
}
