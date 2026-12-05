package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.util.AttributeKey
import kotlin.concurrent.Volatile
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext

/**
 * The per-call cache policy (SPEC.md §13 "Cache Policy and Reactive Reads"),
 * carried as a [RequestOptions] value under [Key] — the only value key the SDK
 * reads. Each value means what the matching RFC 9111 request directive means,
 * one request wide. It has no effect on a request that is not a GET.
 *
 * ```kotlin
 * account.projects.list(requestOptions = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly))
 * ```
 *
 * With no SDK store, a GET under [CacheOnly] or [NetworkOnly] carries
 * `Cache-Control: only-if-cached` or `no-cache` (a caller `Cache-Control`
 * header replaces it), and the transport — or an app executor — sees the key
 * with the other values.
 */
enum class CachePolicy {
    /** Revalidate: send the stored validators; a 304 is answered from the store. */
    Default,

    /** `only-if-cached`: answer from the store and send nothing; nothing stored is [BasecampException.CacheMiss]. */
    CacheOnly,

    /**
     * `no-cache` (RFC 9111 §5.2.1.4): go to the origin before using anything
     * stored; validators may be sent and a 304 confirms what is stored; store
     * what comes back. A GET's policy only: a non-GET is sent with default.
     */
    NetworkOnly,
    ;

    companion object {
        /** The [RequestOptions] key the SDK reads the policy from. */
        val Key: AttributeKey<CachePolicy> = AttributeKey("com.basecamp.sdk.CachePolicy")
    }
}

/** Where an [Observed] value came from. */
enum class ObservedSource { Cache, Network }

/**
 * One emission of [BasecampClient.observe] (SPEC.md §13 "Reactive Reads").
 *
 * [notModified] is true only on a [ObservedSource.Network] emission whose
 * every GET was a revalidation, so [value] equals the cached emission's and a
 * redraw can be skipped. With no SDK store that means every one came back from
 * an app executor 2xx with [ExecutorResponse.notModified] set (SPEC.md §13
 * "Revalidated responses"): one fresh answer, or an executor that leaves the
 * flag false, makes it false, as does a read that sent nothing.
 */
data class Observed<out T>(
    val value: T,
    val source: ObservedSource,
    val notModified: Boolean = false,
)

/**
 * One emission of [BasecampClient.observePages] (SPEC.md §13 "Reactive Reads").
 *
 * [pages] are in order from the first page. On a [ObservedSource.Cache]
 * emission they are the stored prefix of the list, and [complete] says whether
 * the last of them had no next page; on the [ObservedSource.Network] emission
 * they are the walk from the first page, and [complete] says the same of its
 * last page: false when the client's `maxPages` stopped the walk short of the
 * end (SPEC.md §8 truncation), so a caller reconciling on [complete] never
 * drops what it did not read.
 *
 * [notModified] is [Observed.notModified]'s rule over the network walk: true
 * when every page's request was a revalidation. Always false on a
 * [ObservedSource.Cache] emission.
 */
data class ObservedPages<T>(
    val pages: List<Page<T>>,
    val source: ObservedSource,
    val complete: Boolean,
    val notModified: Boolean = false,
)

/**
 * The `Cache-Control` a GET carries for [policy] when the client has no SDK
 * store (SPEC.md §13 "No SDK store"), or null for none.
 */
internal fun cacheControlFor(policy: CachePolicy?): String? = when (policy) {
    CachePolicy.CacheOnly -> "only-if-cached"
    CachePolicy.NetworkOnly -> "no-cache"
    else -> null
}

/**
 * Whether request [headers] carry the `only-if-cached` directive (RFC 9111
 * §5.2.1.7), read as a token: case-insensitive, from any comma-separated
 * `Cache-Control` field. A 504 answering such a request is `cache_miss`
 * (SPEC.md §6 step 10) and is never retried.
 */
internal fun carriesOnlyIfCached(headers: Headers): Boolean =
    headers.getAll(HttpHeaders.CacheControl).orEmpty()
        .flatMap { it.split(",") }
        .any { it.substringBefore("=").trim().equals("only-if-cached", ignoreCase = true) }

/**
 * Records, for one [BasecampClient.observe] or [BasecampClient.observePages]
 * network pass, whether every GET it made was a revalidation: under an app
 * executor, a 2xx with [ExecutorResponse.notModified] set (SPEC.md §13
 * "Revalidated responses"). A coroutine-context element rather than a
 * [RequestOptions] value, so no caller-visible key exists for it; the request
 * path writes it after each GET.
 */
internal class ObserveRecorder(
    private val counting: Boolean = true,
) : AbstractCoroutineContextElement(ObserveRecorder) {
    companion object : CoroutineContext.Key<ObserveRecorder> {
        /**
         * Installed around an app executor's `execute`, so a client the
         * executor uses inside it records nothing into the outer pass: what
         * the pass counts is the response the executor returns, flag and all.
         */
        val Detached = ObserveRecorder(counting = false)
    }

    @Volatile private var sawRequest = false
    @Volatile private var sawFresh = false

    fun record(revalidated: Boolean) {
        if (!counting) return
        sawRequest = true
        if (!revalidated) sawFresh = true
    }

    val notModified: Boolean get() = sawRequest && !sawFresh
}
