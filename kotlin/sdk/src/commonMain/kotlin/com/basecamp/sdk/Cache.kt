package com.basecamp.sdk

import io.ktor.util.AttributeKey
import kotlin.concurrent.Volatile
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * A wire response held by a [ResponseCache] (SPEC.md §17): the bytes and the
 * [STORED_HEADERS] the server sent, before decoding. A stored body is decoded
 * on every use exactly as a fresh one is, so nothing a store holds is an SDK
 * model type and a model change never strands an entry.
 */
class CachedResponse(
    /** The `ETag` the response carried, sent back as `If-None-Match`. */
    val etag: String?,
    /** The `Last-Modified` the response carried, sent back as `If-Modified-Since`. */
    val lastModified: String?,
    /** The body as received. */
    val body: ByteArray,
    /** The [STORED_HEADERS] the response carried: `Link` and `X-Total-Count` among them. */
    val headers: Map<String, List<String>> = emptyMap(),
) {
    override fun equals(other: Any?): Boolean =
        other is CachedResponse && other.etag == etag && other.lastModified == lastModified &&
            other.body.contentEquals(body) && other.headers == headers

    override fun hashCode(): Int =
        ((etag.hashCode() * 31 + lastModified.hashCode()) * 31 + body.contentHashCode()) * 31 + headers.hashCode()

    /** Names sizes and header names only: a body or a validator never prints. */
    override fun toString(): String = "CachedResponse(${body.size} bytes, headers=${headers.keys})"
}

/**
 * Where the SDK keeps wire responses (SPEC.md §17 "ResponseCache INTERFACE").
 *
 * Every entry is keyed by `(partition, url)`. The partition is the client's
 * `cacheIdentity`, or one derived from its credential, so two identities never
 * share an entry and [clear] forgets one identity's entries without touching
 * another's.
 *
 * A store never fails a call: a [get] that throws, or returns an entry with
 * neither validator, is a miss (the SDK removes it); a [set] or [remove] that
 * throws is ignored.
 */
interface ResponseCache {
    /** What is held for [url] in [partition], if anything. */
    suspend fun get(partition: String, url: String): CachedResponse?

    /** Holds [response] for [url] in [partition], replacing whatever was there. */
    suspend fun set(partition: String, url: String, response: CachedResponse)

    /** Forgets what is held for [url] in [partition]. */
    suspend fun remove(partition: String, url: String)

    /** Forgets every entry of [partition], and no other partition's. */
    suspend fun clear(partition: String)

    /** Forgets everything. */
    suspend fun clearAll()

    /**
     * True when entries outlive the process. A client with a persistent store
     * needs a `cacheIdentity`, so the store survives token refresh.
     */
    val persistent: Boolean
}

/**
 * Keeps wire responses for the life of the process; what `enableCache` turns
 * on. Bounded to [maxEntries] across all partitions, evicting the
 * oldest-inserted entry first (FIFO). Safe to share between clients and
 * coroutines.
 */
class InMemoryCache(private val maxEntries: Int = MAX_CACHE_ENTRIES) : ResponseCache {
    init {
        require(maxEntries > 0) { "maxEntries must be > 0, got: $maxEntries" }
    }

    private val mutex = Mutex()
    private val entries = LinkedHashMap<Pair<String, String>, CachedResponse>()

    override val persistent: Boolean get() = false

    override suspend fun get(partition: String, url: String): CachedResponse? =
        mutex.withLock { entries[partition to url] }?.snapshot()

    override suspend fun set(partition: String, url: String, response: CachedResponse) {
        mutex.withLock {
            val key = partition to url
            entries.remove(key)
            entries[key] = response.snapshot()
            while (entries.size > maxEntries) {
                val oldest = entries.keys.iterator()
                oldest.next()
                oldest.remove()
            }
        }
    }

    override suspend fun remove(partition: String, url: String) {
        mutex.withLock { entries.remove(partition to url) }
    }

    override suspend fun clear(partition: String) {
        mutex.withLock { entries.keys.removeAll { it.first == partition } }
    }

    override suspend fun clearAll() {
        mutex.withLock { entries.clear() }
    }

    /**
     * A copy sharing nothing mutable with [this]: a [ByteArray] body, or a
     * header list a caller built as mutable, changed after a [set] or a [get]
     * would otherwise change the held entry, as a disk store's never can.
     */
    private fun CachedResponse.snapshot(): CachedResponse =
        CachedResponse(etag, lastModified, body.copyOf(), headers.mapValues { (_, values) -> values.toList() })

    /** How many entries are held, across every partition. */
    suspend fun size(): Int = mutex.withLock { entries.size }

    companion object {
        /** SPEC.md §17 `MAX_CACHE_ENTRIES`. */
        const val MAX_CACHE_ENTRIES: Int = 1000
    }
}

/**
 * The per-call cache policy (SPEC.md §17 "Cache Policy"), carried as a
 * [RequestOptions] value under [Key] — the only value key the SDK reads.
 * Each value means what the matching RFC 9111 request directive means, one
 * request wide. It has no effect on a request that is not a GET.
 *
 * ```kotlin
 * account.projects.list(requestOptions = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly))
 * ```
 *
 * With no SDK store, a GET under [CacheOnly] or [NetworkOnly] carries
 * `Cache-Control: only-if-cached` or `no-cache` (a caller `Cache-Control`
 * header replaces it), and the transport sees the key with the other values.
 */
enum class CachePolicy {
    /** Revalidate: send the stored validators; a 304 is answered from the store. */
    Default,

    /** `only-if-cached`: answer from the store and send nothing; nothing stored is [BasecampException.CacheMiss]. */
    CacheOnly,

    /** `no-cache`: send no validators, and store what comes back. */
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
 * One emission of [BasecampClient.observe] (SPEC.md §17 "Reactive Reads").
 *
 * [notModified] is true only on a [ObservedSource.Network] emission whose
 * every request was answered 304 from the store, so [value] equals the cached
 * emission's and a redraw can be skipped.
 */
data class Observed<out T>(
    val value: T,
    val source: ObservedSource,
    val notModified: Boolean = false,
)

/**
 * The response headers a store keeps (SPEC.md §17 STORED_HEADERS), compared
 * case-insensitively. An allowlist, so a persistent store never holds
 * `Set-Cookie` or any header nobody reviewed.
 */
internal val STORED_HEADERS: List<String> = listOf(
    "Content-Type", "ETag", "Last-Modified", "Link", "X-Total-Count", "Cache-Control", "Date",
)

internal fun isStoredHeader(name: String): Boolean = STORED_HEADERS.any { it.equals(name, ignoreCase = true) }

/** The prefix of a partition derived from a credential; an explicit `cacheIdentity` may not use it. */
internal const val CREDENTIAL_PARTITION_PREFIX = "credential:"

/** `"credential:" + hex(SHA256(value))[0:16]` (SPEC.md §17 "Partition"). */
internal fun credentialPartition(credential: String): String =
    CREDENTIAL_PARTITION_PREFIX + sha256Hex(credential.encodeToByteArray()).take(16)

/** SHA-256 of [bytes]. */
internal expect fun sha256(bytes: ByteArray): ByteArray

internal fun sha256Hex(bytes: ByteArray): String =
    sha256(bytes).joinToString("") { (it.toInt() and 0xff).toString(16).padStart(2, '0') }

/**
 * Records, for one [BasecampClient.observe] network pass, whether every
 * request it made was answered 304 from the store. A coroutine-context element
 * rather than a [RequestOptions] value, so no caller-visible key exists for it;
 * the cache layer writes it after each request.
 */
internal class ObserveRecorder : AbstractCoroutineContextElement(ObserveRecorder) {
    companion object : CoroutineContext.Key<ObserveRecorder>

    @Volatile private var sawRequest = false
    @Volatile private var sawFresh = false

    fun record(answeredFromStore: Boolean) {
        sawRequest = true
        if (!answeredFromStore) sawFresh = true
    }

    val notModified: Boolean get() = sawRequest && !sawFresh
}
