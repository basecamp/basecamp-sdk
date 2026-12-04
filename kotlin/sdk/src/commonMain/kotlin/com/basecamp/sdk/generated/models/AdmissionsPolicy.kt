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
 * Who may join a project without an invitation. Values from bc3
 * app/models/project/admissible.rb (`enum :admissions`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `AdmissionsPolicy("x")` (Kotlin) or `AdmissionsPolicy.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = AdmissionsPolicy.Serializer::class)
class AdmissionsPolicy private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is AdmissionsPolicy && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "invite" */
        @JvmField
        val INVITE: AdmissionsPolicy = AdmissionsPolicy("invite")

        /** "employee" */
        @JvmField
        val EMPLOYEE: AdmissionsPolicy = AdmissionsPolicy("employee")

        /** "team" */
        @JvmField
        val TEAM: AdmissionsPolicy = AdmissionsPolicy("team")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<AdmissionsPolicy> = listOf(
            INVITE,
            EMPLOYEE,
            TEAM
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): AdmissionsPolicy = entries.firstOrNull { it.value == value } ?: AdmissionsPolicy(value)

        /** Kotlin spelling of [of]: `AdmissionsPolicy("x")`. */
        operator fun invoke(value: String): AdmissionsPolicy = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<AdmissionsPolicy> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.AdmissionsPolicy", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: AdmissionsPolicy) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): AdmissionsPolicy = of(decoder.decodeString())
    }
}
