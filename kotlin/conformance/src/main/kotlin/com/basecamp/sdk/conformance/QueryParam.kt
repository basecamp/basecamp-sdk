package com.basecamp.sdk.conformance

/**
 * Validates one `requestQueryParam` assertion, returning `null` when it holds
 * and a failure message otherwise. [expected] is a single string (the
 * parameter's FIRST value must equal it) or a list (ALL its values, in order).
 * A parameter the request did not carry fails, whatever was expected: an empty
 * [actual] is "missing", never a match for "".
 *
 * Split out of the runner so its failing branches are unit-testable: every
 * committed fixture passes, so none reaches them.
 */
fun queryParamFailure(name: String, actual: List<String>, expected: Any): String? {
    val first = actual.firstOrNull()
        ?: return "Expected query parameter \"$name\", but the request did not carry it"
    return when (expected) {
        is List<*> -> {
            val want = expected.map { it.toString() }
            if (actual == want) null else "Expected query parameter \"$name\" = $want, got $actual"
        }
        else -> {
            val want = expected.toString()
            if (first == want) null else "Expected query parameter \"$name\" = \"$want\", got \"$first\""
        }
    }
}
