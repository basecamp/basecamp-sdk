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
 * Whether a person's notifications are on, and if not, why. Values from bc3
 * app/models/user/notifications_setting.rb (`#state`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `NotificationSettingsState("x")` (Kotlin) or `NotificationSettingsState.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = NotificationSettingsState.Serializer::class)
class NotificationSettingsState private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is NotificationSettingsState && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "on" */
        @JvmField
        val ON: NotificationSettingsState = NotificationSettingsState("on")

        /** "snoozed" */
        @JvmField
        val SNOOZED: NotificationSettingsState = NotificationSettingsState("snoozed")

        /** "off_by_choice" */
        @JvmField
        val OFF_BY_CHOICE: NotificationSettingsState = NotificationSettingsState("off_by_choice")

        /** "off_by_schedule" */
        @JvmField
        val OFF_BY_SCHEDULE: NotificationSettingsState = NotificationSettingsState("off_by_schedule")

        /** "off_de_facto" */
        @JvmField
        val OFF_DE_FACTO: NotificationSettingsState = NotificationSettingsState("off_de_facto")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<NotificationSettingsState> = listOf(
            ON,
            SNOOZED,
            OFF_BY_CHOICE,
            OFF_BY_SCHEDULE,
            OFF_DE_FACTO
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): NotificationSettingsState = entries.firstOrNull { it.value == value } ?: NotificationSettingsState(value)

        /** Kotlin spelling of [of]: `NotificationSettingsState("x")`. */
        operator fun invoke(value: String): NotificationSettingsState = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<NotificationSettingsState> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.NotificationSettingsState", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: NotificationSettingsState) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): NotificationSettingsState = of(decoder.decodeString())
    }
}
