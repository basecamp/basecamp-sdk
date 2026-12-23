package com.basecamp.sdk

import io.ktor.client.request.HttpRequestBuilder
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.URLBuilder
import io.ktor.util.AttributeKey
import io.ktor.util.Attributes

/**
 * Per-call request options (SPEC.md §13 "Per-Call Request Options"): what a
 * caller attaches to one call for its own transport to read.
 *
 * Every generated operation takes a trailing
 * `requestOptions: RequestOptions = RequestOptions.Default`, and the SDK carries
 * the options, unread, to every request that call makes — each retry attempt
 * and every page of a walk.
 *
 * - **values** are opaque. Keys are Ktor [AttributeKey]s the caller defines;
 *   the SDK never reads, logs or serializes a value. On each request it copies
 *   every value into [HttpRequestBuilder.attributes] under its own key (and the
 *   whole options object under [Key]), so a plugin installed on the app's
 *   [io.ktor.client.HttpClient] reads `request.attributes[MyKey]`.
 * - **headers** are sent on every request the call makes, replacing a
 *   same-named header the SDK did not own. `Authorization`, `User-Agent`,
 *   `Accept` and `Content-Type` (any case) are the SDK's; naming one, two
 *   names that differ only by case, a name that is not an RFC 9110 token, or
 *   a value containing a control character other than HTAB (CR, LF and NUL
 *   among them) fails the call with [BasecampException.Usage] before anything
 *   is sent.
 * - **configure** runs on the native [HttpRequestBuilder] of every attempt and
 *   page, after the SDK has set authentication, its own headers, the caller's
 *   headers and the values — so it has the last word, owned headers included.
 *   It may change anything but the request's origin (scheme, host, port), its
 *   method and its `Idempotency-Key`: the request already carries the
 *   credential, retry eligibility was decided for the method, and the key is
 *   the SDK's (SPEC.md §13 "Idempotency Keys"; a caller who wants their own
 *   passes it in [headers]). A configure that moves the origin, changes the
 *   method, or adds, removes or changes the key fails the call with
 *   [BasecampException.Usage] before that request is sent; on a retry, the
 *   call ends there and nothing more is sent. An exception it throws ends the
 *   call as is, unretried.
 *
 * Options never persist past the call they were passed to.
 *
 * ```kotlin
 * val CachePolicyKey = AttributeKey<CachePolicy>("CachePolicy")
 *
 * account.projects.list(
 *     requestOptions = RequestOptions.Default.with(CachePolicyKey, CachePolicy.CacheThenNetwork),
 * )
 * // In the app's HttpClient plugin:
 * //   val policy = request.attributes.getOrNull(CachePolicyKey)
 * ```
 */
class RequestOptions private constructor(
    /** Extra request headers, sent on every request the call makes. */
    val headers: Map<String, String>,
    /** Mutates the native request just before it is sent, on every request the call makes. */
    val configure: (HttpRequestBuilder.() -> Unit)?,
    private val values: Map<AttributeKey<*>, Value<*>>,
    /**
     * The page of a walk the SDK itself is making (SPEC.md §13 "Page walks"),
     * held off [values] so no caller can set it: [forMethod] puts it under
     * [PageWalk.Key] on a GET that is not cache-only, and removes any value a
     * caller put there.
     */
    internal val walk: PageWalk? = null,
) {
    constructor(
        headers: Map<String, String> = emptyMap(),
        configure: (HttpRequestBuilder.() -> Unit)? = null,
    ) : this(headers.toMap(), configure, emptyMap())

    private class Value<T : Any>(val key: AttributeKey<T>, val value: T) {
        fun putInto(attributes: Attributes) = attributes.put(key, value)
    }

    /** The keys of the values this carries. */
    val keys: Set<AttributeKey<*>> get() = values.keys

    /** True when nothing is attached: the default, which changes nothing about a call. */
    val isEmpty: Boolean get() = headers.isEmpty() && configure == null && values.isEmpty() && walk == null

    /** The value under [key], for the caller's own use; the SDK never calls this. */
    @Suppress("UNCHECKED_CAST")
    operator fun <T : Any> get(key: AttributeKey<T>): T? = values[key]?.value as T?

    /** A copy carrying [value] under [key], replacing any value already there. */
    fun <T : Any> with(key: AttributeKey<T>, value: T): RequestOptions =
        RequestOptions(headers, configure, values + (key to Value(key, value)), walk)

    /** A copy that also sends header [name] with [value]. */
    fun withHeader(name: String, value: String): RequestOptions =
        RequestOptions(headers + (name to value), configure, values, walk)

    /**
     * A copy sending header [name] as [value] alone: any header of the
     * caller's whose name differs from it only by case is dropped, so the
     * request carries one, not two that disagree.
     */
    internal fun replacingHeader(name: String, value: String): RequestOptions =
        RequestOptions(headers.filterKeys { !it.equals(name, ignoreCase = true) } + (name to value), configure, values, walk)

    /** A copy whose configure hook is [block], replacing any already set. */
    fun withConfigure(block: HttpRequestBuilder.() -> Unit): RequestOptions =
        RequestOptions(headers, block, values, walk)

    /** A copy marking its GETs as page [walk] of the SDK's own walk, or as no walk's when null. */
    internal fun withWalk(walk: PageWalk?): RequestOptions =
        if (walk == this.walk) this else RequestOptions(headers, configure, values, walk)

    /**
     * True when a call may share the client's caches (the Campfire index
     * recordings summaries discover through, SPEC.md Appendix F): no value but
     * a default [CachePolicy], no [configure], and no caller `Cache-Control`.
     * An app executor can route a call to another identity on a value, a
     * configure can replace the credential, and a policy or Cache-Control
     * changes what a cache beneath may answer, so a read made under any of
     * them is not every caller's to reuse. Other headers share the cache.
     */
    internal val sharesClientCaches: Boolean
        get() = configure == null &&
            headers.keys.none { it.equals(HttpHeaders.CacheControl, ignoreCase = true) } &&
            values.keys.all { it == CachePolicy.Key } &&
            (this[CachePolicy.Key] ?: CachePolicy.Default) == CachePolicy.Default

    /**
     * The options for the read an `edit` composite makes before its write
     * (SPEC.md §18 rule 7): the caller's headers, values and configure, but the
     * cache policy forced to [CachePolicy.NetworkOnly] and `Cache-Control:
     * no-cache` replacing any caller Cache-Control, so no cache beneath can
     * hand the callback a stale record to decide from.
     */
    internal fun forEditRead(): RequestOptions = validate().let { RequestOptions(
        headers.filterKeys { !it.equals(HttpHeaders.CacheControl, ignoreCase = true) } +
            (HttpHeaders.CacheControl to "no-cache"),
        configure,
        values + (CachePolicy.Key to Value(CachePolicy.Key, CachePolicy.NetworkOnly)),
    ) }

    /**
     * These options as a request with [method] sees them: a cache policy is a
     * GET's (SPEC §13), so on any other method a non-default policy is
     * replaced with [CachePolicy.Default], for an app executor and in the
     * default stack's request attributes alike. [PageWalk.Key] carries the
     * SDK's own [walk] on a GET that is not cache-only, and nothing anywhere
     * else, whatever the caller put there (SPEC §13 "Page walks"). [built]:
     * these are an [ExecutorRequest]'s options, already decided (the request
     * [DefaultExecutor] is handed), so a [PageWalk.Key] value there stays.
     */
    internal fun forMethod(method: HttpMethod, built: Boolean = false): RequestOptions {
        val policy = this[CachePolicy.Key]
        var sent = if (built) values else values - PageWalk.Key
        if (method != HttpMethod.Get && policy != null && policy != CachePolicy.Default) {
            sent = sent + (CachePolicy.Key to Value(CachePolicy.Key, CachePolicy.Default))
        }
        if (method == HttpMethod.Get && walk != null && policy != CachePolicy.CacheOnly) {
            sent = sent + (PageWalk.Key to Value(PageWalk.Key, walk))
        }
        return if (sent == values && walk == null) this else RequestOptions(headers, configure, sent)
    }

    /** Names keys and header names only: values and header values never print. */
    override fun toString(): String =
        "RequestOptions(values=${values.keys.map { it.name }}, headers=${headers.keys}, configure=${configure != null})"

    /**
     * Refuses what the SDK must not send, before any request: an owned header,
     * two header names that differ only by ASCII case (which one would win is
     * map order, not the caller's intent), a header name that is not an RFC
     * 9110 token, or a value carrying CR, LF or NUL. Called once per call, at
     * the operation's entry point.
     *
     * Values are held to RFC 9110's field-value, which admits no control
     * character but HTAB: a wider set than the CR, LF and NUL SPEC §13 names,
     * because Ktor's own header builder refuses the rest too, and a value it
     * would refuse mid-request is refused here instead, as a usage error
     * before anything is sent.
     */
    internal fun validate() {
        for ((name, value) in headers) {
            if (name.isEmpty() || !name.all(::isTokenChar)) {
                throw BasecampException.Usage(
                    "Request option header name is not a valid HTTP token: " +
                        BasecampException.truncateMessage(name.filter { it.code in 0x20..0x7e })
                )
            }
            if (OWNED_HEADERS.any { it.equals(name, ignoreCase = true) }) {
                throw BasecampException.Usage(
                    "Request option header $name is owned by the SDK and cannot be set per call"
                )
            }
            if (TRANSPORT_HEADERS.any { it.equals(name, ignoreCase = true) }) {
                throw BasecampException.Usage(
                    "Request option header $name is managed by the HTTP transport (framing or routing) and cannot be set per call"
                )
            }
            if (value.any { (it < ' ' && it != '\t') || it == '\u007f' }) {
                throw BasecampException.Usage(
                    "Request option header $name has a value containing a control character (CR, LF, NUL or another)"
                )
            }
            // SPEC §13 "Idempotency Keys": a caller's key is sent exactly as
            // given, quoted or bare. Refused, on any request before anything is
            // sent, only when no header can carry it whole.
            if (name.equals(IdempotencyKeys.HEADER, ignoreCase = true) && !IdempotencyKeys.isSendable(value)) {
                throw BasecampException.Usage(
                    "Request option header $name must be 1 to ${IdempotencyKeys.MAX_KEY_LENGTH} printable ASCII " +
                        "characters (0x20-0x7E)"
                )
            }
        }
        // Names are tokens by now, so lowercase() folds ASCII case only.
        headers.keys.groupBy { it.lowercase() }.values.firstOrNull { it.size > 1 }?.let { names ->
            throw BasecampException.Usage(
                "Request option headers ${names.joinToString(" and ")} differ only by case; set one of them"
            )
        }
    }

    /**
     * Applies the caller's headers and values to [builder], then runs
     * [configure]. Called last in the SDK's request builder, after its own
     * headers, so caller headers replace same-named non-owned ones and
     * [configure] sees the SDK's final request. [applyHeaders] false skips the
     * headers: on the executor path they already sit in the request's headers,
     * where a wrapper may have replaced them.
     *
     * The request already carries the credential when [configure] runs, so a
     * configure that moves it to another origin (scheme, host or port) is
     * refused as [BasecampException.Usage] and the request is never sent; so
     * is one that changes the method, or adds, removes or changes the
     * `Idempotency-Key` (SPEC §13 "Idempotency Keys").
     */
    internal fun applyTo(builder: HttpRequestBuilder, applyHeaders: Boolean = true) {
        if (isEmpty) return
        val sent = forMethod(builder.method, built = !applyHeaders)
        if (applyHeaders) for ((name, value) in headers) builder.headers[name] = value
        builder.attributes.put(Key, sent)
        for (v in sent.values.values) v.putInto(builder.attributes)
        configure?.let { block ->
            val before = originOf(builder.url)
            val method = builder.method
            // Headers compare names case-insensitively, so this is the key in
            // any case; absent (null) is a value too. Copied: the builder's
            // getAll is its live list, which a `set` in the hook rewrites.
            val key = builder.headers.getAll(IdempotencyKeys.HEADER)?.toList()
            block(builder)
            if (originOf(builder.url) != before) {
                throw BasecampException.Usage(
                    "Request options configure changed the request's origin; it may change anything but the scheme, host and port, the method and the Idempotency-Key"
                )
            }
            // Retry eligibility and the cache were decided for this method: a
            // GET's retries applied to a write would repeat it when a response is lost.
            if (builder.method != method) {
                throw BasecampException.Usage("Request options configure may not change the request's method")
            }
            // The key is the SDK's as the method is (SPEC §13 "Idempotency
            // Keys"): every attempt sent carries the key the SDK set, so no
            // retry, probe or resend has to ask which key an attempt sent.
            if (builder.headers.getAll(IdempotencyKeys.HEADER)?.toList() != key) {
                throw BasecampException.Usage("Request options configure may not add, remove or change the Idempotency-Key")
            }
        }
    }

    companion object {
        /** The empty options: a call made with them behaves as one made without. */
        val Default: RequestOptions = RequestOptions()

        /** Options carrying only [value] under [key]: `RequestOptions.with(CachePolicyKey, policy)`. */
        fun <T : Any> with(key: AttributeKey<T>, value: T): RequestOptions = Default.with(key, value)

        /**
         * The attribute under which each request a call makes carries that
         * call's whole [RequestOptions]. Absent when the call passed [Default].
         */
        val Key: AttributeKey<RequestOptions> = AttributeKey("com.basecamp.sdk.RequestOptions")

        /** The SDK's own headers (SPEC.md §13 "Required Headers"), compared case-insensitively. */
        internal val OWNED_HEADERS = listOf("Authorization", "User-Agent", "Accept", "Content-Type")

        /**
         * SPEC §13 "Transport headers": framing and routing are the
         * transport's. One list in every SDK, whatever a given engine would
         * let through: one that refuses a name mid-send fails as a network
         * error that is retried, and one that sends it lets a caller reframe
         * or reroute the request.
         */
        internal val TRANSPORT_HEADERS = listOf(
            "Host", "Content-Length", "Transfer-Encoding", "Connection", "Keep-Alive", "Upgrade", "Expect", "TE", "Trailer",
        )

        /** Scheme, host and effective port, compared case-insensitively where the URL is. */
        private fun originOf(url: URLBuilder): Triple<String, String, Int> {
            val protocol = url.protocol
            val port = if (url.port == 0) protocol.defaultPort else url.port
            return Triple(protocol.name.lowercase(), url.host.lowercase(), port)
        }

        private const val TCHAR_SYMBOLS = "!#$%&'*+-.^_`|~"

        private fun isTokenChar(c: Char): Boolean =
            c in 'a'..'z' || c in 'A'..'Z' || c in '0'..'9' || c in TCHAR_SYMBOLS
    }
}
