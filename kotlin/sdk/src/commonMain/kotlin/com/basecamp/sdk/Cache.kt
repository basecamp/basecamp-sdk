package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.util.AttributeKey
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.withContext
import kotlin.concurrent.Volatile
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext

/**
 * The per-call cache policy (SPEC.md §13 "Cache Policy and Reactive Reads"),
 * carried as a [RequestOptions] value under [Key]. It, [PageWalk.Key] and
 * [FreshnessMode.Key] are the only value keys the SDK reads. Each value means what the matching RFC
 * 9111 request directive means, one request wide. It has no effect on a request that is not a GET.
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
 * Whether a request is cache-only (SPEC.md §13 "Cache Policy and Reactive
 * Reads"), judged as it was sent: a GET or HEAD under its options'
 * [CachePolicy.CacheOnly], or carrying `Cache-Control: only-if-cached` on its
 * [sent] headers, whatever put it there (the policy, the caller's header, a
 * `configure` hook). Its answer came from a store: it captures no token, says
 * nothing about key support and never confirms `require`. A write is never
 * cache-only, whatever its headers say: it reached the origin, so its answer's
 * token and key support count. The one judgment every one of those reads.
 */
internal fun isCacheOnly(method: HttpMethod, requestOptions: RequestOptions?, sent: Headers): Boolean =
    (method == HttpMethod.Get || method == HttpMethod.Head) &&
        (requestOptions?.get(CachePolicy.Key) == CachePolicy.CacheOnly || carriesOnlyIfCached(sent))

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

/**
 * One page of a page walk (SPEC.md §13 "Page walks"): a request option under
 * [Key] that marks a request as page [page] of the read [id], so a store can
 * keep [tag] with what it stores and never join two reads' pages.
 *
 * The SDK sets it, never the caller: on the network pass of
 * [BasecampClient.observePages] and on a paginated `list` that reads every
 * page (no page selected, no item cap) on a GET that is not
 * [CachePolicy.CacheOnly], under an app executor. Every other request has the
 * key removed, whatever the caller set. An app executor reads it from
 * [ExecutorRequest.requestOptions]: store [tag] with what the request stores
 * or refreshes (a bare 304 included), and return the stored tag as
 * [ExecutorResponse.walkTag] on a cache-only answer.
 */
class PageWalk(
    /** Fresh per walk (a UUID); never contains "/". */
    val id: String,
    /** 1 for the first page, k for the k-th. */
    val page: Int,
) {
    init {
        require(id.isNotEmpty() && '/' !in id) { "A page walk's id is non-empty and never contains '/'" }
        require(page >= 1) { "A page walk's page is 1 or more, not $page" }
    }

    /** `id/page`, in decimal: what a store keeps. */
    val tag: String get() = "$id/$page"

    override fun equals(other: Any?): Boolean = other is PageWalk && other.id == id && other.page == page

    override fun hashCode(): Int = id.hashCode() * 31 + page

    override fun toString(): String = "PageWalk($tag)"

    companion object {
        /** The [RequestOptions] key a walk's page requests carry their [PageWalk] under. */
        val Key: AttributeKey<PageWalk> = AttributeKey("com.basecamp.sdk.PageWalk")

        /** A fresh walk id: a random (version 4) UUID, which carries no "/". */
        internal fun newId(): String {
            val bytes = kotlin.random.Random.nextBytes(16)
            bytes[6] = ((bytes[6].toInt() and 0x0f) or 0x40).toByte()
            bytes[8] = ((bytes[8].toInt() and 0x3f) or 0x80).toByte()
            val hex = bytes.joinToString("") { (it.toInt() and 0xff).toString(16).padStart(2, '0') }
            return "${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-" +
                "${hex.substring(16, 20)}-${hex.substring(20)}"
        }

        /**
         * The walk id of a first page's [tag] (`W/1`), or null when the tag is
         * none or names another page.
         */
        internal fun firstPageWalkId(tag: String?): String? {
            if (tag == null) return null
            val slash = tag.indexOf('/')
            return if (slash > 0 && tag.substring(slash + 1) == "1") tag.substring(0, slash) else null
        }
    }
}

/**
 * Records, for one read of an [BasecampClient.observePages] cache pass, the
 * walk tag of the GET it made (SPEC.md §13 "Page walks"): under an app
 * executor, [ExecutorResponse.walkTag] of a 2xx. A read that made no GET, or
 * more than one, or whose GET failed, has no tag. A coroutine-context element,
 * as [ObserveRecorder] is, with a [Detached] instance installed around an app
 * executor's `execute`.
 */
internal class WalkTagRecorder(
    private val counting: Boolean = true,
) : AbstractCoroutineContextElement(WalkTagRecorder) {
    companion object : CoroutineContext.Key<WalkTagRecorder> {
        /** Installed around an app executor's `execute`, so a client it uses inside records nothing here. */
        val Detached = WalkTagRecorder(counting = false)
    }

    /** The answers so far and the last one's tag, updated as one: a page read may make its GETs in parallel. */
    private val seen = MutableStateFlow(0 to null as String?)

    /** One GET's outcome: the 2xx's tag (an empty one is none), or null for none or a failure. */
    fun record(tag: String?) {
        if (!counting) return
        seen.update { (answers, _) -> answers + 1 to tag?.takeIf { it.isNotEmpty() } }
    }

    /** The tag, when exactly one GET was answered. */
    val tag: String? get() = seen.value.let { (answers, tag) -> if (answers == 1) tag else null }
}

/**
 * Runs [walk], one page walk with id [id], on a store that stages walks when
 * [staging] is not null (SPEC.md §13 "Page walks"): `beginWalk` first, then
 * exactly one `finishWalk`, before [walk]'s result is used: commit when it
 * returned, abandon when it failed or was cancelled. Both finishes run under
 * [NonCancellable], so a cancelled walk still ends and a commit is never cut
 * off halfway. Anything either call throws is ignored, short of this
 * coroutine's own cancellation during the begin: neither may fail.
 */
internal suspend fun <T> stagedWalk(staging: PageWalkStaging?, id: String, walk: suspend () -> T): T {
    if (staging == null) return walk()
    var ended = false
    try {
        try {
            staging.beginWalk(id)
        } catch (_: Exception) {
            currentCoroutineContext().ensureActive()
        }
        return walk().also { ended = true }
    } finally {
        withContext(NonCancellable) {
            try {
                staging.finishWalk(id, commit = ended)
            } catch (_: Exception) {
                // Never fails (SPEC §13 "Page walks"); the walk's own outcome is what surfaces.
            }
        }
    }
}
