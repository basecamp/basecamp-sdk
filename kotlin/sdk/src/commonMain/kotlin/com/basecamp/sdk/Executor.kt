package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.utils.io.ByteReadChannel

/**
 * The seam above the SDK's retry, auth and cache loop (SPEC.md §13 "Request
 * Executor"). Generated operations describe the request; the executor decides
 * how to send it.
 *
 * A client built with no executor uses the SDK's own stack, unchanged. A
 * client built with one (`BasecampClient { executor = … }`) sends every API
 * request through it, exactly once per call (per page of a walk), and the SDK's
 * own policy steps aside: no Authorization, no retry, no cache, no redirect
 * policy. Hooks still fire, once per [execute], with attempt 1.
 *
 * Outcomes: return an [ExecutorResponse] for any final status the server
 * answered, 200 to 599 (a 401, a 429 and a 503 included, mapped by SPEC §6;
 * a 1xx or a number outside that range is refused with
 * [BasecampException.Usage]); throw
 * [ExecutorException.CacheMiss] for an `only-if-cached` read you cannot answer,
 * [ExecutorException.Timeout] when you gave up waiting; let
 * [kotlin.coroutines.cancellation.CancellationException] propagate. Any other
 * exception is your own failure in your own vocabulary, and reaches the caller
 * (and onRequestEnd) as the instance you threw, unwrapped (SPEC §13 "The
 * executor's own errors are the app's"); a [BasecampException] passes as
 * itself. A download's first hop is the exception: any failure there surfaces
 * as a fixed [BasecampException.Network], since its URL may carry a signature.
 *
 * [DefaultExecutor] is the SDK's own stack behind this interface, for an app
 * that wants to wrap it rather than replace it.
 */
fun interface RequestExecutor {
    suspend fun execute(request: ExecutorRequest): ExecutorResponse

    /**
     * Whether this executor calls a stream body's [RequestBody.onProgress] as
     * bytes go out (SPEC §13). False unless it says so; the SDK never assumes
     * progress fires, and a caller showing progress reads
     * [com.basecamp.sdk.BasecampClient.supportsUploadProgress] and shows an
     * indeterminate state otherwise.
     */
    val supportsUploadProgress: Boolean get() = false
}

/**
 * One request, as the SDK built it (SPEC.md §13 "ExecutorRequest").
 *
 * [headers] carries User-Agent, Accept, Content-Type (when there is a body),
 * the `Cache-Control` the call's [CachePolicy] implies, and the caller's
 * validated headers. Never Authorization: the executor authenticates.
 *
 * [headers] is the complete set: set each one on the outgoing request,
 * replacing any value your own stack would add under the same name (an
 * interceptor that appends a User-Agent or Accept doubles the header). Add
 * headers of your own, such as Authorization, freely.
 */
class ExecutorRequest(
    /** What the call is (SPEC §12). */
    val operation: OperationInfo,
    /** The method the SDK built; never changed after this point. */
    val method: HttpMethod,
    /** Absolute, on the API origin (a walk's next page: same-origin by SPEC §8). */
    val url: String,
    val headers: Headers,
    /** The body, or null. JSON bodies are [RequestBody.Source.Bytes]. */
    val body: RequestBody?,
    /** Whether resending after a lost answer is safe (SPEC §7's method set or the operation's idempotent trait). */
    val idempotent: Boolean,
    /** The call's options, values untouched. Read [CachePolicy.Key] here for the call's cache policy. */
    val requestOptions: RequestOptions,
    /**
     * The operation's own retry policy (SPEC §7), read-only: what the default
     * stack would do. The SDK never retries under an app executor; an executor
     * that wants the SDK's behaviour honours this rather than guessing.
     *
     * Every request the SDK builds carries the operation's policy. A request
     * built by hand without one carries [RetryPolicy.OPERATION_DEFAULT], which
     * [DefaultExecutor] resolves to the operation's declared policy (SPEC §14's
     * set for a download's hop 1, the client default outside an operation),
     * never to none. To send once, pass a policy with maxAttempts 1.
     */
    val retryPolicy: RetryPolicy = RetryPolicy.OPERATION_DEFAULT,
) {
    /** Names the method and the URL's origin and path only: a query can carry a signature. */
    override fun toString(): String = "ExecutorRequest(${operation.operation}, ${method.value} ${displayUrl(url)})"
}

/**
 * An operation's retry policy (SPEC.md §7), as [ExecutorRequest.retryPolicy]
 * carries it. A Retry-After on a retried status replaces the computed delay;
 * one past [RETRY_AFTER_CEILING_SECONDS] is not waited out, and the response
 * comes back as it came.
 */
class RetryPolicy(
    /** Total attempts, the first included: 1 when the request is not retry-eligible. */
    val maxAttempts: Int,
    /** The statuses the default stack retries. */
    val retryOn: Set<Int>,
    /** The base of the backoff. */
    val baseDelayMs: Long,
    val backoff: Backoff,
) {
    enum class Backoff {
        Exponential, Linear, Constant;

        internal companion object {
            fun from(name: String?): Backoff = when (name?.lowercase()) {
                "linear" -> Linear
                "constant" -> Constant
                else -> Exponential
            }
        }
    }

    override fun toString(): String =
        "RetryPolicy(maxAttempts=$maxAttempts, retryOn=$retryOn, baseDelayMs=$baseDelayMs, backoff=$backoff)"

    companion object {
        /** One attempt, nothing retried. */
        val NONE: RetryPolicy = RetryPolicy(1, emptySet(), 0, Backoff.Exponential)

        /**
         * "No policy given": the default for a hand-built [ExecutorRequest],
         * told apart by identity (`request.retryPolicy === OPERATION_DEFAULT`).
         * [DefaultExecutor] replaces it with the operation's declared policy
         * under its own client's settings (SPEC §13 item 2). Its values are the
         * client defaults (3 attempts, 429 and 503, 1 s exponential), for an
         * executor that reads it without resolving it.
         */
        val OPERATION_DEFAULT: RetryPolicy = RetryPolicy(
            BasecampConfig.DEFAULT_MAX_RETRIES, setOf(429, 503), 1000, Backoff.Exponential,
        )
    }
}

/**
 * The final response an executor got, whatever its status (SPEC.md §13
 * "ExecutorResponse"): [status] is from 200 to 599. A 1xx is an interim
 * response the executor's HTTP stack should have consumed; it, or a number
 * outside 100 to 599, is refused with [BasecampException.Usage].
 */
class ExecutorResponse(
    val status: Int,
    val headers: Headers = Headers.Empty,
    val body: ByteArray = ByteArray(0),
    /** Where the final response came from, when the executor followed a redirect; null otherwise. */
    val url: String? = null,
    /**
     * Whether this is a revalidation (SPEC.md §13 "Revalidated responses"):
     * the executor's cache sent its validators for this request, the origin
     * answered 304, and this is the stored 200. Set it only then: not for a
     * response the cache served as fresh without asking the origin, nor for a
     * cache-only answer, since a wrong true hides a change. Left false, it
     * costs only a redraw.
     *
     * The SDK reads it on a GET answered 2xx and ignores it on anything else
     * (a 304 returned as the status is still `api_error`): the request hooks'
     * [RequestResult.fromCache], and [BasecampClient.observe]'s
     * [Observed.notModified], report it. [DefaultExecutor] has no store and
     * never sets it.
     */
    val notModified: Boolean = false,
    /**
     * The page-walk tag stored with a cache-only answer (SPEC.md §13 "Page
     * walks"): the [PageWalk.tag] of the request that last stored or
     * refreshed the entry, or null (or empty) when it was stored by a request
     * carrying no [PageWalk.Key]. Set it only on an answer from your store to
     * a [CachePolicy.CacheOnly] read. The SDK reads it on a GET answered 2xx
     * only, and [BasecampClient.observePages]' cache pass joins page k to
     * page 1 only while page k's tag is the same walk's `W/k`. An executor
     * that never sets it is correct: its cache emissions hold the first page
     * alone. [DefaultExecutor] has no store and never sets it.
     */
    val walkTag: String? = null,
) {
    /** The constructor from before [notModified], kept for code compiled against it. */
    @Deprecated("Kept for binary compatibility", level = DeprecationLevel.HIDDEN)
    constructor(
        status: Int,
        headers: Headers = Headers.Empty,
        body: ByteArray = ByteArray(0),
        url: String? = null,
    ) : this(status, headers, body, url, false, null)

    /** The constructor from before [walkTag], kept for code compiled against it. */
    @Deprecated("Kept for binary compatibility", level = DeprecationLevel.HIDDEN)
    constructor(
        status: Int,
        headers: Headers = Headers.Empty,
        body: ByteArray = ByteArray(0),
        url: String? = null,
        notModified: Boolean = false,
    ) : this(status, headers, body, url, notModified, null)
}

/**
 * What an app executor whose store holds a page walk's writes until the walk
 * ends implements beside [RequestExecutor] (SPEC.md §13 "Page walks",
 * staging). Optional: an executor that only tags, or keeps no tags, is
 * correct without it.
 *
 * The SDK calls [beginWalk] before a walk's first page and [finishWalk]
 * exactly once for each [beginWalk], cancellation included: with commit true
 * when the walk ended (a page with no next, or `maxPages`), false when it
 * failed or was cancelled. Both are called on the executor the client was
 * built with; an executor wrapping another forwards them or the inner one
 * stores each walk request at once, tagged.
 *
 * For a begun walk the store holds every store and refresh a request carrying
 * its [PageWalk] makes, unseen by any read, until [finishWalk]. Commit writes
 * each held entry over the one stored now, unless that one was written by a
 * staged walk begun after this one (begin order, not finish order); abandon
 * drops them. A removal (401, 403, 404, 410) is never held: it applies at
 * once and drops that URL from every held walk. What is held is the
 * process's alone and bounded: the store may forget the oldest held walk, and
 * that walk's commit then writes nothing. An id never begun is stored at once.
 *
 * Neither call may fail: the SDK ignores anything they throw but cancellation.
 */
interface PageWalkStaging {
    /** Starts holding the writes of requests carrying walk [id]. */
    suspend fun beginWalk(id: String)

    /** Writes ([commit] true) or drops what walk [id] holds. */
    suspend fun finishWalk(id: String, commit: Boolean)
}

/** The typed outcomes an executor throws (SPEC.md §13 "Request Executor"). */
sealed class ExecutorException(message: String, cause: Throwable?) : Exception(message, cause) {
    /**
     * An `only-if-cached` read (the call's [CachePolicy] is
     * [CachePolicy.CacheOnly]) that the executor cannot answer from its cache.
     * Surfaces as [BasecampException.CacheMiss], not retryable.
     */
    class CacheMiss(
        message: String = "Nothing is cached for this request",
        cause: Throwable? = null,
    ) : ExecutorException(message, cause)

    /** The executor gave up waiting. Surfaces as a retryable [BasecampException.Network]; the SDK never resends. */
    class Timeout(
        message: String = "The request executor timed out",
        cause: Throwable? = null,
    ) : ExecutorException(message, cause)
}

/**
 * A request body (SPEC.md §13 "Bodies"): bytes, a file, or a stream factory,
 * with an optional progress callback.
 *
 * The raw-body operations (`attachments.create`, `attachments.uploadDirectUpload`
 * and `campfires.createUpload`) take one, so a large upload is never held in memory. A stream's [open] may
 * be called more than once: once per attempt under [DefaultExecutor], which
 * re-opens the stream for each resend.
 *
 * An executor must deliver every byte [open] yields and, when [onProgress] is
 * set, report progress as it sends.
 */
class RequestBody private constructor(
    val contentType: String,
    /** Bytes, when known. */
    val length: Long?,
    val source: Source,
    /** Upload progress: bytes sent so far, and the total when known. */
    val onProgress: ((sent: Long, total: Long?) -> Unit)?,
) {
    /** Where the bytes come from. */
    sealed class Source {
        class Bytes(val bytes: ByteArray) : Source()

        /** A file on the local filesystem. */
        class File(val path: String) : Source()

        /**
         * A factory for the body's bytes. Called once per send; each call must
         * return a fresh channel positioned at the start.
         */
        class Stream(val open: suspend () -> ByteReadChannel) : Source()
    }

    /**
     * Opens the body as a fresh channel, whatever its [source]: the one way an
     * executor needs to read it. Call it once per send.
     */
    suspend fun open(): ByteReadChannel = when (source) {
        is Source.Bytes -> ByteReadChannel(source.bytes)
        is Source.File -> openFileChannel(source.path)
        is Source.Stream -> source.open()
    }

    /** A copy sent as [contentType]. */
    internal fun withContentType(contentType: String): RequestBody =
        RequestBody(contentType, length, source, onProgress)

    /** A copy reporting progress to [onProgress]. */
    fun withProgress(onProgress: (sent: Long, total: Long?) -> Unit): RequestBody =
        RequestBody(contentType, length, source, onProgress)

    override fun toString(): String = "RequestBody($contentType, length=$length, ${source::class.simpleName})"

    companion object {
        /** A body held in memory. */
        fun bytes(
            bytes: ByteArray,
            contentType: String,
            onProgress: ((sent: Long, total: Long?) -> Unit)? = null,
        ): RequestBody = RequestBody(contentType, bytes.size.toLong(), Source.Bytes(bytes), onProgress)

        /** A file read as it is sent; its length is read from the filesystem. */
        fun file(
            path: String,
            contentType: String,
            onProgress: ((sent: Long, total: Long?) -> Unit)? = null,
        ): RequestBody = RequestBody(contentType, fileLength(path), Source.File(path), onProgress)

        /**
         * A stream: [open] returns a fresh [ByteReadChannel] each time it is
         * called. Give [length] when known, so the request carries a
         * Content-Length and progress a total.
         *
         * @throws BasecampException.Usage for a negative [length]: no request
         *   could carry it as a Content-Length.
         */
        fun stream(
            contentType: String,
            length: Long? = null,
            onProgress: ((sent: Long, total: Long?) -> Unit)? = null,
            open: suspend () -> ByteReadChannel,
        ): RequestBody {
            if (length != null && length < 0) {
                throw BasecampException.Usage("A stream's length cannot be negative (got $length)")
            }
            return RequestBody(contentType, length, Source.Stream(open), onProgress)
        }
    }
}

/** Opens a local file as a channel (platform file I/O). */
internal expect fun openFileChannel(path: String): ByteReadChannel

/** A local file's length, or null when it cannot be read. */
internal expect fun fileLength(path: String): Long?
