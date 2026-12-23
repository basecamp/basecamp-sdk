package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.HttpMethod

/**
 * An app executor with a store of its own, for the page-walk tests (SPEC.md
 * §13 "Page walks"): the origin is [send]. A GET under
 * [CachePolicy.CacheOnly] is answered from the store or misses; any other GET
 * goes to the origin, with the stored ETag as If-None-Match, and a 304 is
 * answered with the stored 200 (flagged notModified), refreshing the entry
 * only while it still carries the ETag the request sent (SPEC §17 step 2: a
 * late 304 never writes an older entry back). With [tags] it keeps
 * each request's [PageWalk.tag] by SPEC §13's rule and returns it as
 * [ExecutorResponse.walkTag]; without, it keeps none. A GET carrying
 * `Fresh-After` goes to the origin like any other, and an entry keeps no
 * `Freshness` or `Fresh-After` (SPEC §13 "Reads that carry `Fresh-After`").
 *
 * It does not stage: [StagingStore] is the one that implements
 * [PageWalkStaging]. Not thread-safe; the tests call it from one thread (late-304's
 * overlapping reads are coroutines on the one runBlocking thread).
 */
internal open class TaggingStore(
    private val tags: Boolean = true,
    /** Wrong when false: a bare 304 under a walk keeps the entry's old tag. */
    private val retags: Boolean = true,
    /**
     * Wrong when true: a 304 stores, or a begun walk holds, the entry its
     * request validated even when a newer one was stored since it went out.
     */
    private val late304Unconditional: Boolean = false,
    private val send: suspend (ExecutorRequest) -> ExecutorResponse,
    /** Wrong when true: an entry keeps the response's `Freshness` and `Fresh-After`. */
    private val keepsClaims: Boolean = false,
    /**
     * Wrong when true: a GET carrying `Fresh-After` skips the store (no
     * validator sent, nothing stored), as bc3-ios's allowlisting store did.
     */
    private val skipsFreshAfter: Boolean = false,
) : RequestExecutor {
    class Entry(val response: ExecutorResponse, val tag: String?, val stamp: Long?)

    /** What reads see. */
    val live = mutableMapOf<String, Entry>()

    /** Every request, in order. */
    val requests = mutableListOf<ExecutorRequest>()

    /** The URL of every 304 this store resolved from an entry, in order. */
    val revalidated = mutableListOf<String>()

    /** The held writes of each begun walk, and its begin stamp. */
    protected class Held(val stamp: Long) {
        val entries = mutableMapOf<String, Entry>()
    }

    protected val held = linkedMapOf<String, Held>()

    override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
        requests.add(request)
        val get = request.method == HttpMethod.Get
        val policy = request.requestOptions[CachePolicy.Key] ?: CachePolicy.Default
        if (get && policy == CachePolicy.CacheOnly) {
            val hit = live[request.url] ?: throw ExecutorException.CacheMiss()
            return ExecutorResponse(hit.response.status, hit.response.headers, hit.response.body, walkTag = hit.tag)
        }
        if (get && skipsFreshAfter && request.headers["Fresh-After"] != null) return send(request)
        val stored = live[request.url]
        val etag = stored?.response?.headers?.get("ETag")
        val sent = if (get && etag != null) {
            ExecutorRequest(
                request.operation, request.method, request.url,
                Headers.build { appendAll(request.headers); set("If-None-Match", etag) },
                request.body, request.idempotent, request.requestOptions, request.retryPolicy,
            )
        } else {
            request
        }
        val response = send(sent)
        if (!get) return response
        val walk = if (tags) request.requestOptions[PageWalk.Key] else null
        when (response.status) {
            // A store never keeps a stale answer, nor one the server marked
            // no-store (SPEC §13 "Read-Your-Writes Tokens").
            in 200..299 -> if (storable(response)) {
                write(request.url, walk, Entry(if (keepsClaims) response else withoutClaims(response), walk?.tag, null))
            }
            304 -> if (stored != null) {
                revalidated.add(request.url)
                // A bare 304 under a walk retags; outside one it keeps the tag
                // unless it changed what the entry answers with.
                val changed = response.headers["ETag"]?.let { it != etag } ?: false
                val tag = (if (retags) walk?.tag else null) ?: stored.tag.takeUnless { changed }
                // It refreshes the entry it validated only while that entry is
                // still the one stored; otherwise it answers from the entry it
                // validated, and stores or holds nothing.
                val current = live[request.url]?.response?.headers?.get("ETag") == etag
                if (current || late304Unconditional) write(request.url, walk, Entry(stored.response, tag, null))
                return ExecutorResponse(200, stored.response.headers, stored.response.body, notModified = true)
            }
            401, 403, 404, 410 -> remove(request.url)
        }
        return response
    }

    private fun storable(response: ExecutorResponse): Boolean =
        !response.headers["Freshness"].equals("stale", ignoreCase = true) &&
            response.headers.getAll("Cache-Control").orEmpty().flatMap { it.split(',') }
                .none { it.trim().equals("no-store", ignoreCase = true) }

    /** [response] without the headers a store never keeps: `Freshness` and `Fresh-After`. */
    private fun withoutClaims(response: ExecutorResponse): ExecutorResponse = ExecutorResponse(
        response.status,
        Headers.build {
            response.headers.forEach { name, values ->
                if (!name.equals("Freshness", true) && !name.equals("Fresh-After", true)) appendAll(name, values)
            }
        },
        response.body, response.url, response.notModified, response.walkTag,
    )

    /** A write: held when [walk] was begun on this store, else live at once. */
    private fun write(url: String, walk: PageWalk?, entry: Entry) {
        val holding = walk?.let { held[it.id] }
        if (holding != null) holding.entries[url] = entry else live[url] = entry
    }

    /** A removal applies at once and drops [url] from every held walk. */
    protected open fun remove(url: String) {
        live.remove(url)
        for (h in held.values) h.entries.remove(url)
    }
}

/**
 * [TaggingStore] that stages walks ([PageWalkStaging]), holding up to
 * [capacity] walks (the oldest is forgotten). [mode] breaks one rule, for the
 * conformance tests that must catch it.
 */
internal class StagingStore(
    private val mode: Mode = Mode.Correct,
    private val capacity: Int = 8,
    late304Unconditional: Boolean = false,
    keepsClaims: Boolean = false,
    skipsFreshAfter: Boolean = false,
    send: suspend (ExecutorRequest) -> ExecutorResponse,
) : TaggingStore(true, true, late304Unconditional, send, keepsClaims, skipsFreshAfter), PageWalkStaging {
    enum class Mode {
        Correct,

        /** Wrong: a commit overwrites whatever is live, so the walk that finishes last stands. */
        CommitsInFinishOrder,

        /** Wrong: a removal leaves held writes, so a commit brings the entry back. */
        Resurrects,

        /** Wrong: writes go live at once, though begun. */
        WritesThrough,
    }

    private var stamps = 0L

    /** Every begin and finish, in order: "begin W", "commit W", "abandon W". */
    val calls = mutableListOf<String>()

    override suspend fun beginWalk(id: String) {
        calls.add("begin $id")
        if (mode == Mode.WritesThrough) return
        held[id] = Held(++stamps)
        while (held.size > capacity) held.remove(held.keys.first())
    }

    override suspend fun finishWalk(id: String, commit: Boolean) {
        calls.add((if (commit) "commit " else "abandon ") + id)
        val h = held.remove(id) ?: return
        if (!commit) return
        for ((url, entry) in h.entries) {
            val current = live[url]?.stamp
            if (mode != Mode.CommitsInFinishOrder && current != null && current > h.stamp) continue
            live[url] = Entry(entry.response, entry.tag, h.stamp)
        }
    }

    override fun remove(url: String) {
        if (mode == Mode.Resurrects) live.remove(url) else super.remove(url)
    }
}
