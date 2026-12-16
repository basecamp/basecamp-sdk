package com.basecamp.sdk.conformance

import io.ktor.http.Headers
import io.ktor.http.Url
import java.net.URLDecoder
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive

/**
 * The runner's SECOND mock origin, which `{{foreignOrigin}}` resolves to
 * (conformance/schema.json). Loopback http on another port, so the SDK's
 * localhost carve-out admits it, and never the origin the client is configured
 * with: a fixture that overrode baseUrl onto the first candidate gets the next.
 */
fun foreignOriginFor(baseUrl: String): String {
    val candidates = listOf("http://127.0.0.1:3001", "http://127.0.0.1:3002")
    val base = originOf(baseUrl)
    return candidates.first { originOf(it) != base }
}

/** scheme://host:port of a URL, with the scheme's default port filled in. */
fun originOf(url: String): String = runCatching { originOf(Url(url)) }.getOrDefault(url)

fun originOf(url: Url): String = "${url.protocol.name}://${url.host.lowercase()}:${url.port}"

/**
 * The names of the query parameters in a raw (still percent-encoded) query
 * string, in order. A parameter written with an empty value (`page=`) or no
 * `=` at all (`page`) is a parameter like any other: it is named here.
 */
fun queryParameterNames(rawQuery: String): List<String> =
    rawQuery.split('&')
        .filter { it.isNotEmpty() }
        .map { URLDecoder.decode(it.substringBefore('='), Charsets.UTF_8) }

/**
 * The requestQueryAbsent assertion (SPEC §19): the request at [index]
 * (negative counts from the end) carries no query parameter named [name]. A
 * parameter present with an empty value (`page=`) is present. An index past
 * the recorded requests fails rather than passing vacuously.
 *
 * [queries] holds each recorded request's raw query, as the SDK sent it.
 */
fun checkRequestQueryAbsent(queries: List<String>, name: String, index: Int): String? {
    val i = resolveRequestIndex(index, queries.size)
        ?: return "Expected query parameter \"$name\" absent on request index $index, but only ${queries.size} requests were recorded"
    val names = queryParameterNames(queries[i])
    if (name in names) {
        return "Expected query parameter \"$name\" absent on request index $index, got \"${queries[i]}\""
    }
    return null
}

/**
 * The foreignRequestCount assertion (SPEC §19): the second mock origin
 * received exactly [expected] requests or, with no expected, at most [max]. A
 * non-integer expected fails rather than being coerced.
 */
fun checkForeignRequestCount(count: Int, expected: JsonElement?, max: Double): String? {
    if (expected != null && expected !is JsonNull) {
        val want = (expected as? JsonPrimitive)?.takeIf { !it.isString }?.content?.toIntOrNull()
            ?: return "foreignRequestCount expected must be an integer, got $expected"
        if (count != want) return "Expected $want requests to the foreign origin, got $count"
        return null
    }
    if (count > max) return "Expected at most ${max.toLong()} requests to the foreign origin, got $count"
    return null
}

/**
 * The foreignRequestHeaderAbsent assertion (SPEC §19): no request the second
 * mock origin received carried the header [name] (case-insensitively),
 * whatever its value, an empty one included. It holds with no foreign request
 * at all; a case pairs it with foreignRequestCount to say how many hops it reads.
 */
fun checkForeignRequestHeaderAbsent(foreign: List<Headers>, name: String): String? {
    val index = foreign.indexOfFirst { it.contains(name) }
    return if (index < 0) null
    else "Expected no request to the foreign origin to carry $name, but foreign request $index did"
}
