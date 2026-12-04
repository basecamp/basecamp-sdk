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
 * One of "doc", "sheet", "slide", "other". Values from bc3
 * app/models/google_document.rb (`enum :document_type`). On the way in an
 * unrecognized value is rejected up front with a field-keyed 422
 * ({"errors": {"document_type": ["is not a valid document type"]}}) rather
 * than reaching validation.
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `GoogleDocumentType("x")` (Kotlin) or `GoogleDocumentType.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = GoogleDocumentType.Serializer::class)
class GoogleDocumentType private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is GoogleDocumentType && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "doc" */
        @JvmField
        val DOC: GoogleDocumentType = GoogleDocumentType("doc")

        /** "sheet" */
        @JvmField
        val SHEET: GoogleDocumentType = GoogleDocumentType("sheet")

        /** "slide" */
        @JvmField
        val SLIDE: GoogleDocumentType = GoogleDocumentType("slide")

        /** "other" */
        @JvmField
        val OTHER: GoogleDocumentType = GoogleDocumentType("other")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<GoogleDocumentType> = listOf(
            DOC,
            SHEET,
            SLIDE,
            OTHER
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): GoogleDocumentType = entries.firstOrNull { it.value == value } ?: GoogleDocumentType(value)

        /** Kotlin spelling of [of]: `GoogleDocumentType("x")`. */
        operator fun invoke(value: String): GoogleDocumentType = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<GoogleDocumentType> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.GoogleDocumentType", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: GoogleDocumentType) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): GoogleDocumentType = of(decoder.decodeString())
    }
}
