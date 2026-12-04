package com.basecamp.sdk

import io.ktor.client.request.HttpRequestBuilder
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
 *   the SDK never reads, logs or serializes a value — save one: [CachePolicy.Key],
 *   the SDK's own key, the only value it reads (SPEC.md §17). On each request it copies
 *   every value into [HttpRequestBuilder.attributes] under its own key (and the
 *   whole options object under [Key]), so a plugin installed on the app's
 *   [io.ktor.client.HttpClient] reads `request.attributes[MyKey]`.
 * - **headers** are sent on every request the call makes, replacing a
 *   same-named header the SDK did not own. `Authorization`, `User-Agent`,
 *   `Accept` and `Content-Type` (any case) are the SDK's; naming one, a name
 *   that is not an RFC 9110 token, or a value containing a control character
 *   other than HTAB (CR, LF and NUL among them) fails the call with
 *   [BasecampException.Usage] before anything is sent.
 * - **configure** runs on the native [HttpRequestBuilder] of every attempt and
 *   page, after the SDK has set authentication, its own headers, the caller's
 *   headers and the values — so it has the last word, owned headers included.
 *   An exception it throws ends the call as is, unretried.
 *
 * Options never persist past the call they were passed to.
 *
 * ```kotlin
 * val ScreenKey = AttributeKey<String>("Screen")
 *
 * account.projects.list(
 *     requestOptions = RequestOptions.Default.with(ScreenKey, "home"),
 * )
 * // In the app's HttpClient plugin:
 * //   val screen = request.attributes.getOrNull(ScreenKey)
 * ```
 */
class RequestOptions private constructor(
    /** Extra request headers, sent on every request the call makes. */
    val headers: Map<String, String>,
    /** Mutates the native request just before it is sent, on every request the call makes. */
    val configure: (HttpRequestBuilder.() -> Unit)?,
    private val values: Map<AttributeKey<*>, Value<*>>,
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
    val isEmpty: Boolean get() = headers.isEmpty() && configure == null && values.isEmpty()

    /** The value under [key], for the caller's own use; the SDK reads only [CachePolicy.Key]. */
    @Suppress("UNCHECKED_CAST")
    operator fun <T : Any> get(key: AttributeKey<T>): T? = values[key]?.value as T?

    /** A copy carrying [value] under [key], replacing any value already there. */
    fun <T : Any> with(key: AttributeKey<T>, value: T): RequestOptions =
        RequestOptions(headers, configure, values + (key to Value(key, value)))

    /** A copy that also sends header [name] with [value]. */
    fun withHeader(name: String, value: String): RequestOptions =
        RequestOptions(headers + (name to value), configure, values)

    /** A copy whose configure hook is [block], replacing any already set. */
    fun withConfigure(block: HttpRequestBuilder.() -> Unit): RequestOptions =
        RequestOptions(headers, block, values)

    /** Names keys and header names only: values and header values never print. */
    override fun toString(): String =
        "RequestOptions(values=${values.keys.map { it.name }}, headers=${headers.keys}, configure=${configure != null})"

    /**
     * Refuses what the SDK must not send, before any request: an owned header,
     * a header name that is not an RFC 9110 token, or a value carrying CR, LF
     * or NUL. Called once per call, at the operation's entry point.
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
            if (value.any { (it < ' ' && it != '\t') || it == '\u007f' }) {
                throw BasecampException.Usage(
                    "Request option header $name has a value containing a control character (CR, LF, NUL or another)"
                )
            }
        }
    }

    /**
     * Applies the caller's headers and values to [builder], then runs
     * [configure]. Called last in the SDK's request builder, after its own
     * headers, so caller headers replace same-named non-owned ones and
     * [configure] sees the SDK's final request.
     */
    internal fun applyTo(builder: HttpRequestBuilder) {
        if (isEmpty) return
        for ((name, value) in headers) builder.headers[name] = value
        builder.attributes.put(Key, this)
        for (v in values.values) v.putInto(builder.attributes)
        configure?.invoke(builder)
    }

    companion object {
        /** The empty options: a call made with them behaves as one made without. */
        val Default: RequestOptions = RequestOptions()

        /** Options carrying only [value] under [key]: `RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly)`. */
        fun <T : Any> with(key: AttributeKey<T>, value: T): RequestOptions = Default.with(key, value)

        /**
         * The attribute under which each request a call makes carries that
         * call's whole [RequestOptions]. Absent when the call passed [Default].
         */
        val Key: AttributeKey<RequestOptions> = AttributeKey("com.basecamp.sdk.RequestOptions")

        /** The SDK's own headers (SPEC.md §13 "Required Headers"), compared case-insensitively. */
        internal val OWNED_HEADERS = listOf("Authorization", "User-Agent", "Accept", "Content-Type")

        private const val TCHAR_SYMBOLS = "!#$%&'*+-.^_`|~"

        private fun isTokenChar(c: Char): Boolean =
            c in 'a'..'z' || c in 'A'..'Z' || c in '0'..'9' || c in TCHAR_SYMBOLS
    }
}
