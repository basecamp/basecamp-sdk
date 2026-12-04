package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * One of "doc", "sheet", "slide", "other". Values from bc3
 * app/models/google_document.rb (`enum :document_type`). On the way in an
 * unrecognized value is rejected up front with a field-keyed 422
 * ({"errors": {"document_type": ["is not a valid document type"]}}) rather
 * than reaching validation.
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
value class GoogleDocumentType(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "doc" */
        val DOC: GoogleDocumentType = GoogleDocumentType("doc")

        /** "sheet" */
        val SHEET: GoogleDocumentType = GoogleDocumentType("sheet")

        /** "slide" */
        val SLIDE: GoogleDocumentType = GoogleDocumentType("slide")

        /** "other" */
        val OTHER: GoogleDocumentType = GoogleDocumentType("other")

        /** Every value this SDK version knows, in spec order. */
        val entries: List<GoogleDocumentType> = listOf(
            DOC,
            SHEET,
            SLIDE,
            OTHER
        )
    }
}
