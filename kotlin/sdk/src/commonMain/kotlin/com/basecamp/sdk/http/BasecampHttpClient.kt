package com.basecamp.sdk.http

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.Metadata
import io.ktor.client.*
import io.ktor.client.request.*
import io.ktor.client.statement.*
import io.ktor.http.*
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.plugins.ResponseException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.serialization.json.Json

/**
 * Wraps [HttpClient] with Basecamp-specific behavior: authentication,
 * hooks, retry, and error mapping.
 *
 * This is an internal implementation detail. SDK consumers interact with
 * [BasecampClient] and service classes, not this wrapper.
 */
internal class BasecampHttpClient(
    val httpClient: HttpClient,
    private val authStrategy: AuthStrategy,
    private val config: BasecampConfig,
    private val hooks: BasecampHooks,
    internal val json: Json,
    /**
     * The budget the SDK's own HttpTimeout enforces — request, connect and
     * socket alike — rendered beside a projected timeout; null when the
     * caller supplied the [HttpClient], whose budgets the SDK does not know.
     */
    private val requestTimeoutMillis: Long? = null,
) {
    /** The SPEC §17 store, or null when the client has none. */
    internal val cache: ResponseCache? get() = config.cache

    /** Answers the store gives, made real Ktor responses; created on first use. */
    private val replayClient: HttpClient by lazy { cacheReplayClient() }
    private var replayClientCreated = false

    /**
     * SPEC §17 "Clearing": how many clears this client has run, and the count
     * at each partition's last one. A GET that began before its partition was
     * cleared stores nothing, even when its response lands after the clear.
     */
    private val clearing = Mutex()
    private var clears = 0L
    private val clearedAt = mutableMapOf<String, Long>()

    private suspend fun clearsSoFar(): Long = clearing.withLock { clears }

    private suspend fun clearedSince(partition: String, startedAt: Long): Boolean =
        clearing.withLock { (clearedAt[partition] ?: 0L) > startedAt }

    /** Stores an answer for a GET that began at [startedAt], unless its partition was cleared since. */
    private suspend fun storeAnswer(store: ResponseCache, startedAt: Long, partition: String, url: String, entry: CachedResponse) {
        if (clearedSince(partition, startedAt)) return
        safely { store.set(partition, url, entry) }
        // A clear that ran while the write was in flight: take the write back.
        if (clearedSince(partition, startedAt)) safely { store.remove(partition, url) }
    }

    /**
     * Executes an HTTP request with authentication, returning the raw [HttpResponse].
     *
     * Auth headers and User-Agent are injected automatically.
     */
    suspend fun request(
        method: HttpMethod,
        url: String,
        body: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
        cacheStep: CacheStep? = null,
    ): HttpResponse {
        requireSameOrigin(url)
        return try {
            httpClient.request(url) {
                this.method = method
                authenticateClassified(this)
                // What the strategy signed this attempt with: the SPEC §17
                // partition derives from it, so a cached GET authenticates once
                // per attempt, inside the attempt, like any other request.
                val signedWith = if (cacheStep != null) {
                    headers.entries().associate { (name, values) -> name to values.toList() }
                } else {
                    emptyMap()
                }
                header(HttpHeaders.UserAgent, config.userAgent)
                header(HttpHeaders.Accept, "application/json")
                if (body != null) {
                    header(HttpHeaders.ContentType, "application/json")
                    setBody(body)
                }
                if (method == HttpMethod.Get) {
                    // SPEC §17 "No SDK store": the policy in HTTP's terms, set
                    // before the caller's headers so a caller Cache-Control wins.
                    if (cache == null) {
                        when (requestOptions[CachePolicy.Key]) {
                            CachePolicy.CacheOnly -> header(HttpHeaders.CacheControl, "only-if-cached")
                            CachePolicy.NetworkOnly -> header(HttpHeaders.CacheControl, "no-cache")
                            else -> Unit
                        }
                    }
                    cacheStep?.prepare(signedWith, this)
                }
                // SPEC §17 step 3: the plan is for a GET of this URL signed
                // with these credential headers (Authorization, and any other
                // header the strategy set, which the partition may derive
                // from) and carrying the store's validators. An attempt
                // configure sends as anything else is not the plan's read.
                val plannedNames = if (cacheStep != null) {
                    signedWith.keys + HttpHeaders.Authorization + HttpHeaders.IfNoneMatch + HttpHeaders.IfModifiedSince
                } else {
                    emptySet()
                }
                val builder = this
                fun sending() = Triple(
                    builder.url.buildString(), builder.method, plannedNames.associateWith { builder.headers.getAll(it)?.toList() },
                )
                // A copy: HeadersBuilder hands out its live value lists.
                val planned = if (cacheStep != null) sending() else null
                applyRequestOptionsClassified(this, requestOptions)
                if (cacheStep != null) cacheStep.configured(sending() != planned, this)
            }
        } catch (e: ResponseException) {
            // External HttpClient with expectSuccess=true throws on non-2xx.
            // Return the response so the SDK's error classification runs.
            e.response
        }
    }

    /**
     * Applies the auth strategy, classifying its failures at the source: an
     * auth-phase throw is a configuration or credential-provider fault, not a
     * transport fault, so it is tagged as [AuthPhaseFailure] here and the
     * retry loops unwrap it — the strategy's own exception surfaces raw, on
     * the first attempt, and the strategy is never re-driven by the retry
     * budget. Raw propagation matches the sibling SDKs: Swift authenticates
     * outside the attempt's catch, Go returns the strategy's error before
     * the attempt, and TypeScript rethrows the original value so its
     * identity survives. A [BasecampException] from the strategy (e.g. a
     * token provider's already-classified failure) propagates as-is.
     */
    private suspend fun authenticateClassified(builder: HttpRequestBuilder) {
        try {
            authStrategy.authenticate(builder)
        } catch (e: CancellationException) {
            throw e
        } catch (e: BasecampException) {
            throw e
        } catch (e: Exception) {
            throw AuthPhaseFailure(e)
        }
    }

    /**
     * Applies the call's [RequestOptions] (SPEC §13 "Per-Call Request
     * Options") as the builder's last step: after authentication and the
     * SDK's own headers, so caller headers replace same-named non-owned ones
     * and `configure` sees the SDK's final request. Runs inside every attempt,
     * so each retry carries the same options.
     *
     * A throwing `configure` is caller code failing, not the transport: it is
     * tagged like an auth-phase fault, so it surfaces raw on the attempt that
     * raised it and spends no retry budget.
     */
    private fun applyRequestOptionsClassified(builder: HttpRequestBuilder, requestOptions: RequestOptions) {
        try {
            requestOptions.applyTo(builder)
        } catch (e: CancellationException) {
            throw e
        } catch (e: BasecampException) {
            throw e
        } catch (e: Exception) {
            throw AuthPhaseFailure(e)
        }
    }

    /**
     * Executes an HTTP request, applying retry logic for retryable errors.
     * Safe HTTP methods (GET, PUT, DELETE, HEAD) are always retried.
     * Non-safe methods (POST, PATCH) are retried only when per-operation
     * metadata marks them as idempotent.
     *
     * One eligibility gate covers both failure shapes (SPEC §7 Gate 3):
     * retryable HTTP statuses AND transport-level network errors, so an
     * idempotent operation survives a connection blip while a non-idempotent
     * POST is still attempted exactly once. The deliberate carve-out is
     * Ktor's [HttpRequestTimeoutException]: an attempt that consumed the
     * caller's entire request-time budget is a slowness shape a retry tends
     * to repeat — and the timeout is installed per attempt, so each retry
     * would burn another full budget, multiplying worst-case wall-clock time
     * by the attempt count. Auth headers are attached per attempt inside
     * [request], so every retry re-authenticates naturally.
     */
    suspend fun requestWithRetry(
        method: HttpMethod,
        url: String,
        body: String? = null,
        attempt: Int = 1,
        operationName: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): HttpResponse {
        val store = cache
        val policy = requestOptions[CachePolicy.Key] ?: CachePolicy.Default
        // SPEC §17 steps 1-3: no store or not a GET — the store is neither read
        // nor written. A caller If-None-Match or If-Modified-Since (the caller
        // revalidating itself) steps the store aside too, except under
        // cacheOnly, which never sends.
        val callerRevalidates = requestOptions.headers.keys.any {
            it.equals(HttpHeaders.IfNoneMatch, ignoreCase = true) || it.equals(HttpHeaders.IfModifiedSince, ignoreCase = true)
        }
        if (store == null || method != HttpMethod.Get || (callerRevalidates && policy != CachePolicy.CacheOnly)) {
            return requestRetrying(method, url, attempt, operationName) {
                request(method, url, body, requestOptions)
            }
        }
        if (policy == CachePolicy.CacheOnly) return cacheOnlyAnswer(store, url, requestOptions)
        return cachedGet(store, url, attempt, operationName, requestOptions, policy)
    }

    /**
     * SPEC §17 step 5: answer from the store, sending nothing (so no request
     * hook fires), or fail with `cache_miss`. Without a cacheIdentity the
     * partition derives from what the auth strategy would sign with; a
     * strategy failure there surfaces raw, as it does on the network path,
     * but with no request hooks, since no request is made. A strategy that
     * signs with nothing has no partition, so nothing can be stored for it:
     * a miss.
     */
    private suspend fun cacheOnlyAnswer(store: ResponseCache, url: String, requestOptions: RequestOptions): HttpResponse {
        requireSameOrigin(url)
        // A configure may sign the call as someone else, and a cache-only read
        // runs none: only a named identity binds the partition without it.
        if (requestOptions.configure != null && config.cacheIdentity == null) throw BasecampException.CacheMiss()
        val partition = partition() ?: throw BasecampException.CacheMiss()
        val entry = lookUp(store, partition, url) ?: throw BasecampException.CacheMiss()
        return replay(url, entry.headers, entry.body, CacheOrigin(partition, url, revalidated = false))
    }

    /**
     * The cache's part of one attempt of a revalidating (default) or
     * networkOnly GET: it derives the partition from the headers that attempt
     * was signed with, reads the entry (again only if the partition changed,
     * as a token rotated between attempts would), and under default sends its
     * validators. After the last attempt, [partition] and [entry] are what
     * step 8 settles the response against.
     */
    internal inner class CacheStep(
        private val store: ResponseCache,
        private val url: String,
        private val policy: CachePolicy,
    ) {
        var partition: String? = null
            private set
        var entry: CachedResponse? = null
            private set
        private var looked = false
        private var sentValidators: List<Pair<String, String>> = emptyList()

        /**
         * True when this attempt's configure (SPEC §13) sent it as something
         * other than the plan's read: another URL (path or query), another
         * method, other credential headers (an Authorization, or a header the
         * strategy signed with, swapped, added or removed), or a validator of
         * its own (If-None-Match or If-Modified-Since). The attempt is
         * not this partition's request for [url], so it carries none of the
         * store's validators, a 304 to it is not answered from the store, and
         * its response is neither stored nor removes an entry. Set per
         * attempt, since configure runs per attempt.
         */
        var readdressed = false
            private set

        suspend fun prepare(signedWith: Map<String, List<String>>, builder: HttpRequestBuilder) {
            val derived = config.cacheIdentity ?: partitionOf(signedWith)
            if (!looked || derived != partition) {
                partition = derived
                entry = derived?.let { lookUp(store, it, url) }
                looked = true
            }
            readdressed = false
            val validators = entry.takeIf { policy == CachePolicy.Default }
            sentValidators = listOfNotNull(
                validators?.etag?.let { HttpHeaders.IfNoneMatch to it },
                validators?.lastModified?.let { HttpHeaders.IfModifiedSince to it },
            )
            sentValidators.forEach { (name, value) -> builder.header(name, value) }
        }

        /**
         * After configure: when it [changed] the read, takes back the
         * validators [prepare] added (those configure left as they were; one
         * it set itself is its own).
         */
        fun configured(changed: Boolean, builder: HttpRequestBuilder) {
            readdressed = changed
            if (!changed) return
            sentValidators.forEach { (name, value) ->
                if (builder.headers.getAll(name) == listOf(value)) builder.headers.remove(name)
            }
        }
    }

    /** SPEC §17 "Cache Algorithm", steps 4 and 6-9, for one default or networkOnly GET. */
    private suspend fun cachedGet(
        store: ResponseCache,
        url: String,
        attempt: Int,
        operationName: String?,
        requestOptions: RequestOptions,
        policy: CachePolicy,
    ): HttpResponse {
        val startedAt = clearsSoFar()
        val step = CacheStep(store, url, policy)
        val response = requestRetrying(
            HttpMethod.Get, url, attempt, operationName,
            answeredFromStore = { status -> status == 304 && step.entry != null && !step.readdressed },
        ) {
            request(HttpMethod.Get, url, null, requestOptions, step)
        }
        // A configure that readdressed the last attempt: its answer, 304
        // included, is the wire's, and the store keeps what it held for [url].
        if (step.readdressed) return response
        // A strategy that signed with nothing has no partition: the store stood aside.
        val partition = step.partition ?: return response
        val entry = step.entry

        val status = response.status.value
        when {
            status == 304 && entry != null -> {
                val headers = entry.headers.toMutableMap()
                response.headers.forEach { name, values ->
                    if (isStoredHeader(name)) {
                        headers.keys.filter { it.equals(name, ignoreCase = true) }.forEach { headers.remove(it) }
                        headers[name] = values
                    }
                }
                val refreshed = CachedResponse(
                    etag = response.headers[HttpHeaders.ETag] ?: entry.etag,
                    lastModified = response.headers[HttpHeaders.LastModified] ?: entry.lastModified,
                    body = entry.body,
                    headers = headers,
                )
                // A 304 that says no-store (or varies past the key) keeps nothing.
                if (storable(response.headers)) storeAnswer(store, startedAt, partition, url, refreshed)
                else safely { store.remove(partition, url) }
                return replay(url, headers, entry.body, CacheOrigin(partition, url, revalidated = true))
            }
            status in 200..299 -> {
                val etag = response.headers[HttpHeaders.ETag]
                val lastModified = response.headers[HttpHeaders.LastModified]
                if ((etag != null || lastModified != null) && storable(response.headers)) {
                    val body = response.readRawBytes()
                    val headers = mutableMapOf<String, List<String>>()
                    response.headers.forEach { name, values -> if (isStoredHeader(name)) headers[name] = values }
                    storeAnswer(store, startedAt, partition, url, CachedResponse(etag, lastModified, body, headers))
                } else {
                    // A 2xx without a validator, or one that may not be kept:
                    // whatever was stored is stale.
                    safely { store.remove(partition, url) }
                }
            }
            // The server refused it: the next cacheOnly read must miss, not
            // resurrect it. (Kotlin has no §4 refresh, so every 401 counts.)
            status == 401 || status == 403 || status == 404 || status == 410 ->
                safely { store.remove(partition, url) }
            // 429, other 5xx and a 304 with no entry: the entry stays.
            else -> Unit
        }
        return response
    }

    /**
     * SPEC §17 step 8: whether a response may be stored. Not when it says
     * `no-store`, nor when it varies on a request header the (partition, url)
     * key cannot tell apart (anything but the SDK's fixed Accept, the
     * engine's Accept-Encoding and the partition's credential).
     */
    private fun storable(headers: Headers): Boolean {
        val directives = headers.getAll(HttpHeaders.CacheControl).orEmpty()
            .flatMap { it.split(",") }.map { it.substringBefore("=").trim().lowercase() }
        if ("no-store" in directives) return false
        val vary = headers.getAll(HttpHeaders.Vary).orEmpty()
            .flatMap { it.split(",") }.map { it.trim().lowercase() }.filter { it.isNotEmpty() }
        return vary.all { it in KEYED_VARY }
    }

    private val KEYED_VARY = setOf("accept", "accept-encoding", "authorization")

    /** A store read, a miss on any failure or on an entry with neither validator (removed). */
    private suspend fun lookUp(store: ResponseCache, partition: String, url: String): CachedResponse? {
        val entry = try {
            store.get(partition, url)
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            safely { store.remove(partition, url) }
            return null
        }
        if (entry != null && entry.etag == null && entry.lastModified == null) {
            safely { store.remove(partition, url) }
            return null
        }
        return entry
    }

    /** Runs a store write, ignoring its failure: a store never fails a call. */
    private suspend fun safely(block: suspend () -> Unit) {
        try {
            block()
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            // ignored by contract
        }
    }

    /** Forgets the entry a response the store answered came from (a body that did not decode). */
    internal suspend fun forget(origin: CacheOrigin) {
        val store = cache ?: return
        safely { store.remove(origin.partition, origin.url) }
    }

    /** A real Ktor response, status 200, carrying a stored body under its stored headers. */
    private suspend fun replay(url: String, headers: Map<String, List<String>>, body: ByteArray, origin: CacheOrigin): HttpResponse {
        replayClientCreated = true
        val answer = CachedAnswer(HttpStatusCode.OK, Headers.build { headers.forEach { (n, v) -> appendAll(n, v) } }, body)
        return replayClient.request(url) {
            this.method = HttpMethod.Get
            attributes.put(CachedAnswerKey, answer)
            attributes.put(CacheOriginKey, origin)
        }
    }

    /**
     * This client's partition (SPEC §17 "Partition"): its cacheIdentity, else
     * `credential:` + the first 16 hex of SHA-256 of the Authorization value
     * the auth strategy sets. A strategy that sets no Authorization (cookie
     * auth, say) is hashed over every header it sets, so two such identities
     * still never share; one that sets nothing gets no partition, and its
     * requests bypass the store.
     *
     * Runs the strategy on a scratch request, so it is only for what sends
     * nothing (a cacheOnly read, [clearCache]); a request that is sent derives
     * its partition from the attempt it is signed in ([CacheStep]).
     */
    internal suspend fun partition(): String? {
        config.cacheIdentity?.let { return it }
        val scratch = HttpRequestBuilder()
        authStrategy.authenticate(scratch)
        return partitionOf(scratch.headers.entries().associate { (name, values) -> name to values.toList() })
    }

    /** The partition derived from the headers an auth strategy signed with; null when it set none. */
    private fun partitionOf(signedWith: Map<String, List<String>>): String? {
        signedWith.entries.firstOrNull { it.key.equals(HttpHeaders.Authorization, ignoreCase = true) }
            ?.let { return credentialPartition(it.value.joinToString(",")) }
        val all = signedWith.map { (name, values) -> name.lowercase() to values.joinToString(",") }
            .sortedBy { it.first }
        if (all.isEmpty()) return null
        return credentialPartition(all.joinToString("\n") { (n, v) -> "$n: $v" })
    }

    /**
     * Clears this client's partition of its store (SPEC §17 "Clearing").
     * Counted first, so a GET already in flight stores nothing there afterwards.
     */
    internal suspend fun clearCache() {
        val store = cache ?: return
        val partition = partition() ?: return
        clearing.withLock {
            clears += 1
            clearedAt[partition] = clears
        }
        store.clear(partition)
    }

    /** Closes the replay client, if one was made. */
    internal fun closeReplay() {
        if (replayClientCreated) replayClient.close()
    }

    private suspend fun requestRetrying(
        method: HttpMethod,
        url: String,
        attempt: Int,
        operationName: String?,
        answeredFromStore: (Int) -> Boolean = { false },
        send: suspend () -> HttpResponse,
    ): HttpResponse {
        val info = RequestInfo(method = method.value, url = url, attempt = attempt)
        hooks.safeOnRequestStart(info)

        // Retry eligibility (SPEC §7 Gates 1+2), hoisted ahead of the attempt so
        // the HTTP-status and network-error paths share a single gate: safe HTTP
        // methods (GET, PUT, DELETE, HEAD) are always retryable, and the
        // per-operation `idempotent` flag can upgrade others.
        val opConfig = operationName?.let { Metadata.operations[it] }
        val opRetry = opConfig?.retry
        val isRetryable = method in IDEMPOTENT_METHODS || opConfig?.idempotent == true
        // The operation's declared max is a ceiling on the caller's configured
        // attempt count, never a replacement for it (SPEC.md §2): a caller who
        // lowered maxRetries is honored, and a raised cap is still clamped to
        // the operation's declared max.
        val maxAttempts = computeMaxAttempts(config.maxRetries, opRetry?.maxRetries)
        val baseDelayMs = opRetry?.baseDelayMs ?: config.baseRetryDelay.inWholeMilliseconds

        val startTime = currentTimeMillis()
        // Mirror of the Swift directive loop (#517): the catch clauses only
        // classify the attempt's outcome; retry side effects (on_retry, backoff
        // sleep, the next attempt) run outside any catch, so a
        // CancellationException from the sleep propagates raw and no phantom
        // request events fire for an attempt that already ended.
        val outcome: AttemptOutcome = try {
            AttemptOutcome.Completed(send())
        } catch (e: CancellationException) {
            throw e
        } catch (e: AuthPhaseFailure) {
            // The auth strategy itself failed — not a transport fault. Surface
            // the strategy's own exception raw and spend no retry budget on it.
            val duration = currentTimeMillis() - startTime
            hooks.safeOnRequestEnd(info, RequestResult(
                statusCode = 0,
                duration = duration.millisToDuration(),
                error = e.original,
            ))
            throw e.original
        } catch (e: BasecampException) {
            // A deliberate SDK error (e.g. the same-origin credential guard) is
            // already classified — surface it as-is rather than masking it as a
            // retryable Network error.
            val duration = currentTimeMillis() - startTime
            hooks.safeOnRequestEnd(info, RequestResult(
                statusCode = 0,
                duration = duration.millisToDuration(),
                error = e,
            ))
            throw e
        } catch (e: Exception) {
            // SPEC §9: projected once, before the request-end hook, so hooks
            // and the caller see the same URL-free shape.
            val projected = redactTransportError(e, url, config.baseUrl, requestTimeoutMillis, requestTimeoutMillis)
            val duration = currentTimeMillis() - startTime
            hooks.safeOnRequestEnd(info, RequestResult(
                statusCode = 0,
                duration = duration.millisToDuration(),
                error = projected,
            ))
            AttemptOutcome.NetworkFailure(projected)
        }

        val response: HttpResponse = when (outcome) {
            is AttemptOutcome.Completed -> outcome.response
            is AttemptOutcome.NetworkFailure -> {
                val wrapped = BasecampException.Network(
                    message = "Network error: ${outcome.cause.message}",
                    cause = outcome.cause,
                )
                // Total-budget carve-out: HttpRequestTimeoutException means an
                // attempt consumed the caller's entire configured request-time
                // budget (HttpTimeout requestTimeoutMillis) — not a transient
                // blip but a slowness shape a retry tends to repeat, and the
                // timeout is per attempt, so each retry burns another full
                // budget. Everything else the transport throws — connect/socket
                // timeouts, connection resets, DNS failures (including CIO's
                // UnresolvedAddressException, which is not an IOException) —
                // stays retryable, matching Swift's broad classification.
                val retryableFailure = outcome.cause !is HttpRequestTimeoutException
                if (config.enableRetry && isRetryable && retryableFailure && attempt < maxAttempts) {
                    val delayMs = calculateBackoffDelay(baseDelayMs, attempt)
                    hooks.safeOnRetry(info, attempt + 1, wrapped, delayMs)
                    kotlinx.coroutines.delay(delayMs)
                    return requestRetrying(method, url, attempt + 1, operationName, answeredFromStore, send)
                }
                throw wrapped
            }
        }

        val duration = currentTimeMillis() - startTime
        // A 304 the store answers is reported as what the caller receives:
        // status 200, from the cache (SPEC §17 "Hooks").
        val fromCache = answeredFromStore(response.status.value)
        hooks.safeOnRequestEnd(info, RequestResult(
            statusCode = if (fromCache) 200 else response.status.value,
            duration = duration.millisToDuration(),
            fromCache = fromCache,
        ))

        val status = response.status.value
        val shouldRetry = config.enableRetry && isRetryable && if (opRetry != null) {
            status in opRetry.retryOn
        } else {
            status in RETRYABLE_STATUS_CODES
        }

        if (shouldRetry && attempt < maxAttempts) {
            // A Retry-After replaces the backoff at EVERY status this branch
            // reaches — it already passed the declared retryOn gate, and SPEC §6
            // "Retry-After Honouring" derives honouring from retry eligibility,
            // not from a status list. A `status == 429` gate here left a 503
            // carrying `Retry-After: 120` backing off ~1s.
            val retryAfter = parseRetryAfter(response.headers["Retry-After"])
            val delayMs = if (retryAfter != null) {
                retryAfter.toLong() * 1000
            } else {
                calculateBackoffDelay(baseDelayMs, attempt)
            }

            // The hook error carries the delay that governs this very sleep
            // (SPEC §7 step 3i), as the terminal error would.
            hooks.safeOnRetry(info, attempt + 1, BasecampException.Api(
                "HTTP $status", status, retryAfterSeconds = retryAfter
            ), delayMs)

            kotlinx.coroutines.delay(delayMs)
            return requestRetrying(method, url, attempt + 1, operationName, answeredFromStore, send)
        }

        currentCoroutineContext()[ObserveRecorder]?.record(fromCache)
        return response
    }

    /**
     * Executes an HTTP request with a binary body and explicit Content-Type.
     *
     * Auth headers and User-Agent are injected automatically.
     */
    suspend fun requestBinary(
        method: HttpMethod,
        url: String,
        data: ByteArray,
        contentType: String,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): HttpResponse {
        requireSameOrigin(url)
        return try {
            httpClient.request(url) {
                this.method = method
                authenticateClassified(this)
                header(HttpHeaders.UserAgent, config.userAgent)
                header(HttpHeaders.Accept, "application/json")
                header(HttpHeaders.ContentType, contentType)
                setBody(data)
                applyRequestOptionsClassified(this, requestOptions)
            }
        } catch (e: ResponseException) {
            e.response
        }
    }

    /**
     * Executes a binary upload with the same hooks and retry policy as JSON requests.
     * Non-idempotent POST uploads still make only one attempt.
     */
    suspend fun requestBinaryWithRetry(
        method: HttpMethod,
        url: String,
        data: ByteArray,
        contentType: String,
        attempt: Int = 1,
        operationName: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): HttpResponse = requestRetrying(method, url, attempt, operationName) {
        requestBinary(method, url, data, contentType, requestOptions)
    }

    /**
     * Attach-point backstop: refuse to attach credentials to a foreign origin.
     * Localhost is carved out for dev/test. Mirrors the same-origin guard used
     * for pagination Link headers.
     */
    private fun requireSameOrigin(url: String) {
        if (!isLocalhost(url) && !isSameOrigin(url, config.baseUrl)) {
            throw BasecampException.Usage(
                "Refusing to send credentials to a different origin than base URL: " +
                    BasecampException.truncateMessage(url)
            )
        }
    }

    companion object {
        /** Status codes that trigger automatic retry. */
        val RETRYABLE_STATUS_CODES = setOf(429, 503)

        /** HTTP methods that are safe to retry (idempotent). */
        val IDEMPOTENT_METHODS = setOf(HttpMethod.Get, HttpMethod.Put, HttpMethod.Delete, HttpMethod.Head)

        private const val MAX_JITTER_MS = 100L

        /**
         * The attempt budget: the caller's cap floored at one attempt, then
         * clamped by the operation's declared ceiling — `min(max(1, cap),
         * op_max)`, with an absent `op_max` meaning no ceiling (#661). The
         * floor is a property of this expression, not of the retry loop's
         * shape: an ungoverned call (no per-op retry block) at a cap of 0
         * must still budget one attempt.
         */
        internal fun computeMaxAttempts(configuredCap: Int, opMaxRetries: Int?): Int =
            minOf(configuredCap.coerceAtLeast(1), opMaxRetries ?: Int.MAX_VALUE)

        /**
         * Ceiling on the backoff term (SPEC §7 "Backoff Ceiling"). Jitter is
         * added on top, so the longest single backoff sleep is this plus
         * [MAX_JITTER_MS].
         */
        internal const val MAX_BACKOFF_DELAY_MS = 30_000L

        /**
         * Exponential backoff: `min(base * 2^(attempt-1), MAX_BACKOFF_DELAY_MS) + jitter`.
         *
         * The clamp is load-bearing, not defensive. `1L shl 63` is
         * [Long.MIN_VALUE] and `1L shl 64` wraps the shift back to 1, so an
         * unclamped product goes negative at attempt 54, lands on exactly 0 at
         * 63, and collapses to the base value past 64 — and `delay()` returns
         * immediately for any non-positive argument. The result is a client
         * hammering a server that is already answering 429/503, which is the
         * precise traffic pattern backoff exists to prevent.
         *
         * The multiplier is compared against `MAX_BACKOFF_DELAY_MS / base`
         * before multiplying, so no intermediate ever leaves `Long` range. The
         * shift itself is bounded at 62 for the same reason.
         */
        internal fun calculateBackoffDelay(baseDelayMs: Long, attempt: Int): Long {
            val base = baseDelayMs.coerceAtLeast(0L)
            val multiplier = 1L shl (attempt - 1).coerceIn(0, 62)
            val delay = when {
                base == 0L -> 0L
                multiplier > MAX_BACKOFF_DELAY_MS / base -> MAX_BACKOFF_DELAY_MS
                else -> base * multiplier
            }
            val jitter = (kotlin.random.Random.nextLong(MAX_JITTER_MS))
            return delay + jitter
        }
    }
}

/**
 * Outcome of a single transport attempt: a response (any status), or a
 * transport-level failure the loop tail may retry. The catch clause only
 * classifies into this type; acting on it happens outside the catch.
 */
private sealed interface AttemptOutcome {
    class Completed(val response: HttpResponse) : AttemptOutcome
    class NetworkFailure(val cause: Throwable) : AttemptOutcome
}

/**
 * Internal tag for an exception thrown by the auth strategy — or by a
 * caller's [RequestOptions.configure] hook — while building an attempt. Never escapes the loop that raised it: every retry entry point —
 * [BasecampHttpClient]'s and the download hop-1 loop's — unwraps it and
 * rethrows [original] raw, so auth-phase faults are never classified as
 * transport failures and never consume retry budget. Module-internal so the
 * classification lives in one place rather than being re-declared per hop.
 */
internal class AuthPhaseFailure(val original: Exception) : Exception(original)

/**
 * Safely call onRequestStart, catching hook exceptions. Module-internal so the
 * download hop-1 loop shares it — a hook that throws must be swallowed the
 * same way on both request paths.
 */
internal fun BasecampHooks.safeOnRequestStart(info: RequestInfo) {
    runCatching { onRequestStart(info) }
}

/** Safely call onRequestEnd, catching hook exceptions. */
internal fun BasecampHooks.safeOnRequestEnd(info: RequestInfo, result: RequestResult) {
    runCatching { onRequestEnd(info, result) }
}

/** Safely call onRetry, catching hook exceptions. */
internal fun BasecampHooks.safeOnRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) {
    runCatching { onRetry(info, attempt, error, delayMs) }
}

/** Platform-compatible current time in millis. */
internal expect fun currentTimeMillis(): Long

/** Convert millis to Duration. */
@Suppress("NOTHING_TO_INLINE")
internal inline fun Long.millisToDuration(): kotlin.time.Duration {
    val ms = this
    return with(kotlin.time.Duration) { ms.milliseconds }
}
