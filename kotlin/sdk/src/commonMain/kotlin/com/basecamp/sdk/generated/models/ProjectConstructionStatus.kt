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
 * Progress of a project built from a template. Values from bc3
 * app/models/template/project_construction.rb (`enum :status`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `ProjectConstructionStatus("x")` (Kotlin) or `ProjectConstructionStatus.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = ProjectConstructionStatus.Serializer::class)
class ProjectConstructionStatus private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is ProjectConstructionStatus && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "pending" */
        @JvmField
        val PENDING: ProjectConstructionStatus = ProjectConstructionStatus("pending")

        /** "processing" */
        @JvmField
        val PROCESSING: ProjectConstructionStatus = ProjectConstructionStatus("processing")

        /** "completed" */
        @JvmField
        val COMPLETED: ProjectConstructionStatus = ProjectConstructionStatus("completed")

        /** "failed" */
        @JvmField
        val FAILED: ProjectConstructionStatus = ProjectConstructionStatus("failed")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<ProjectConstructionStatus> = listOf(
            PENDING,
            PROCESSING,
            COMPLETED,
            FAILED
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): ProjectConstructionStatus = entries.firstOrNull { it.value == value } ?: ProjectConstructionStatus(value)

        /** Kotlin spelling of [of]: `ProjectConstructionStatus("x")`. */
        operator fun invoke(value: String): ProjectConstructionStatus = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<ProjectConstructionStatus> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.ProjectConstructionStatus", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: ProjectConstructionStatus) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): ProjectConstructionStatus = of(decoder.decodeString())
    }
}
