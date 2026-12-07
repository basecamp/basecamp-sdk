package com.basecamp.sdk

import io.ktor.http.Url
import io.ktor.http.parseUrl

/*
 * Shared URL helpers used by pagination guards, OAuth discovery, and the token
 * POST. Centralizing them keeps every SSRF/same-origin decision on the SAME
 * parser the transport dials with (Ktor's [parseUrl]) rather than a hand-rolled
 * regex that could disagree about the host actually contacted.
 */

/**
 * Parses an absolute URL with Ktor's own parser — the SAME parser the
 * transport uses to dial — so a guard can never disagree with the client
 * about which host a URL targets. A hand-rolled parser here previously let
 * `http://evil.example\.localhost/x` pass the localhost carve-out while Ktor
 * treats `\` as a path separator and dials `evil.example`.
 *
 * Returns null (fail closed) when the input is malformed or not absolute:
 * Ktor parses a scheme-less string as a relative reference against
 * `http://localhost`, which must never be blessed as localhost/same-origin.
 */
internal fun parseAbsoluteUrl(url: String): Url? {
    val parsed = parseUrl(url) ?: return null
    if (!url.startsWith("${parsed.protocol.name}://", ignoreCase = true)) return null
    return parsed
}

/** RFC 3986 Appendix B: scheme, authority, path, query, fragment; an absent part is a null group. */
private val URI_REFERENCE = Regex("^(?:([^:/?#]+):)?(?://([^/?#]*))?([^?#]*)(?:\\?([^#]*))?(?:#(.*))?$")

/**
 * Resolves [reference] against [base] by RFC 3986 §5.2: a relative path
 * merges with the base's directory and loses its dot segments, a query-only
 * reference keeps the base's path, a network-path reference (`//host/x`)
 * takes the base's scheme and its own host, and a scheme is read
 * case-insensitively (`HTTPS://`). Callers validate the result's origin on
 * the same string the client then dials; this only resolves. Null when
 * [base] has no scheme or either does not parse.
 */
internal fun resolveReference(base: String, reference: String): String? {
    val b = URI_REFERENCE.matchEntire(base) ?: return null
    val r = URI_REFERENCE.matchEntire(reference) ?: return null
    val baseScheme = b.groups[1]?.value ?: return null
    val baseAuthority = b.groups[2]?.value
    val basePath = b.groups[3]?.value.orEmpty()
    val refScheme = r.groups[1]?.value
    val refAuthority = r.groups[2]?.value
    val refPath = r.groups[3]?.value.orEmpty()
    val refQuery = r.groups[4]?.value

    val scheme = refScheme ?: baseScheme
    val authority: String?
    val path: String
    var query = refQuery
    when {
        refScheme != null || refAuthority != null -> {
            authority = refAuthority
            path = removeDotSegments(refPath)
        }
        refPath.isEmpty() -> {
            authority = baseAuthority
            path = basePath
            if (query == null) query = b.groups[4]?.value
        }
        refPath.startsWith("/") -> {
            authority = baseAuthority
            path = removeDotSegments(refPath)
        }
        else -> {
            authority = baseAuthority
            val merged = if (baseAuthority != null && basePath.isEmpty()) {
                "/$refPath"
            } else {
                basePath.substring(0, basePath.lastIndexOf('/') + 1) + refPath
            }
            path = removeDotSegments(merged)
        }
    }
    return buildString {
        append(scheme.lowercase()).append(':')
        if (authority != null) append("//").append(authority)
        append(path)
        if (query != null) append('?').append(query)
        r.groups[5]?.value?.let { append('#').append(it) }
    }
}

/** RFC 3986 §5.2.4 remove_dot_segments, over an absolute path's `/`-separated segments. */
private fun removeDotSegments(path: String): String {
    if (!path.startsWith("/")) return path
    val segments = path.split('/')
    val out = ArrayList<String>(segments.size)
    for ((i, segment) in segments.withIndex()) {
        val last = i == segments.lastIndex
        when (segment) {
            "." -> if (last) out.add("")
            ".." -> {
                if (out.size > 1) out.removeAt(out.lastIndex)
                if (last) out.add("")
            }
            else -> out.add(segment)
        }
    }
    return out.joinToString("/")
}

/**
 * True when a bare host (no scheme/port) denotes loopback: `localhost`,
 * `127.0.0.1`, `::1`, or the RFC 6761 `.localhost` TLD. Case-insensitive;
 * tolerates bracketed IPv6 literals (`[::1]`) that some parsers retain.
 */
internal fun isLocalhostHost(host: String): Boolean {
    val h = host.lowercase().removePrefix("[").removeSuffix("]")
    return h == "localhost" ||
        h == "127.0.0.1" ||
        h == "::1" ||
        h.endsWith(".localhost")
}

/**
 * Validates one [BasecampConfig.developmentHttpHosts] entry and returns it
 * lowercased. An entry is a bare host: no scheme, port, path, query, fragment,
 * userinfo or wildcard, and not empty. It must also round-trip through
 * [parseAbsoluteUrl] (the transport's own parser) as exactly that host, so an
 * entry can never name a host the client would not dial. IPv6 literals are not
 * accepted (a bracketed host carries a ':', which reads as a port here).
 *
 * @throws IllegalArgumentException on a malformed entry, as every other
 *   builder configuration failure does.
 */
internal fun normalizeDevelopmentHttpHost(entry: String): String {
    val h = entry.lowercase()
    val malformed = h.isEmpty() ||
        h.any { it <= ' ' || it == '\u007f' || it in "/\\:@*?#%[]" } ||
        parseAbsoluteUrl("http://$h/")?.host?.lowercase() != h
    require(!malformed) {
        "developmentHttpHosts entry must be a bare host (no scheme, port, path, userinfo or wildcard): \"$entry\""
    }
    return h
}

/**
 * True when [host] is one of the client's development HTTP hosts: an exact,
 * case-insensitive match (no suffix or wildcard rule), any port. [devHosts]
 * holds lowercased entries ([normalizeDevelopmentHttpHost]).
 */
internal fun isDevelopmentHttpHost(host: String, devHosts: Set<String>): Boolean =
    devHosts.isNotEmpty() && host.lowercase() in devHosts

/**
 * True when [url] may use plain http under this client's configuration: an
 * http(s) URL whose host is localhost-class ([isLocalhostHost]) or one of
 * [devHosts]. This is a SCHEME exemption only, never an origin waiver: the
 * same-origin guards keep their localhost carve-out ([isLocalhost]) and do not
 * consult [devHosts], so a listed host is reached with credentials only when it
 * is the base URL's own origin.
 *
 * OAuth's free functions ([requireSecureEndpoint], [requireOriginRoot]) take no
 * client configuration and stay on the plain localhost rule.
 */
internal fun permitsCleartext(url: String, devHosts: Set<String>): Boolean {
    val parsed = parseAbsoluteUrl(url) ?: return false
    when (parsed.protocol.name) {
        "http", "https" -> {}
        else -> return false
    }
    return isLocalhostHost(parsed.host) || isDevelopmentHttpHost(parsed.host, devHosts)
}

/** Returns true if the URL points to localhost over HTTP(S) (for dev/test). */
internal fun isLocalhost(url: String): Boolean {
    val parsed = parseAbsoluteUrl(url) ?: return false
    // The carve-out is limited to HTTP(S) so the credential backstop fails
    // closed on any other scheme (e.g. ws://localhost).
    when (parsed.protocol.name) {
        "http", "https" -> {}
        else -> return false
    }
    return isLocalhostHost(parsed.host)
}

/**
 * Validates that an endpoint URL is secure: HTTPS everywhere, with plain HTTP
 * permitted only for localhost (RFC 6761) during local development. Any other
 * scheme is rejected. Used to guard caller-supplied token/authorization
 * endpoints before credentials are attached.
 *
 * @throws BasecampException.Validation if the URL is malformed or insecure.
 */
internal fun requireSecureEndpoint(url: String, label: String) {
    val parsed = parseAbsoluteUrl(url)
        ?: throw BasecampException.Validation("Invalid $label: ${BasecampException.truncateMessage(url)}")
    val isLocalhostHttp = parsed.protocol.name == "http" && isLocalhostHost(parsed.host)
    if (parsed.protocol.name != "https" && !isLocalhostHttp) {
        throw BasecampException.Validation("$label must use HTTPS: ${BasecampException.truncateMessage(url)}")
    }
}

/**
 * [url]'s origin, `scheme://host[:port]`: the port only when it is not the
 * scheme's default, and an IPv6 literal bracketed whether or not the parser
 * kept its brackets.
 */
internal fun originOf(url: Url): String {
    val host = url.host
    val hostForOrigin = if (host.contains(':') && !host.startsWith("[")) "[$host]" else host
    val portPart = if (url.port != url.protocol.defaultPort) ":${url.port}" else ""
    return "${url.protocol.name}://$hostForOrigin$portPart"
}

/**
 * Parses a caller- or metadata-supplied origin and enforces the origin-root
 * profile (SPEC.md §16): https (or http on localhost), host present, a valid or
 * absent port, path empty or exactly "/", and no query/fragment/userinfo. Uses
 * [parseAbsoluteUrl] (never a regex) so bracketed IPv6 (`http://[::1]:3000`) and
 * ports agree with the host the client actually dials.
 *
 * Throws [BasecampException.Usage] on violation — a bad *caller* origin is a
 * usage error. Callers validating an *advertised* origin catch and reclassify.
 *
 * @return the normalized origin (scheme://host[:port], no trailing slash).
 */
internal fun requireOriginRoot(raw: String, label: String = "origin"): String {
    // Reject C0 controls, space, and backslash up front: URL parsers variously
    // strip tabs/newlines/surrounding spaces or convert backslashes, so a malformed
    // spelling could be cleaned and accepted. None is legitimate in an origin root.
    if (raw.any { it <= ' ' || it == '\\' }) {
        throw BasecampException.Usage("$label contains invalid characters: ${BasecampException.truncateMessage(raw)}")
    }
    val url = parseAbsoluteUrl(raw)
        ?: throw BasecampException.Usage("Invalid $label: not a valid absolute URL: ${BasecampException.truncateMessage(raw)}")

    val scheme = url.protocol.name
    val isLocalhostHttp = scheme == "http" && isLocalhostHost(url.host)
    if (scheme != "https" && !isLocalhostHttp) {
        throw BasecampException.Usage("$label must use HTTPS (or http on localhost): ${BasecampException.truncateMessage(raw)}")
    }
    if (url.host.isEmpty()) {
        throw BasecampException.Usage("$label has no host: ${BasecampException.truncateMessage(raw)}")
    }
    // Reject ANY userinfo, including an empty one (e.g. `https://@host`): Ktor's
    // Url.user/Url.password are null for empty userinfo, so inspect the raw
    // authority substring for an '@' rather than trusting the parsed fields.
    val authority = raw.substringAfter("://", "")
        .substringBefore('/')
        .substringBefore('?')
        .substringBefore('#')
    if (authority.contains('@') || !url.user.isNullOrEmpty() || !url.password.isNullOrEmpty()) {
        throw BasecampException.Usage("$label must not contain userinfo: ${BasecampException.truncateMessage(raw)}")
    }
    // Ktor's url.port is the EFFECTIVE port: an explicit ":0" and an absent port
    // both normalize to the default, and a dangling ":" is dropped — so url.port
    // can't distinguish them. Inspect the RAW authority instead. IPv6 authorities
    // are bracketed ("[::1]"), so a port (if any) follows "]:"; otherwise it
    // follows the sole ":". A present-but-invalid port token (empty for a dangling
    // ":", "0", or out of 1–65535) is rejected.
    val portToken = when {
        authority.contains("]:") -> authority.substringAfterLast("]:")
        !authority.contains(']') && authority.contains(':') -> authority.substringAfterLast(':')
        else -> null
    }
    if (portToken != null) {
        // Restrict to ASCII digits before parsing: toIntOrNull accepts a signed
        // token ("+1", "-1"), which is not a valid port authority.
        val port = portToken.takeIf { token -> token.isNotEmpty() && token.all { it in '0'..'9' } }?.toIntOrNull()
        if (port == null || port < 1 || port > 65535) {
            throw BasecampException.Usage("$label has an invalid port: ${BasecampException.truncateMessage(raw)}")
        }
    }
    // trailingQuery catches a bare '?' with an empty query (e.g. `https://host?`),
    // whose encodedQuery is empty but which is still a query-bearing origin. Ktor
    // has no trailingQuery equivalent for a bare '#' (encodedFragment is empty for
    // both absent and empty), so scan the raw input too: a '#' only ever delimits
    // a fragment here.
    if (url.encodedQuery.isNotEmpty() || url.trailingQuery || url.encodedFragment.isNotEmpty() || raw.contains('#')) {
        throw BasecampException.Usage("$label must not contain a query or fragment: ${BasecampException.truncateMessage(raw)}")
    }
    val path = url.encodedPath
    if (path.isNotEmpty() && path != "/") {
        throw BasecampException.Usage("$label must be an origin root (no path): ${BasecampException.truncateMessage(raw)}")
    }

    // parseAbsoluteUrl fails closed on a malformed port, so a surviving url has a
    // structurally valid (possibly default) port. Rebuild the origin explicitly,
    // re-bracketing IPv6 literals and dropping a default port.
    // Lowercase the host: DNS names and schemes are case-insensitive (RFC 3986
    // §3.1/§6.2.2.1), so a mixed-case advertised issuer such as
    // https://Launchpad.37signals.com normalizes to the same origin as its
    // canonical form — otherwise the Launchpad exclusion misses it.
    // The scheme is already lowercase and the port is digits, so lowercasing
    // the whole origin lowercases exactly the host.
    return originOf(url).lowercase()
}
