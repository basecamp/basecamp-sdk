package com.basecamp.sdk.generated

/**
 * The operations whose response carries a credential: a member marked
 * `x-basecamp-sensitive` with category `credential`. A body of theirs that
 * does not decode fails with a fixed message and no decoder text, since the
 * decoder quotes the values it refuses (SPEC §9, §23).
 *
 * @generated from openapi.json — do not edit directly
 */
internal val CREDENTIAL_RESPONSE_OPERATIONS: Set<String> = setOf(
    "CreateDevice",
    "CreateStreamTicket",
    "GetDevice",
)
