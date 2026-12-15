package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.headersOf

/**
 * Headers whose values carry credentials: `Authorization`, `Cookie`,
 * `Set-Cookie`, `X-CSRF-Token` (SPEC.md §9, Sensitive Header Redaction).
 * Held lowercase; names are compared case-insensitively.
 */
private val SENSITIVE_HEADERS = setOf("authorization", "cookie", "set-cookie", "x-csrf-token")

private const val REDACTED = "[REDACTED]"

private fun isSensitiveHeader(name: String): Boolean = name.lowercase() in SENSITIVE_HEADERS

/**
 * Returns a copy of [headers] with every value of a sensitive header replaced
 * by `"[REDACTED]"`, for logging a request or response safely. Parity with
 * Go's `RedactHeaders`, TypeScript's `redactHeaders` and Ruby's
 * `Security.redact_headers`.
 *
 * Redacted, matched case-insensitively: `Authorization`, `Cookie`,
 * `Set-Cookie`, `X-CSRF-Token`. Every other header is copied untouched, and
 * [headers] itself is not modified.
 *
 * ```kotlin
 * // In an executor or Ktor plugin, after your stack adds Authorization:
 * log.debug("request headers: ${redactHeaders(httpRequest.headers)}")
 * log.debug("response headers: ${redactHeaders(httpResponse.headers)}")
 * ```
 */
fun redactHeaders(headers: Headers): Headers {
    // headersOf takes the values as given: building through HeadersBuilder
    // would re-judge each one, and its refusal quotes the value it refuses.
    val entries = headers.entries().map { (name, values) ->
        name to if (isSensitiveHeader(name)) values.map { REDACTED } else values
    }
    return headersOf(*entries.toTypedArray())
}

/**
 * Returns a copy of [headers] with the value of each sensitive header replaced
 * by `"[REDACTED]"`; the [Headers] overload's rules, for a plain map such as
 * [RequestOptions.headers] or the map [PreparedRequest.decode] receives. Keys
 * keep their casing and order.
 */
fun redactHeaders(headers: Map<String, String>): Map<String, String> =
    headers.mapValues { (name, value) -> if (isSensitiveHeader(name)) REDACTED else value }
