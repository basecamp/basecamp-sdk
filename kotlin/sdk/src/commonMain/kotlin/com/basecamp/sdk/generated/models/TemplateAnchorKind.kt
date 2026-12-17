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
 * What a template's dates count from. start and deadline are from bc3
 * app/models/concerns/anchored.rb (`enum :anchor_kind`). moving is read
 * only: a template reads it while a change of kind is moving its dates
 * (app/views/api/templates/_template.jbuilder), and Basecamp refuses it
 * when sent.
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `TemplateAnchorKind("x")` (Kotlin) or `TemplateAnchorKind.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = TemplateAnchorKind.Serializer::class)
class TemplateAnchorKind private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is TemplateAnchorKind && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "start" */
        @JvmField
        val START: TemplateAnchorKind = TemplateAnchorKind("start")

        /** "deadline" */
        @JvmField
        val DEADLINE: TemplateAnchorKind = TemplateAnchorKind("deadline")

        /** "moving" */
        @JvmField
        val MOVING: TemplateAnchorKind = TemplateAnchorKind("moving")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<TemplateAnchorKind> = listOf(
            START,
            DEADLINE,
            MOVING
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): TemplateAnchorKind = entries.firstOrNull { it.value == value } ?: TemplateAnchorKind(value)

        /** Kotlin spelling of [of]: `TemplateAnchorKind("x")`. */
        operator fun invoke(value: String): TemplateAnchorKind = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<TemplateAnchorKind> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.TemplateAnchorKind", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: TemplateAnchorKind) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): TemplateAnchorKind = of(decoder.decodeString())
    }
}
