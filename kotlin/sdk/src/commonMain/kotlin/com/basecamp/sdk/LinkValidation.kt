package com.basecamp.sdk

/*
 * SPEC.md §24 "Link Validation": the one check every generated `…ByLink`
 * method runs on its server-provided link before sending anything.
 *
 * Parsing goes through [parseAbsoluteUrl] — Ktor's own parser, the one the
 * transport dials with — so a link can never be judged on one host and sent to
 * another. The path itself is judged as written, cut from the raw string, and
 * compared case-sensitively, so what is checked is what goes on the wire.
 */

private val DOT_SEGMENTS = setOf(".", "..")

/** One DNS label: what `<label>.basecampapi.com` may put before the API domain. */
private val APP_LABEL = Regex("^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$")

/**
 * The app origin Basecamp itself writes some links on, derived from the
 * configured base URL: `https://<label>.basecamp.com` for a base on
 * `<label>.basecampapi.com`, otherwise null (no app origin; nothing is rewritten).
 */
internal fun appOrigin(baseUrl: String): String? {
    val base = parseAbsoluteUrl(baseUrl) ?: return null
    val host = base.host.lowercase()
    val label = host.removeSuffix(".basecampapi.com")
    return if (label != host && APP_LABEL.matches(label)) "https://$label.basecamp.com" else null
}

/**
 * Validates [link] for an operation acting on links of [kind] whose paths end
 * in [pathSuffix], and returns the URL to send: the configured base URL's
 * origin followed by [link]'s path exactly as written (SPEC.md §24 "Link
 * Validation", steps 1–7).
 *
 * The string is judged AS WRITTEN, before any parser repairs it, and the path
 * is cut from the raw string rather than read back from the parser, so a
 * parser that trims, decodes or normalises cannot hide a segment the server
 * would read differently.
 *
 * @throws BasecampException.Usage on any refusal. Its message names the rule
 *   and at most the link's origin and path: never userinfo, a query or a
 *   fragment, which may carry a signature (SPEC.md §9).
 */
internal fun validateLink(
    link: String,
    kind: String,
    pathSuffix: String,
    baseUrl: String,
    accountId: String,
): String {
    fun refuse(reason: String): Nothing {
        val shown = redactedLink(link)
        throw BasecampException.Usage(
            "Refusing $kind link: $reason" + if (shown.isEmpty()) "" else ": " + BasecampException.truncateMessage(shown)
        )
    }

    // 1. Judge the string as written, before parsing: nothing at or below
    //    U+0020 (never trimmed), no U+007F, nothing non-ASCII, a `%` only as
    //    the start of a two-hex-digit escape.
    if (link.any { it <= ' ' || it == '\u007f' || it > '\u007f' }) refuse("it holds a space, control or non-ASCII character")
    if (!WELL_FORMED_ESCAPES.matches(link)) refuse("it has a % that does not start a two-hex-digit escape")
    val schemeEnd = SCHEME.find(link)?.range?.last?.plus(1) ?: refuse("not an absolute URL")
    // The authority runs to the first `/`, `?` or `#`; a backslash in it is a
    // backslash before the path, which some parsers read as `/`.
    val authorityEnd = link.indexOfAny(charArrayOf('/', '?', '#'), schemeEnd).let { if (it < 0) link.length else it }
    val authority = link.substring(schemeEnd, authorityEnd)
    if ('\\' in authority) refuse("it has a backslash before the path")
    if ('@' in authority) refuse("it carries userinfo")
    if ('?' in link) refuse("it carries a query")
    if ('#' in link) refuse("it carries a fragment")
    // A written port is plain decimal digits in 1–65535: Ktor reads `:0` (and
    // drops a dangling `:`) as the default port, and others read `:+443` as 443.
    val portToken = when {
        authority.startsWith("[") -> authority.substringAfter("]", "").takeIf { it.isNotEmpty() }?.let {
            if (!it.startsWith(":")) refuse("not an absolute URL") else it.substring(1)
        }
        ':' in authority -> authority.substringAfterLast(':')
        else -> null
    }
    if (portToken != null) {
        val port = portToken.takeIf { t -> t.isNotEmpty() && t.all { it in '0'..'9' } }?.toIntOrNull()
        if (port == null || port < 1 || port > 65535) refuse("its port is not a plain decimal port")
    }
    val parsed = parseAbsoluteUrl(link) ?: refuse("not an absolute URL")
    if (parsed.host.isEmpty()) refuse("not an absolute URL")
    if (!parsed.user.isNullOrEmpty() || parsed.encodedQuery.isNotEmpty() || parsed.trailingQuery || parsed.encodedFragment.isNotEmpty()) {
        refuse("it carries userinfo, a query or a fragment")
    }
    val rawPath = link.substring(authorityEnd)

    // 2–3. On the app origin Basecamp writes some links on, or on the configured
    //    origin (compared as URLs: any letter case, a default port written or
    //    not). Either way the request goes to the configured origin, with the
    //    link's path as written.
    val app = appOrigin(baseUrl)
    if (!(app != null && isSameOrigin(link, app)) && !isSameOrigin(link, baseUrl)) {
        refuse("not on the configured base URL's origin")
    }
    val target = baseOrigin(baseUrl) + rawPath

    // 4. Every segment, as written, is non-empty, not a dot segment in any
    //    spelling, and holds no backslash, literal or %5C. A client, proxy or
    //    server that normalises or decodes before routing could otherwise carry
    //    the request into another account's path after step 5 has passed. An
    //    encoded slash (%2F) is judged in step 6, by where it sits.
    if (!rawPath.startsWith("/")) refuse("it has no path")
    val segments = rawPath.substring(1).split('/')
    for (segment in segments) {
        when {
            segment.isEmpty() -> refuse("its path has an empty segment")
            isDotSegment(segment) -> refuse("its path has a dot segment")
            '\\' in segment || "%5c" in segment.lowercase() -> refuse("its path has a backslash")
        }
    }

    // 5. The first segment is this client's account.
    if (segments.first() != accountId) refuse("not for account $accountId")

    // 6. The segments after the account end with the kind's suffix. An encoded
    //    slash sits only inside a `*` that is the suffix's LAST segment (a
    //    readable's sgid, standard Base64, whose `/` Rails writes as %2F), and
    //    even there no part between encoded slashes is empty or a dot segment.
    val suffix = pathSuffix.split('/')
    if (!endsWithSuffix(segments.drop(1), suffix)) refuse("its path does not end in $pathSuffix")
    val sgidAt = if (suffix.last() == "*") segments.lastIndex else -1
    for ((i, segment) in segments.withIndex()) {
        if (!ENCODED_SLASH.containsMatchIn(segment)) continue
        if (i != sgidAt) refuse("its path has an encoded slash outside the segment its id fills")
        // Judged both as written and on the stem the `.json` leaves, so
        // `AB%2F.json` (an empty last part once the extension goes) is refused.
        val parts = segment.split(ENCODED_SLASH) + segment.removeSuffix(".json").split(ENCODED_SLASH)
        if (parts.any { it.isEmpty() || isDotSegment(it) }) {
            refuse("its id has an empty or dot part between encoded slashes")
        }
    }

    // 7.
    return target
}

private val SCHEME = Regex("^[A-Za-z][A-Za-z0-9+.-]*://")
private val WELL_FORMED_ESCAPES = Regex("^(?:[^%]|%[0-9A-Fa-f]{2})*$")
private val ENCODED_SLASH = Regex("%2[Ff]")

private fun isDotSegment(segment: String): Boolean = segment.lowercase().replace("%2e", ".") in DOT_SEGMENTS

/**
 * [link] as a refusal may show it: scheme, host, port and path only (SPEC.md
 * §24, §9). Userinfo, a query and a fragment are cut away on every reading a
 * parser might take (`\\` read as `/` or not); anything not even shaped like an
 * absolute URL shows nothing.
 */
private fun redactedLink(link: String): String {
    val schemeEnd = SCHEME.find(link)?.range?.last?.plus(1) ?: return ""
    val beforeQuery = link.substring(0, link.indexOfAny(charArrayOf('?', '#')).let { if (it < 0) link.length else it })
    val authorityEnd = beforeQuery.indexOf('/', schemeEnd).let { if (it < 0) beforeQuery.length else it }
    val authority = beforeQuery.substring(schemeEnd, authorityEnd).substringAfterLast('@')
    val path = beforeQuery.substring(authorityEnd)
    // An `@` after the authority (`https://h/x@y`, or one a backslash pushed
    // there) may still be userinfo to some parser: show nothing past it.
    return if ('@' in path) link.substring(0, schemeEnd) + authority else link.substring(0, schemeEnd) + authority + path
}

private fun endsWithSuffix(segments: List<String>, suffix: List<String>): Boolean {
    if (segments.size < suffix.size) return false
    val tail = segments.takeLast(suffix.size)
    return suffix.indices.all { i ->
        val pattern = suffix[i]
        // The last segment is judged after removing at most one `.json`.
        val stem = if (i == suffix.lastIndex) tail[i].removeSuffix(".json") else tail[i]
        // `*` matches one segment that is neither empty nor `.json` alone.
        val asIs = if (pattern == "*") tail[i].isNotEmpty() && tail[i] != ".json" else tail[i] == pattern
        val asStem = if (pattern == "*") stem.isNotEmpty() && stem != ".json" else stem == pattern
        if (i == suffix.lastIndex) asStem || (pattern != "*" && asIs) else asIs
    }
}

/** [baseUrl]'s origin, `scheme://host[:port]`, the port only when not the default. */
private fun baseOrigin(baseUrl: String): String {
    val base = parseAbsoluteUrl(baseUrl) ?: return baseUrl.trimEnd('/')
    val host = base.host.lowercase().let { if (it.contains(':') && !it.startsWith("[")) "[$it]" else it }
    val port = if (base.port != base.protocol.defaultPort) ":${base.port}" else ""
    return "${base.protocol.name}://$host$port"
}
