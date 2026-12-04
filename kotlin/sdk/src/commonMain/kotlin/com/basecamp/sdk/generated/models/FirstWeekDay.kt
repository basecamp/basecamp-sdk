package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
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
value class FirstWeekDay(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "Sunday" */
        val SUNDAY: FirstWeekDay = FirstWeekDay("Sunday")

        /** "Monday" */
        val MONDAY: FirstWeekDay = FirstWeekDay("Monday")

        /** "Tuesday" */
        val TUESDAY: FirstWeekDay = FirstWeekDay("Tuesday")

        /** "Wednesday" */
        val WEDNESDAY: FirstWeekDay = FirstWeekDay("Wednesday")

        /** "Thursday" */
        val THURSDAY: FirstWeekDay = FirstWeekDay("Thursday")

        /** "Friday" */
        val FRIDAY: FirstWeekDay = FirstWeekDay("Friday")

        /** "Saturday" */
        val SATURDAY: FirstWeekDay = FirstWeekDay("Saturday")

        /** Every value this SDK version knows, in spec order. */
        val entries: List<FirstWeekDay> = listOf(
            SUNDAY,
            MONDAY,
            TUESDAY,
            WEDNESDAY,
            THURSDAY,
            FRIDAY,
            SATURDAY
        )
    }
}
