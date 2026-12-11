package com.basecamp.sdk

import kotlin.jvm.JvmOverloads

/*
 * URL resolution (SPEC.md §25), ported from Go's go/pkg/basecamp/resolve.go.
 *
 * [AccountClient.resolveUrl] answers one question about a Basecamp URL from
 * outside the program (a tapped deep link, a push notification's target, an
 * app_url): which modeled read does it address? It is offline and never
 * guesses. The paths it knows come from the generated route table
 * (ResourceRoutes.kt, emitted by scripts/generate-resource-routes from the
 * spec's @basecampResourceRoute traits); this file is only the matching
 * algorithm. It sends nothing, reads nothing and calls no hook.
 *
 * The URL is read as written, never through Ktor's parser (§25 step 1): a
 * parser repairs and decodes, and the resolver must refuse what it cannot read
 * exactly. The client's base URL is read the same way; only the scheme rule
 * for a caller's origins goes through Urls.kt's permitsCleartext.
 */

/**
 * What a URL turned out to be (SPEC.md §25 "Result"). Every outcome is a
 * value; only a malformed `origins` entry throws.
 *
 * ```kotlin
 * when (val r = account.resolveUrl(url)) {
 *     is ResolvedUrl.Resource -> when (r.resource.kind) {
 *         ResourceKind.Todo -> account.todos.get(r.resource.id("todoId")!!)
 *         else -> openInWebView(url)
 *     }
 *     is ResolvedUrl.OtherAccount -> route(r.accountId, url)
 *     is ResolvedUrl.Unrecognized -> openInWebView(url)
 *     ResolvedUrl.Foreign -> openExternally(url)
 *     ResolvedUrl.Invalid -> Unit
 * }
 * ```
 */
sealed interface ResolvedUrl {
    /**
     * The account the path names, as bc3 writes it in a path (decimal,
     * zero-padded to seven digits), for every outcome that has one.
     */
    val accountId: String? get() = null

    /** The URL addresses a modeled read; [resource] names it. */
    data class Resource(override val accountId: String, val resource: ResourceRef) : ResolvedUrl

    /** An address in another account: hand it to the client for [accountId] (padded to seven digits). */
    data class OtherAccount(override val accountId: String) : ResolvedUrl

    /**
     * This client's Basecamp, but no modeled read (a collection page, an
     * `edit` page, the account root): open it in a web view. [accountId] is
     * set when the path named this client's account.
     */
    data class Unrecognized(override val accountId: String?) : ResolvedUrl

    /** Not one of this client's Basecamp origins. */
    data object Foreign : ResolvedUrl

    /** Not a URL the resolver will read. */
    data object Invalid : ResolvedUrl
}

/**
 * A modeled read and the ids it takes. This is the address the URL spells, not
 * a promise that the record exists: the read finds out.
 *
 * @property kind the resource, which names the read ([ResourceKind.operation]).
 * @property bucketId the project the URL is scoped by (`{bucketId}`), or
 *   null when it names none. A Project's own id is its `projectId` param.
 * @property params the operation's path labels other than `accountId`, in
 *   the operation's order, named as the generated method names them.
 * @property anchor the recording the page was opened scrolled to
 *   (`#__recording_<id>`): an unverified focus id of unknown kind, which
 *   `account.recordings.get` reads. Null when the URL has none.
 * @property hasUnappliedQuery true when the URL carried a non-empty query and
 *   the read is one a query may filter or page (an account page or a listing):
 *   the reference names the read unfiltered, so a caller that cannot apply the
 *   query itself should open the URL instead (SPEC.md §25 "Unapplied
 *   queries"). The query itself is not carried.
 */
data class ResourceRef @JvmOverloads constructor(
    val kind: ResourceKind,
    val bucketId: Long?,
    val params: List<ResourceParam>,
    val anchor: Long?,
    val hasUnappliedQuery: Boolean = false,
) {
    /** [copy] as it was before [hasUnappliedQuery], for Java callers: the flag is kept. */
    fun copy(kind: ResourceKind, bucketId: Long?, params: List<ResourceParam>, anchor: Long?): ResourceRef =
        copy(kind = kind, bucketId = bucketId, params = params, anchor = anchor, hasUnappliedQuery = hasUnappliedQuery)

    /** The id of the generated operation that reads [kind], e.g. `GetTodo`. */
    val operation: String get() = kind.operation

    /** The integer label [name] (`todoId`), or null when the read takes no such id. */
    fun id(name: String): Long? = params.firstNotNullOfOrNull { (it as? ResourceParam.Id)?.takeIf { p -> p.name == name }?.value }

    /** The date label [name] (`date`), `YYYY-MM-DD`, or null when the read takes no such date. */
    fun date(name: String): String? = params.firstNotNullOfOrNull { (it as? ResourceParam.Date)?.takeIf { p -> p.name == name }?.value }
}

/** One label of a [ResourceRef]: an integer id, or the date `GetScheduleEntryOccurrence` takes. */
sealed interface ResourceParam {
    /** The label's name, as the generated method's parameter (`todoId`). */
    val name: String

    /** An id from 1 to 2^53 − 1. */
    data class Id(override val name: String, val value: Long) : ResourceParam

    /** A calendar date written `YYYY-MM-DD`, as the generated method takes it. */
    data class Date(override val name: String, val value: String) : ResourceParam
}

internal class ResourceLabel(val name: String, val date: Boolean)

internal class ResourceRoute(
    val kind: ResourceKind,
    val labels: List<ResourceLabel>,
    val paths: List<String>,
    /** A query on the URL may change what the read returns. */
    val queryFilters: Boolean,
) {
    val patterns: List<List<String>> = paths.map { it.split('/') }
    val isDate: Map<String, Boolean> = labels.associate { it.name to it.date }
}

/** 2^53 − 1, the largest id every SDK's generated reads take without rounding (SPEC.md §25 "Result"). */
private const val MAX_RESOLVED_ID = (1L shl 53) - 1

/** §25 resolveUrl: [AccountClient.resolveUrl]'s body. */
internal fun resolveBasecampUrl(
    url: String,
    origins: List<String>,
    baseUrl: String,
    accountId: String,
    devHosts: Set<String>,
    webOrigins: Set<String> = emptySet(),
): ResolvedUrl = resolveRaw(url, acceptedOrigins(baseUrl, webOrigins + origins, devHosts), accountId)

/**
 * §25 acceptedOrigins: the base URL's origin, its origin family, and the
 * [listed] origins (the client's web origins, the caller's own), each
 * validated. §24's links are checked against the same set.
 */
internal fun acceptedOrigins(baseUrl: String, listed: Iterable<String>, devHosts: Set<String>): Set<String> {
    val accepted = HashSet<String>()
    // The base URL is read by step 1b's grammar too, not Ktor's parser, which
    // repairs what it reads (":0" becomes the default port): a base URL the
    // grammar refuses (an IPv6 literal, say) contributes no origin.
    // Only its scheme and authority are read: its path is not an origin's.
    baseOrigin(baseUrl)?.let { base ->
        val origin = originKey(base.scheme, base.host, base.port)
        accepted += origin
        for (family in resourceOriginFamilies) {
            val members = family.mapNotNull { originOf(it) }
            if (origin in members) accepted += members
        }
    }
    for (raw in listed) {
        listedOriginRefusal(raw, devHosts)?.let { throw BasecampException.Usage("resolver origin refused: $it") }
        originOf(raw)?.let { accepted += it }
    }
    return accepted
}

/** Why [raw] is not a listed origin (§25 acceptedOrigins step 3), or null when it is one. */
internal fun listedOriginRefusal(raw: String, devHosts: Set<String>): String? {
    // The forbidden-character check comes first: splitAuthority's
    // case-insensitive scheme match would fold U+017F onto 's'.
    val parts = if (hasForbiddenChar(raw)) null else splitAuthority(raw)
    return when {
        parts == null || (parts.rest != "" && parts.rest != "/") -> "it is not a scheme and authority with no path"
        parts.scheme != "https" && !permitsCleartext(raw, devHosts) ->
            "plain http is allowed only for localhost and development hosts"
        else -> null
    }
}

/**
 * The configured base URL's origin, by SPEC.md §25 "Which configuration it
 * reads": the authority with any userinfo dropped through the last `@`, the
 * host by step 1b as written, and the port as a decimal number of any width.
 * A step-1a character in the authority, a host outside the grammar or a port
 * out of range gives no origin. The path is not read.
 */
private fun baseOrigin(baseUrl: String): Authority? {
    val start = baseUrl.indexOf("://").takeIf { it >= 0 } ?: return null
    val end = baseUrl.indexOfFirst(start + 3) { it == '/' || it == '?' || it == '#' }
    val scheme = baseUrl.substring(0, start + 3)
    var authority = baseUrl.substring(start + 3, if (end >= 0) end else baseUrl.length)
    if (hasForbiddenChar(scheme) || hasForbiddenChar(authority)) return null
    authority = authority.substringAfterLast('@')
    val colon = authority.indexOf(':')
    if (colon >= 0) {
        val digits = authority.substring(colon + 1)
        if (!allDigits(digits)) return null
        authority = authority.substring(0, colon) + ":" + digits.trimStart('0')
    }
    return splitAuthority(scheme + authority)
}

private inline fun String.indexOfFirst(from: Int, predicate: (Char) -> Boolean): Int {
    for (i in from until length) if (predicate(this[i])) return i
    return -1
}

/** The origin key of a URL as written, or null when step 1b refuses it. */
internal fun originOf(url: String): String? =
    splitAuthority(url)?.let { originKey(it.scheme, it.host, it.port) }

/** An origin with its scheme and host lowercased and its port always written. */
private fun originKey(scheme: String, host: String, port: String): String {
    val s = scheme.lowercase()
    val p = when {
        port.isEmpty() -> if (s == "https") "443" else "80"
        else -> port.trimStart('0').ifEmpty { "0" }
    }
    return "$s://${host.lowercase()}:$p"
}

/** A character at or below U+0020, U+007F or above (non-ASCII), or a backslash (step 1a). */
private fun hasForbiddenChar(s: String): Boolean = s.any { it <= ' ' || it >= '\u007f' || it == '\\' }

private class Authority(val scheme: String, val host: String, val port: String, val rest: String)

/**
 * Step 1b: the scheme (lowercased), host and optional port of a string as
 * written, and what follows the authority. Callers check [hasForbiddenChar]
 * first, so the case-insensitive scheme match only ever sees ASCII.
 */
private fun splitAuthority(s: String): Authority? {
    val scheme: String
    var rest: String
    when {
        s.startsWith("https://", ignoreCase = true) -> { scheme = "https"; rest = s.substring(8) }
        s.startsWith("http://", ignoreCase = true) -> { scheme = "http"; rest = s.substring(7) }
        else -> return null
    }
    val cut = rest.indexOfFirst { it == '/' || it == '?' || it == '#' }
    val authority: String
    if (cut >= 0) {
        authority = rest.substring(0, cut)
        rest = rest.substring(cut)
    } else {
        authority = rest
        rest = ""
    }
    var host = authority
    var port = ""
    val colon = authority.indexOf(':')
    if (colon >= 0) {
        host = authority.substring(0, colon)
        port = authority.substring(colon + 1)
        if (!validPort(port)) return null
    }
    if (!validHost(host)) return null
    return Authority(scheme, host, port, rest)
}

private fun isAsciiDigit(c: Char): Boolean = c in '0'..'9'

private fun allDigits(s: String): Boolean = s.isNotEmpty() && s.all(::isAsciiDigit)

private fun isHex(c: Char): Boolean = c in '0'..'9' || c in 'a'..'f' || c in 'A'..'F'

private fun validPort(p: String): Boolean =
    p.length in 1..5 && allDigits(p) && p.toInt() in 1..65535

private fun validHost(h: String): Boolean =
    h.isNotEmpty() && h.split('.').all { label ->
        label.isNotEmpty() && label.first() != '-' && label.last() != '-' &&
            label.all { it in 'a'..'z' || it in 'A'..'Z' || it in '0'..'9' || it == '-' }
    }

/** SPEC.md §25 resolveUrl, steps 1 to 8. */
internal fun resolveRaw(raw: String, accepted: Set<String>, accountId: String): ResolvedUrl {
    // Step 1.
    if (hasForbiddenChar(raw)) return ResolvedUrl.Invalid
    val parts = splitAuthority(raw) ?: return ResolvedUrl.Invalid
    var path = parts.rest
    var fragment = ""
    var query = ""
    path.indexOf('#').takeIf { it >= 0 }?.let { fragment = path.substring(it + 1); path = path.substring(0, it) }
    path.indexOf('?').takeIf { it >= 0 }?.let { query = path.substring(it + 1); path = path.substring(0, it) }
    for (i in path.indices) {
        if (path[i] == '%' && (i + 2 >= path.length || !isHex(path[i + 1]) || !isHex(path[i + 2]))) {
            return ResolvedUrl.Invalid
        }
    }

    // Step 2.
    if (originKey(parts.scheme, parts.host, parts.port) !in accepted) return ResolvedUrl.Foreign

    // Step 3.
    if (path == "" || path == "/") return ResolvedUrl.Unrecognized(null)
    path = path.removeSuffix("/")
    val segments = path.substring(1).split('/')
    for (seg in segments) {
        val lower = seg.lowercase()
        val dots = lower.replace("%2e", ".")
        if (seg.isEmpty() || dots == "." || dots == ".." || "%2f" in lower || "%5c" in lower) {
            return ResolvedUrl.Invalid
        }
    }

    // Step 4. The slug is compared as digits, never parsed: it may be longer
    // than any integer type holds.
    val slug = segments[0]
    if (slug.length < 7 || !allDigits(slug)) return ResolvedUrl.Unrecognized(null)
    var account = slug.trimStart('0')
    if (account.isEmpty()) return ResolvedUrl.Unrecognized(null)
    val same = account == accountId.trimStart('0')
    // The id as bc3 writes it in a path, padded to seven digits (AccountSlug's
    // "%07d"), so a client built from it addresses the same account.
    account = account.padStart(7, '0')
    if (!same) return ResolvedUrl.OtherAccount(account)

    // Step 5.
    var rest = segments.subList(1, segments.size)
    val hasJson = rest.isNotEmpty() && rest.last().endsWith(".json")
    if (hasJson) rest = rest.dropLast(1) + rest.last().removeSuffix(".json")

    // Step 6.
    for (route in resourceRoutes) {
        for (pattern in route.patterns) {
            val values = matchResourcePath(pattern, rest, hasJson, route) ?: continue
            val params = route.labels.map { values.getValue(it.name) }
            val bucketId = (values["bucketId"] as? ResourceParam.Id)?.value
            // Step 7. A fragment directive (":~:text=…") is not part of the
            // anchor; browsers append it and strip it again.
            val focus = fragment.substringBefore(":~:")
            val anchor = if (focus.startsWith("__recording_")) {
                parseResolvedId(focus.removePrefix("__recording_"))
            } else {
                null
            }
            // Step 8. The query is never applied; say so where it may have
            // filtered the read.
            val unapplied = route.queryFilters && query.isNotEmpty()
            return ResolvedUrl.Resource(account, ResourceRef(route.kind, bucketId, params, anchor, unapplied))
        }
    }
    return ResolvedUrl.Unrecognized(account)
}

/** Matches [segments] against one table path (step 6), returning each label's value by name. */
private fun matchResourcePath(
    pattern: List<String>,
    segments: List<String>,
    hasJson: Boolean,
    route: ResourceRoute,
): Map<String, ResourceParam>? {
    if (pattern.size != segments.size) return null
    if (hasJson && pattern.any { '@' in it }) return null
    val values = HashMap<String, ResourceParam>()
    fun bind(label: String, seg: String): Boolean {
        val name = label.substring(1, label.length - 1)
        val value: ResourceParam? = if (route.isDate[name] == true) {
            parseResolvedDate(seg)?.let { ResourceParam.Date(name, it) }
        } else {
            parseResolvedId(seg)?.let { ResourceParam.Id(name, it) }
        }
        if (value != null) values[name] = value
        return value != null
    }
    for ((i, part) in pattern.withIndex()) {
        val seg = segments[i]
        val ok = when {
            !part.startsWith("{") -> part == seg
            '@' in part -> {
                val at = seg.indexOf('@')
                at >= 0 && seg.indexOf('@', at + 1) < 0 &&
                    bind(part.substringBefore('@'), seg.substring(0, at)) &&
                    bind(part.substringAfter('@'), seg.substring(at + 1))
            }
            else -> bind(part, seg)
        }
        if (!ok) return null
    }
    return values
}

/** An integer label: ASCII digits, no leading zero, 1 to 2^53 − 1. */
private fun parseResolvedId(s: String): Long? {
    if (s.isEmpty() || s.length > 16 || s[0] == '0' || !allDigits(s)) return null
    return s.toLong().takeIf { it <= MAX_RESOLVED_ID }
}

/**
 * The date label: `YYYYMMDD` or `YYYY-MM-DD` naming a real proleptic Gregorian
 * date in years 0001 to 9999, returned as `YYYY-MM-DD`.
 */
private fun parseResolvedDate(s: String): String? {
    val (y, m, d) = when {
        s.length == 8 && allDigits(s) -> Triple(s.substring(0, 4), s.substring(4, 6), s.substring(6, 8))
        s.length == 10 && s[4] == '-' && s[7] == '-' &&
            allDigits(s.substring(0, 4) + s.substring(5, 7) + s.substring(8, 10)) ->
            Triple(s.substring(0, 4), s.substring(5, 7), s.substring(8, 10))
        else -> return null
    }
    val year = y.toInt()
    val month = m.toInt()
    val day = d.toInt()
    if (year < 1 || month !in 1..12) return null
    val leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
    val days = when (month) {
        2 -> if (leap) 29 else 28
        4, 6, 9, 11 -> 30
        else -> 31
    }
    if (day !in 1..days) return null
    return "$y-$m-$d"
}
