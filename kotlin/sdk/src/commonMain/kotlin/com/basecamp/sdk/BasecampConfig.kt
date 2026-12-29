package com.basecamp.sdk

import kotlin.jvm.JvmStatic
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/**
 * Configuration for a [BasecampClient].
 *
 * Use the builder DSL via [BasecampClient] factory function rather than
 * constructing this directly.
 */
data class BasecampConfig(
    /** Base URL for the Basecamp API. */
    val baseUrl: String = DEFAULT_BASE_URL,
    /** User-Agent header value. */
    val userAgent: String = DEFAULT_USER_AGENT,
    /**
     * Has no effect: nothing in the SDK reads it, and the Kotlin SDK has no
     * ETag store yet. It takes effect when the SDK store lands (#1142).
     * Setting it to true through the builder logs one warning per client.
     */
    @Deprecated(ENABLE_CACHE_NO_EFFECT, level = DeprecationLevel.WARNING)
    val enableCache: Boolean = false,
    /** Enable automatic retry on 429/503 with exponential backoff. */
    val enableRetry: Boolean = true,
    /**
     * Request timeout, per attempt, on the client the SDK builds. With a
     * caller's own HttpClient its HttpTimeout applies instead, and this bounds
     * only a download's second hop, which the SDK sends on that client's
     * engine alone (SPEC §14 "Hop Transports"). On that second hop, whatever
     * the client, it is an idle bound, not a cap on the whole request: it
     * bounds the wait for the storage host's answer and each stall in the
     * file's body, so a large file on a slow but progressing link completes.
     *
     * A file or stream upload on the client the SDK builds is bounded the same
     * way: by how long none of it moves, not by how long it all takes. A
     * stalled one can take up to five times this to be noticed, since the SDK
     * allows for what the engine may still have buffered. A `timeout { }` in
     * the call's own [RequestOptions.configure] replaces both bounds.
     */
    val timeout: Duration = DEFAULT_TIMEOUT,
    /**
     * The most times a request is sent, the first included. It can lower an
     * operation's own limit, never raise it.
     */
    val maxRetries: Int = DEFAULT_MAX_RETRIES,
    /** Maximum pages to follow for pagination (safety cap). */
    val maxPages: Int = DEFAULT_MAX_PAGES,
    /** Base delay for exponential backoff. */
    val baseRetryDelay: Duration = 1.seconds,
    /**
     * Hosts allowed to use plain http, for a local server reached over a LAN
     * name (e.g. `3.basecamp.10.0.1.1.nip.io`). Set it only in debug builds.
     * Each entry is a bare host, matched exactly and case-insensitively, any
     * port; no wildcard or subdomain match. It exempts those hosts from the
     * HTTPS requirement only: same-origin checks are unchanged. The analogue of
     * Android's network_security_config cleartextTrafficPermitted domains and
     * Apple ATS NSExceptionDomains. Code-only: never read from the environment.
     */
    val developmentHttpHosts: Set<String> = emptySet(),
    /**
     * Web origins that are this client's Basecamp beyond the ones [baseUrl]
     * already implies: a staging, beta or local Basecamp's web app, e.g.
     * `setOf("https://app.staging.example.com")`. Production needs none.
     *
     * Basecamp writes some links (a message's `bookmark_url`) on its web
     * origin, so the `…ByLink` methods refuse such a link until its origin is
     * listed, and [AccountClient.resolveUrl] reports it foreign. Listing an
     * origin never sends it anything: a link's path goes to the base URL's
     * origin, credential and all, whatever origin it came on. The list is
     * there to catch a mistake, a link from another environment or another
     * site, which would otherwise act on whatever has the same path here.
     *
     * Each entry is a scheme and an authority with no path, matched exactly,
     * port included: no wildcard, and no subdomain of a listed host. It is
     * https, unless its host is localhost or in [developmentHttpHosts].
     * Code-only: never read from the environment.
     */
    val webOrigins: Set<String> = emptySet(),
) {
    /** [webOrigins] as they were at construction, whatever the caller does to its set. */
    internal val acceptedWebOrigins: Set<String> = webOrigins.toSet()

    /** [developmentHttpHosts], validated and lowercased. */
    internal val normalizedDevelopmentHttpHosts: Set<String> =
        developmentHttpHosts.mapTo(LinkedHashSet()) { normalizeDevelopmentHttpHost(it) }

    init {
        // A cap of 0 or less is not a cap: BaseService's pagination loops run
        // `while (page < maxPages)`, so a non-positive value consumes zero extra
        // pages and silently returns the first page as if it were the whole
        // collection. Checked here rather than only in BasecampClientBuilder so
        // the invariant travels with the field — the builder constructs this
        // config, so `BasecampClient { maxPages = 0 }` fails through this same
        // require. SPEC.md §2 step 5.
        require(maxPages > 0) {
            "maxPages must be > 0, got: $maxPages"
        }
        for (origin in acceptedWebOrigins) {
            val refusal = webOriginRefusal(origin, normalizedDevelopmentHttpHosts)
            require(refusal == null) { "webOrigins entry refused: ${refusal?.reason}" }
        }
    }

    /**
     * Why a [developmentHttpHosts] or [webOrigins] entry is refused: the
     * [entry] as given and a human-readable [reason]. Returned by
     * [developmentHttpHostRefusal] and [webOriginRefusal].
     */
    data class Refusal(val entry: String, val reason: String) {
        override fun toString(): String = "\"$entry\": $reason"
    }

    companion object {
        const val VERSION = "0.66.0"
        const val API_VERSION = "2026-11-29"
        const val DEFAULT_BASE_URL = "https://3.basecampapi.com"
        const val DEFAULT_USER_AGENT = "basecamp-sdk-kotlin/$VERSION (api:$API_VERSION)"
        const val DEFAULT_MAX_RETRIES = 3
        const val DEFAULT_MAX_PAGES = 10_000
        internal const val ENABLE_CACHE_NO_EFFECT =
            "enableCache has no effect: the Kotlin SDK has no ETag store yet. It takes effect when the SDK store lands (#1142); until then, cache in your own HttpClient or request executor."
        val DEFAULT_TIMEOUT: Duration = 30.seconds

        /**
         * Why [entry] is not a valid [developmentHttpHosts] entry, or null when
         * it is one (SPEC.md §9 "Development Hosts"). An entry is a bare host:
         * no scheme, port, path, query, fragment, userinfo or wildcard, not
         * empty, and it must round-trip through the transport's own URL parser
         * as exactly that host, case-insensitively. IPv6 literals are refused
         * (a bracketed host carries a ':').
         *
         * The constructor applies exactly this check to every entry, and
         * throws [IllegalArgumentException] on the first refusal, so an app
         * building the list at run time can filter its candidates with this
         * function and never fail construction.
         */
        @JvmStatic
        fun developmentHttpHostRefusal(entry: String): Refusal? {
            val h = entry.lowercase()
            val malformed = h.isEmpty() ||
                h.any { it <= ' ' || it == '\u007f' || it in "/\\:@*?#%[]" } ||
                parseAbsoluteUrl("http://$h/")?.host?.lowercase() != h
            return if (malformed) Refusal(entry, DEVELOPMENT_HOST_REASON) else null
        }

        /**
         * Why [origin] is not a valid [webOrigins] entry, or null when it is
         * one (SPEC.md §24 "Web Origins"): a scheme and an authority with no
         * path, https unless its host is localhost-class or one of
         * [developmentHttpHosts].
         *
         * [developmentHttpHosts] is the development-host list the config will
         * carry. An entry counts only if [developmentHttpHostRefusal] accepts
         * it, compared case-insensitively, so an app may pass its unfiltered
         * candidate list and get the answer for the config it builds after
         * filtering that list. Defaults to none.
         *
         * The constructor applies exactly this check to every [webOrigins]
         * entry, with its validated [developmentHttpHosts], and throws
         * [IllegalArgumentException] on the first refusal.
         */
        @JvmStatic
        fun webOriginRefusal(origin: String, developmentHttpHosts: Set<String> = emptySet()): Refusal? {
            val devHosts = developmentHttpHosts
                .filter { developmentHttpHostRefusal(it) == null }
                .mapTo(HashSet()) { it.lowercase() }
            return listedOriginRefusal(origin, devHosts)?.let { Refusal(origin, it) }
        }

        private const val DEVELOPMENT_HOST_REASON =
            "must be a bare host (no scheme, port, path, userinfo or wildcard)"
    }
}
