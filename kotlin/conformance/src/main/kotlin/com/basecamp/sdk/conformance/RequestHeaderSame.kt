package com.basecamp.sdk.conformance

/**
 * Validates one `requestHeaderSame` assertion (SPEC §19), returning `null` when
 * it holds and a failure message otherwise.
 *
 * [headers] is each recorded request's values for the header named [name], in
 * arrival order. The header must be on the request at [index] (0 when the
 * assertion omits it, as the schema defaults it) and on the one at
 * [otherIndex] (both 0-based, negative counting from the end), exactly once
 * each, and [expected] says whether the two values are equal. It pins a value
 * the SDK minted, which no fixture can spell: one `Idempotency-Key` on every
 * attempt of a call, and a new one for the next call.
 */
fun checkRequestHeaderSame(
    headers: List<List<String>>,
    name: String,
    index: Int?,
    otherIndex: Int,
    expected: Boolean,
): String? {
    val first = index ?: 0
    val label = "requestHeaderSame $name[$first, $otherIndex]"
    val values = listOf(first, otherIndex).map { i ->
        val idx = resolveRequestIndex(i, headers.size)
            ?: return "$label: no request recorded at index $i (${headers.size} requests)"
        val sent = headers[idx]
        when (sent.size) {
            0 -> return "$label: header not sent on request $idx"
            1 -> sent.single()
            else -> return "$label: sent ${sent.size} times on request $idx, but must appear once"
        }
    }
    val same = values[0] == values[1]
    return when {
        same == expected -> null
        expected -> "$label: expected the same value, got \"${values[0]}\" and \"${values[1]}\""
        else -> "$label: expected different values, both were \"${values[0]}\""
    }
}
