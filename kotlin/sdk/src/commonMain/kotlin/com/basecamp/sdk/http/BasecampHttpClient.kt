package com.basecamp.sdk.http

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.Metadata
import io.ktor.client.*
import io.ktor.client.call.save
import io.ktor.client.network.sockets.SocketTimeoutException
import io.ktor.client.request.*
import io.ktor.client.statement.*
import io.ktor.http.*
import io.ktor.client.plugins.HttpRedirect
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.plugins.pluginOrNull
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.HttpTimeoutCapability
import io.ktor.client.plugins.HttpTimeoutConfig
import io.ktor.client.plugins.ResponseException
import io.ktor.client.plugins.onUpload
import io.ktor.client.plugins.timeout
import io.ktor.client.utils.EmptyContent
import io.ktor.http.content.ByteArrayContent
import io.ktor.http.content.OutgoingContent
import io.ktor.util.AttributeKey
import io.ktor.utils.io.ByteWriteChannel
import io.ktor.utils.io.cancel
import io.ktor.utils.io.readAvailable
import io.ktor.utils.io.writeFully
import kotlin.concurrent.Volatile
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CompletableJob
import kotlinx.coroutines.CoroutineName
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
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
    /**
     * The app's executor (SPEC §13 "Request Executor"), or null for the SDK's
     * own stack. When set, [httpClient] is the response materializer
     * ([materializerClient]), never a transport: every request goes to
     * [executor] exactly once, through [executeOnce].
     */
    internal val executor: RequestExecutor? = null,
    /**
     * Whether [httpClient] is the caller's own (the builder's `httpClient`):
     * a download's hop 1 then runs on it, plugins and all, and hop 2 on its
     * engine alone ([withDownloadHop1Client], [downloadHop2Client]).
     */
    private val callerClient: Boolean = false,
) {
    /** The client's read-your-writes jar (SPEC §13 "Read-Your-Writes Tokens"), shared by its account clients. */
    internal val freshAfter: FreshAfterJar = FreshAfterJar()

    /**
     * Whether this client's API origin honours `Idempotency-Key` (SPEC §13
     * "Idempotency Keys", "Support, per origin"), shared by its account clients.
     */
    internal val idempotency: IdempotencySupport = IdempotencySupport()

    /**
     * Sends the probe (SPEC §13 "Probe on ambiguity"): one `GetMyProfile` on
     * the account named, through the generated method and this stack. Set by
     * [BasecampClient]; null sends none.
     */
    internal var probe: (suspend (accountId: String) -> Unit)? = null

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
        /** The call's keyed state, its key minted once outside the retry loop (SPEC §13). */
        keyed: KeyedCall? = null,
    ): HttpResponse {
        requireSameOrigin(url)
        return try {
            httpClient.prepareRequest(url) {
                this.method = method
                authenticateClassified(this)
                header(HttpHeaders.UserAgent, config.userAgent)
                header(HttpHeaders.Accept, "application/json")
                if (body != null) {
                    header(HttpHeaders.ContentType, "application/json")
                    setBody(body)
                }
                // SPEC §13 "No SDK store": the policy in HTTP's terms, set
                // before the caller's headers so a caller Cache-Control wins.
                if (method == HttpMethod.Get) {
                    cacheControlFor(requestOptions[CachePolicy.Key])?.let { header(HttpHeaders.CacheControl, it) }
                }
                attachFreshAfter(method, requestOptions) { name, value -> headers[name] = value }
                setIdempotencyKey(this, keyed)
                applyRequestOptionsClassified(this, requestOptions)
            }.execute(::observedThenRead)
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
        val before = builder.headers.entries().associate { it.key.lowercase() to it.value }
        try {
            authStrategy.authenticate(builder)
            // What the strategy set, by name, so a redirect off the API origin
            // can drop exactly those (SPEC §13 "Redirect Handling").
            val set = builder.headers.entries()
                .filter { before[it.key.lowercase()] != it.value }
                .map { it.key }
                .toSet()
            builder.attributes.put(AUTH_HEADER_NAMES, set)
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
    private fun applyRequestOptionsClassified(
        builder: HttpRequestBuilder,
        requestOptions: RequestOptions,
        applyHeaders: Boolean = true,
    ) {
        try {
            requestOptions.applyTo(builder, applyHeaders)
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
        operation: OperationInfo? = null,
    ): HttpResponse {
        val name = operationNameOf(operation, operationName)
        // Minted once per call, before the first attempt (SPEC §13).
        val keyed = keyedCallFor(method, name, requestOptions)
        val response = if (executor != null) {
            executeKeyed(keyed) { key ->
                buildExecutorRequest(
                    operation, name, method, url,
                    body?.let { RequestBody.bytes(it.encodeToByteArray(), "application/json") },
                    requestOptions, idempotencyKey = key,
                )
            }
        } else {
            requestRetrying(method, url, attempt, name, keyed = keyed) {
                request(method, url, body, requestOptions, keyed)
            }
        }
        refuseOutcomeUnknown(response)
        requireFresh(method, requestOptions, response)
        return response
    }

    private suspend fun requestRetrying(
        method: HttpMethod,
        url: String,
        attempt: Int,
        operationName: String?,
        /** The caller's word on idempotency ([ExecutorRequest.idempotent]), over the method-and-metadata rule. */
        idempotentOverride: Boolean? = null,
        /**
         * The request's own §7 policy ([ExecutorRequest.retryPolicy]), when
         * DefaultExecutor sends it: its set, attempt cap and base delay replace
         * the ones looked up by [operationName], so a download's hop 1 retries
         * §14's set behind a wrapper too. Null: look them up as before.
         */
        policy: RetryPolicy? = null,
        /** The URL the hooks see: a download's hop 1 shows no query, which can carry a signature (SPEC §9). */
        hookUrl: String = url,
        /**
         * Whether this client reads what each response tells it (SPEC §13: a
         * Fresh-After token, its origin's key support).
         * False on [executeOnStack]: the client above the executor already does.
         */
        observe: Boolean = true,
        /** The call's keyed state, for a POST of a create (SPEC §13 "Idempotency Keys"); null otherwise. */
        keyed: KeyedCall? = null,
        /**
         * The key a create handed to [executeOnStack] carries, for the error it
         * may fail with; null otherwise. The client that built the request
         * decides everything else about it, so this neither probes nor makes
         * the request retry-eligible.
         */
        handedKey: String? = null,
        send: suspend () -> HttpResponse,
    ): HttpResponse {
        val info = RequestInfo(method = method.value, url = hookUrl, attempt = attempt)
        hooks.safeOnRequestStart(info)
        // The probe is sent once and reads nothing but its origin's key support (SPEC §13).
        val probing = currentCoroutineContext()[ProbeMarker] != null
        // This attempt's send reports through it what the wire response tells
        // the client, read off the wire before its body is read.
        val wire = WireObservation(
            if (!observe) {
                null
            } else {
                { response ->
                    observeResponse(
                        response.request.url.toString(), response.status.value, response.headers,
                        cacheOnly = isCacheOnly(response.request.method, response.request.attributes.getOrNull(RequestOptions.Key), response.request.headers),
                        supportOnly = probing,
                    )
                }
            },
        )

        // Retry eligibility (SPEC §7 Gates 1+2), shared by the HTTP-status and
        // network-error paths: safe HTTP methods (GET, PUT, DELETE, HEAD) are
        // always retryable, and the per-operation `idempotent` flag can upgrade
        // others. So can a keyed create's origin honouring keys, which an
        // attempt's own answer or a probe can change: read at each decision.
        val opConfig = operationName?.let { Metadata.operations[it] }
        val opRetry = opConfig?.retry
        // A configure hook cannot change the key (RequestOptions.applyTo), so
        // every attempt sent is the keyed request this judged.
        fun isRetryable(): Boolean = idempotentOverride
            ?: (method in IDEMPOTENT_METHODS || opConfig?.idempotent == true ||
                (keyed != null && !keyed.resent && idempotency.honoured))
        // The operation's declared max is a ceiling on the caller's configured
        // attempt count, never a replacement for it (SPEC.md §2): a caller who
        // lowered maxRetries is honored, and a raised cap is still clamped to
        // the operation's declared max.
        val maxAttempts = if (probing) 1 else policy?.maxAttempts ?: computeMaxAttempts(config.maxRetries, opRetry?.maxRetries)
        val baseDelayMs = policy?.baseDelayMs ?: opRetry?.baseDelayMs ?: config.baseRetryDelay.inWholeMilliseconds
        val retryOn = policy?.retryOn ?: opRetry?.retryOn ?: RETRYABLE_STATUS_CODES
        val backoff = policy?.backoff ?: RetryPolicy.Backoff.from(opRetry?.backoff)

        val startTime = currentTimeMillis()
        // Mirror of the Swift directive loop (#517): the catch clauses only
        // classify the attempt's outcome; retry side effects (on_retry, backoff
        // sleep, the next attempt) run outside any catch, so a
        // CancellationException from the sleep propagates raw and no phantom
        // request events fire for an attempt that already ended.
        val outcome: AttemptOutcome = try {
            AttemptOutcome.Completed(withContext(wire) { send() })
        } catch (e: CancellationException) {
            // A cancelled attempt still ends: start and end pair once per attempt.
            hooks.safeOnRequestEnd(info, RequestResult(
                statusCode = 0,
                duration = (currentTimeMillis() - startTime).millisToDuration(),
                error = e,
            ))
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
            // retryable Network error. A redirect the stack refused to follow
            // is a response: its 3xx is the status the hook sees.
            val duration = currentTimeMillis() - startTime
            hooks.safeOnRequestEnd(info, RequestResult(
                statusCode = (e as? BasecampException.Api)?.httpStatus?.takeIf { it in 300..399 } ?: 0,
                duration = duration.millisToDuration(),
                error = e,
            ))
            // Raised before this attempt was sent (a configure refusal): past
            // attempt 1, an earlier attempt went out with the call's key, and
            // the error carries it (SPEC §13). On attempt 1 nothing went out.
            if (attempt > 1 && e.idempotencyKey == null) {
                e.idempotencyKey = keyed?.let { it.mintedKey ?: it.callerKey } ?: handedKey
            }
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
            // Judged on the transport's own exception, before the projection
            // replaces it: a connection never made sent nothing (SPEC §13).
            AttemptOutcome.NetworkFailure(projected, sent = !isConnectFailure(e))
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
                // A create's request that may have reached the server, with no
                // answer, on an origin whose support is unknown: one probe,
                // which can make the create retry-eligible (SPEC §13).
                if (keyed != null && outcome.sent && !isRetryable()) {
                    probeSupport(url, keyed, canResend = retryableFailure && attempt < maxAttempts)
                }
                if (config.enableRetry && isRetryable() && retryableFailure && attempt < maxAttempts) {
                    val delayMs = calculateBackoffDelay(baseDelayMs, attempt, backoff)
                    hooks.safeOnRetry(info, attempt + 1, wrapped, delayMs)
                    kotlinx.coroutines.delay(delayMs)
                    return requestRetrying(method, url, attempt + 1, operationName, idempotentOverride, policy, hookUrl, observe, keyed, handedKey, send)
                }
                // A create's lost answer carries the key it sent, and is not
                // retryable: resent blind, it can create twice (SPEC §13).
                val key = keyed?.sentKey ?: handedKey
                if (key != null) {
                    throw BasecampException.Network(wrapped.message ?: "Network error", wrapped.hint, outcome.cause, retryable = false)
                        .also { it.idempotencyKey = key }
                }
                throw wrapped
            }
        }

        val duration = currentTimeMillis() - startTime
        hooks.safeOnRequestEnd(info, RequestResult(
            statusCode = response.status.value,
            duration = duration.millisToDuration(),
        ))

        // Observed above, off the wire, unless the send handed back a response
        // its client threw (expectSuccess), which never reached the hook.
        if (!wire.observed) wire.observe?.invoke(response)

        val status = response.status.value
        // A 504 answering only-if-cached is RFC 9111's "nothing stored": the
        // request asked not to reach the origin, so a resend cannot change the
        // answer (SPEC §6 step 10). Never retried, whatever the declared set.
        val cacheMiss = status == 504 && carriesOnlyIfCached(response.request.headers)
        // SPEC §13 "Refusals": the error body's code, on a keyed POST's 400 or 409.
        val sentKey = if (method == HttpMethod.Post) response.request.headers[IdempotencyKeys.HEADER] else null
        val refusal = if (sentKey != null && (status == 400 || status == 409)) IdempotencyKeys.errorCode(bodyTextOrNull(response)) else null
        // A 400 refusing the key the SDK minted: the request goes once more
        // without it, a new request that is never retried itself.
        if (keyed?.mintedKey != null && !keyed.resent && status == 400 && refusal == IdempotencyKeys.UNSUPPORTED &&
            sentKey == keyed.mintedKey
        ) {
            keyed.resent = true
            return requestRetrying(method, url, attempt + 1, operationName, idempotentOverride, policy, hookUrl, observe, keyed, handedKey, send)
        }
        // A 409 `idempotency_in_progress` is the key's first attempt still
        // running, retried like a 503 (Retry-After honoured) on a call already
        // retry-eligible. Any other 409 is final.
        val inFlight = status == 409 && refusal == IdempotencyKeys.IN_PROGRESS
        val shouldRetry = config.enableRetry && isRetryable() && !cacheMiss && (status in retryOn || inFlight)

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
                calculateBackoffDelay(baseDelayMs, attempt, backoff)
            }

            // The hook error carries the delay that governs this very sleep
            // (SPEC §7 step 3i), as the terminal error would.
            hooks.safeOnRetry(info, attempt + 1, BasecampException.Api(
                "HTTP $status", status, retryAfterSeconds = retryAfter
            ), delayMs)

            kotlinx.coroutines.delay(delayMs)
            return requestRetrying(method, url, attempt + 1, operationName, idempotentOverride, policy, hookUrl, observe, keyed, handedKey, send)
        }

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
        /** The call's keyed state, its key minted once outside the retry loop (SPEC §13). */
        keyed: KeyedCall? = null,
    ): HttpResponse {
        requireSameOrigin(url)
        return try {
            httpClient.prepareRequest(url) {
                this.method = method
                authenticateClassified(this)
                header(HttpHeaders.UserAgent, config.userAgent)
                header(HttpHeaders.Accept, "application/json")
                header(HttpHeaders.ContentType, contentType)
                setBody(data)
                setIdempotencyKey(this, keyed)
                applyRequestOptionsClassified(this, requestOptions)
            }.execute(::observedThenRead)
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
        operation: OperationInfo? = null,
    ): HttpResponse {
        val name = operationNameOf(operation, operationName)
        val keyed = keyedCallFor(method, name, requestOptions)
        val response = if (executor != null) {
            executeKeyed(keyed) { key ->
                buildExecutorRequest(
                    operation, name, method, url, RequestBody.bytes(data, contentType), requestOptions, idempotencyKey = key,
                )
            }
        } else {
            requestRetrying(method, url, attempt, name, keyed = keyed) {
                requestBinary(method, url, data, contentType, requestOptions, keyed)
            }
        }
        refuseOutcomeUnknown(response)
        return response
    }

    /**
     * Sends a [RequestBody] (file, stream or bytes) under the same hooks and
     * retry policy as every other request, re-opening a stream per attempt;
     * through the app's executor, once, when one is configured.
     */
    suspend fun requestBodyWithRetry(
        method: HttpMethod,
        url: String,
        body: RequestBody,
        operationName: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
        operation: OperationInfo? = null,
    ): HttpResponse {
        val name = operationNameOf(operation, operationName)
        val keyed = keyedCallFor(method, name, requestOptions)
        fun build(key: String?) = buildExecutorRequest(operation, name, method, url, body, requestOptions, idempotencyKey = key)
        val response = if (executor != null) {
            executeKeyed(keyed, ::build)
        } else {
            val request = build(keyed?.mintedKey)
            // The keyless request a refused minted key is resent as (SPEC §13).
            val keyless by lazy { build(null) }
            requestRetrying(method, url, 1, name, keyed = keyed) {
                if (keyed?.resent == true) sendOnStack(keyless, httpClient) else sendOnStack(request, httpClient, keyed?.sentKey)
            }
        }
        refuseOutcomeUnknown(response)
        return response
    }

    // ------------------------------------------------------------------
    // Request executor (SPEC §13 "Request Executor")
    // ------------------------------------------------------------------

    /**
     * Describes one request as the SDK built it: the three descriptive
     * headers, the policy's Cache-Control on a GET, then the caller's validated
     * headers (which replace a same-named one). No Authorization.
     */
    internal fun buildExecutorRequest(
        operation: OperationInfo?,
        operationName: String?,
        method: HttpMethod,
        url: String,
        body: RequestBody?,
        requestOptions: RequestOptions,
        descriptiveHeaders: Boolean = true,
        retryPolicy: RetryPolicy? = null,
        /** The `Idempotency-Key` the SDK minted for the call, set before the caller's headers (SPEC §13). */
        idempotencyKey: String? = null,
    ): ExecutorRequest {
        val info = operation ?: OperationInfo(
            service = "",
            operation = operationName ?: "",
            resourceType = "",
            isMutation = method != HttpMethod.Get && method != HttpMethod.Head,
        )
        val opConfig = Metadata.operations[info.operation]
        val headers = HeadersBuilder().apply {
            set(HttpHeaders.UserAgent, config.userAgent)
            if (descriptiveHeaders) {
                set(HttpHeaders.Accept, "application/json")
                if (body != null) set(HttpHeaders.ContentType, body.contentType)
                if (method == HttpMethod.Get) {
                    cacheControlFor(requestOptions[CachePolicy.Key])?.let { set(HttpHeaders.CacheControl, it) }
                }
            }
            // After the SDK's own headers, before the caller's, which replace them (SPEC §13).
            attachFreshAfter(method, requestOptions) { name, value -> set(name, value) }
            idempotencyKey?.let { set(IdempotencyKeys.HEADER, it) }
            for ((name, value) in requestOptions.headers) {
                names().filter { it.equals(name, ignoreCase = true) }.forEach { remove(it) }
                set(name, value)
            }
        }.build()
        // Gate 2, decided once, when the call's request is built (SPEC §7, §13):
        // a keyed create is idempotent while its origin honours keys.
        val idempotent = method in IDEMPOTENT_METHODS || opConfig?.idempotent == true ||
            (isCreate(method, info.operation) && headers[IdempotencyKeys.HEADER] != null && idempotency.honoured)
        val executorOptions = requestOptions.forMethod(method)
        return ExecutorRequest(
            operation = info,
            method = method,
            url = url,
            headers = headers,
            body = body,
            idempotent = idempotent,
            requestOptions = executorOptions,
            retryPolicy = retryPolicy ?: retryPolicyFor(opConfig?.retry, idempotent),
        )
    }

    /**
     * The operation's own §7 policy, as the default stack would apply it for
     * this client: the same per-operation values, the same cap from
     * [BasecampConfig.maxRetries], and one attempt when the request is not
     * retry-eligible or retry is off.
     */
    private fun retryPolicyFor(opRetry: Metadata.RetryConfig?, idempotent: Boolean): RetryPolicy = RetryPolicy(
        maxAttempts = if (idempotent && config.enableRetry) {
            computeMaxAttempts(config.maxRetries, opRetry?.maxRetries)
        } else {
            1
        },
        retryOn = opRetry?.retryOn ?: RETRYABLE_STATUS_CODES,
        baseDelayMs = opRetry?.baseDelayMs ?: config.baseRetryDelay.inWholeMilliseconds,
        backoff = RetryPolicy.Backoff.from(opRetry?.backoff),
    )

    /**
     * Hands [request] to the app's [executor] exactly once, whatever comes
     * back, and maps the outcome (SPEC §13): a response of any status is
     * returned for the caller's status mapping; [ExecutorException.CacheMiss]
     * is `cache_miss`; [ExecutorException.Timeout] is a retryable `network`
     * (never resent here); cancellation propagates as is; a [BasecampException]
     * passes as itself; any other exception is the app's own and reaches the
     * caller, and onRequestEnd, as the same instance, unwrapped (SPEC §13 "The
     * executor's own errors are the app's"). Request hooks fire once, with
     * attempt 1; onRetry never.
     *
     * [opaqueNetworkError] keeps the executor's own exception off the caller,
     * for the download hop whose URL may carry a signature (SPEC §9): every
     * failure there is the fixed `network` error.
     */
    internal suspend fun executeOnce(
        request: ExecutorRequest,
        hookUrl: String = request.url,
        opaqueNetworkError: Boolean = false,
        /** The `Idempotency-Key` [request] carries as a keyed create, which the mapped error names (SPEC §13). */
        sentKey: String? = null,
    ): HttpResponse {
        val executor = checkNotNull(executor) { "executeOnce needs an app executor" }
        // configure mutates the default executor's native request, which an
        // app executor never builds: refused before execute (SPEC §13).
        if (request.requestOptions.configure != null) {
            throw BasecampException.Usage(
                "Request options configure is not supported with an app request executor; " +
                    "the executor receives the whole request and the call's options instead"
            )
        }
        requireSameOrigin(request.url)

        val info = RequestInfo(method = request.method.value, url = hookUrl, attempt = 1)
        hooks.safeOnRequestStart(info)
        val startTime = currentTimeMillis()
        // An observe network pass counts every GET execute (SPEC §13
        // "Reactive reads"), so a failed or cancelled one leaves its emission
        // fresh: a read may catch either and fall back to something else.
        val recorder = if (request.method == HttpMethod.Get) currentCoroutineContext()[ObserveRecorder] else null
        // An observePages cache pass reads each page's walk tag here (SPEC §13
        // "Page walks"); a failed GET counts as an answer with none.
        val tags = if (request.method == HttpMethod.Get) currentCoroutineContext()[WalkTagRecorder] else null
        // Cancellation ends the request too: start and end pair once.
        fun cancelled(e: CancellationException): Nothing {
            recorder?.record(revalidated = false)
            tags?.record(null)
            hooks.safeOnRequestEnd(
                info,
                RequestResult(statusCode = 0, duration = (currentTimeMillis() - startTime).millisToDuration(), error = e),
            )
            throw e
        }

        // Under [opaqueNetworkError] (a download's hop 1, whose URL and whatever
        // the executor says about it may carry a signature) no branch carries
        // the executor's own exception or text: every outcome is projected to
        // a fixed message with no cause (SPEC §9).
        val outcome: Any = try {
            // runCatching inside: an exception crossing withContext's boundary
            // can be replaced by a stack-trace-recovered copy, and the mapping
            // below must see the executor's own instance (SPEC §13 cause).
            withContext(ObserveRecorder.Detached + WalkTagRecorder.Detached) {
                runCatching { executor.execute(request) }
            }.getOrThrow().let { response ->
                // SPEC §13 "A final status, 200 to 599": a 1xx is an interim
                // answer the executor's stack should have consumed, and a number
                // outside 100 to 599 is no HTTP status. Either is the executor's
                // defect, refused here before §6 maps anything.
                val finalUrl = response.url
                when {
                    response.status !in 200..599 -> BasecampException.Usage(
                        "The request executor returned status ${response.status}; " +
                            "an executor returns the final response's status, 200 to 599",
                    )
                    // A final URL is where the response came from, an absolute
                    // URL; empty means none. Anything else is refused here,
                    // not left to fail in the response's materializing.
                    !finalUrl.isNullOrEmpty() && parseAbsoluteUrl(finalUrl) == null -> BasecampException.Usage(
                        "The request executor returned a final URL that is not an absolute URL",
                    )
                    else -> response
                }
            }
        } catch (e: TimeoutCancellationException) {
            // A withTimeout inside the executor that escaped it: the executor
            // gave up waiting, the caller did not cancel. The caller's own
            // withTimeout leaves this coroutine inactive, and propagates.
            if (currentCoroutineContext().isActive) {
                BasecampException.Network(EXECUTOR_TIMED_OUT, cause = e.takeUnless { opaqueNetworkError })
            } else {
                cancelled(if (opaqueNetworkError) CancellationException(DOWNLOAD_CANCELLED) else e)
            }
        } catch (e: CancellationException) {
            cancelled(if (opaqueNetworkError) CancellationException(DOWNLOAD_CANCELLED) else e)
        } catch (e: ExecutorException.CacheMiss) {
            BasecampException.CacheMiss(
                if (opaqueNetworkError) {
                    "Nothing is cached for this request"
                } else {
                    BasecampException.truncateMessage(e.message ?: "Nothing is cached for this request")
                },
                "Read it with CachePolicy.Default or NetworkOnly to fetch it",
                null,
                cause = e.takeUnless { opaqueNetworkError },
            )
        } catch (e: ExecutorException.Timeout) {
            BasecampException.Network(EXECUTOR_TIMED_OUT, cause = e.takeUnless { opaqueNetworkError })
        } catch (e: BasecampException) {
            // Already classified (e.g. an app executor wrapping DefaultExecutor).
            if (opaqueNetworkError) BasecampException.Network(message = "Network error", cause = null) else e
        } catch (e: Exception) {
            // SPEC §13: the app executor's own failure is the app's, passed
            // as the instance it threw (no network wrapping, no §9
            // projection); a download's hop 1 keeps the fixed projection.
            if (opaqueNetworkError) BasecampException.Network(message = "Network error", cause = null) else e
        }
        val duration = (currentTimeMillis() - startTime).millisToDuration()
        if (outcome is Throwable) {
            recorder?.record(revalidated = false)
            tags?.record(null)
            hooks.safeOnRequestEnd(info, RequestResult(statusCode = 0, duration = duration, error = outcome))
            throw outcome
        }
        val response = outcome as ExecutorResponse
        // SPEC §13 "Revalidated responses": the executor's notModified counts
        // on a GET answered 2xx only; a 304 returned as the status is still
        // api_error, whatever the flag says.
        val revalidated = request.method == HttpMethod.Get && response.status in 200..299 && response.notModified
        // Read before anything maps the response (SPEC §13 "Through the executor seam").
        // A 2xx the executor revalidated is a 304 answered with a stored
        // response's headers: it withdraws no key support. The flag counts as
        // above, so a write's 2xx withdraws support whatever the executor set.
        observeResponse(
            response.url?.takeIf { it.isNotEmpty() } ?: request.url, response.status, response.headers,
            cacheOnly = isCacheOnly(request.method, request.requestOptions, request.headers),
            revalidated = revalidated,
        )
        recorder?.record(revalidated)
        // SPEC §13 "Page walks": the stored tag, read on a GET answered 2xx only.
        tags?.record(response.walkTag.takeIf { response.status in 200..299 })
        hooks.safeOnRequestEnd(info, RequestResult(statusCode = response.status, duration = duration, fromCache = revalidated))
        return materialize(request, response, sentKey)
    }

    /**
     * Wraps an [ExecutorResponse] as the [HttpResponse] the service layer
     * reads, through [httpClient] — here a materializer whose engine sends
     * nothing and returns the stashed response. Its request carries the URL the
     * response came from ([ExecutorResponse.url] when the executor followed a
     * redirect: a walk resolves and validates next links against it) and the
     * headers the SDK built, so the status mapper can read Cache-Control.
     */
    private suspend fun materialize(request: ExecutorRequest, response: ExecutorResponse, sentKey: String?): HttpResponse =
        httpClient.request(response.url?.takeIf { it.isNotEmpty() } ?: request.url) {
            method = request.method
            sentKey?.let { attributes.put(SENT_IDEMPOTENCY_KEY, it) }
            request.headers.forEach { name, values ->
                // The framing headers describe a body this request does not carry.
                if (MATERIALIZER_DROPPED_HEADERS.none { it.equals(name, ignoreCase = true) }) {
                    headers.appendAll(name, values)
                }
            }
            attributes.put(MaterializedResponseKey, response)
        }

    /**
     * [DefaultExecutor]: today's stack for one [ExecutorRequest] — auth, retry
     * (honouring [ExecutorRequest.idempotent]), caller options and configure,
     * the Ktor client beneath — returning the final response read whole.
     */
    internal suspend fun executeOnStack(request: ExecutorRequest): ExecutorResponse {
        // SPEC §14: a download's hop 1 never follows a redirect, whoever hands
        // the stack the request (a wrapper over DefaultExecutor included). The
        // stack knows it by its operation, as the other SDKs do, and sends it
        // on the download's hop-1 client, so the 3xx goes back to the SDK,
        // which fetches hop 2 bare itself.
        if (request.operation.operation !in DOWNLOAD_OPERATIONS) {
            return answerOf(request, sendRetrying(request, httpClient))
        }
        return withDownloadHop1Client { client -> answerOf(request, sendRetrying(request, client)) }
    }

    /**
     * Runs [block] on the client a download's hop 1 is sent on (SPEC §14
     * "Hop Transports"): this client as it is, less redirect following, so
     * the 3xx comes back to the SDK. A caller's [HttpClient] keeps its
     * plugins (auth, cookies, DefaultRequest, logging, its HttpTimeout) and
     * gets no SDK timeout, as on every other API request; the SDK's own
     * client keeps the budget it installed. A caller's client with an
     * explicitly installed HttpRedirect, which would follow, gets the engine
     * alone instead. Whatever [block] reads from a response it reads inside.
     */
    internal suspend fun <T> withDownloadHop1Client(block: suspend (HttpClient) -> T): T =
        if (callerClient) {
            // The caller's configuration replayed on their engine, managing
            // none of it. Released, not closed: close() would also close the
            // replayed plugins, and a plugin's state can be the caller's own
            // object (a cookie storage passed in), shared with their client.
            val client = derivedWithoutRedirects(httpClient)
            if (client.pluginOrNull(HttpRedirect) != null) {
                // followRedirects governs only the HttpRedirect Ktor installs
                // itself: one the caller installed explicitly is replayed and
                // would follow hop 1's redirect to the storage host with every
                // plugin of theirs. Hop 1 runs on the engine alone instead.
                client.releaseSharingEngine()
                bareClient(configuredTimeoutMillis).use { block(it) }
            } else {
                try {
                    block(client)
                } finally {
                    client.releaseSharingEngine()
                }
            }
        } else {
            bareClient(requestTimeoutMillis).use { block(it) }
        }

    /**
     * The client a download's hop 2 (the signed storage URL) is sent on when
     * the SDK is not under an app executor (SPEC §14 "Hop Transports"): this
     * client's engine and nothing else of it, so the caller's engine-level
     * settings (proxy, TLS) apply and no plugin of theirs — auth, cookies,
     * default headers — reaches the storage host; no redirect following, and
     * the configured timeout as hop 2's idle bound, never a whole-request cap
     * ([installStorageHopTimeout]). With a finite timeout, the connect and
     * socket budgets it installs take the place of the engine's own for this
     * request; with an infinite one, the engine's own stand. On an engine
     * without the timeout capability it installs nothing, and the SDK's own
     * bounds in fetchSigned hold alone.
     * Built per download, on an engine it does not manage: the caller closes it.
     */
    internal fun downloadHop2Client(): HttpClient = storageHopClient(httpClient.engine, configuredTimeoutMillis)

    /**
     * [source] with its configuration replayed (Ktor's one way to keep a
     * client's plugins), less redirect following, on its engine, and never
     * managing that engine. [HttpClient.config] would carry the caller's
     * manageEngine, and a managing client closes an engine that does no
     * reference counting (one not on HttpClientEngineBase) when its job ends:
     * the caller's client would stop working after one download. So the
     * replayed configuration is taken from inside config's block, which then
     * stops config before it builds anything, and handed to the public
     * constructor, which does not manage the engine.
     */
    private fun derivedWithoutRedirects(source: HttpClient): HttpClient {
        var replayed: HttpClientConfig<*>? = null
        try {
            source.config {
                followRedirects = false
                expectSuccess = false
                replayed = this
                throw ConfigCaptured
            }
        } catch (_: ConfigCaptured) {
        }
        return HttpClient(source.engine, checkNotNull(replayed))
    }

    private object ConfigCaptured : RuntimeException() {
        private fun readResolve(): Any = ConfigCaptured
        override fun fillInStackTrace(): Throwable = this
    }

    /** [BasecampConfig.timeout] as a budget, null when infinite. */
    private val configuredTimeoutMillis: Long?
        get() = config.timeout.takeIf { it.isFinite() }?.inWholeMilliseconds

    private fun bareClient(timeoutMs: Long?): HttpClient = HttpClient(httpClient.engine) {
        followRedirects = false
        expectSuccess = false
        if (timeoutMs != null) {
            install(HttpTimeout) {
                requestTimeoutMillis = timeoutMs
                connectTimeoutMillis = timeoutMs
                socketTimeoutMillis = timeoutMs
            }
        }
    }

    private suspend fun sendRetrying(request: ExecutorRequest, client: HttpClient): HttpResponse =
        requestRetrying(
            request.method, request.url, 1, request.operation.operation, request.idempotent,
            // The request's own policy, as the SDK built it: for a download's
            // hop 1 that is §14's set, which no operation lookup finds. A
            // hand-built request with none gets the operation's declared one.
            if (request.retryPolicy === RetryPolicy.OPERATION_DEFAULT) declaredPolicy(request) else request.retryPolicy,
            if (request.operation.operation in DOWNLOAD_OPERATIONS) displayUrl(request.url) else request.url,
            observe = false,
            // An app executor wrapping this stack sees the error before the
            // client above it does: a create's says there that it may not be
            // resent blind (SPEC §13 "The key on an ambiguous failure").
            handedKey = request.headers[IdempotencyKeys.HEADER].takeIf { isCreate(request.method, request.operation.operation) },
        ) { sendOnStack(request, client) }

    /** The operation's declared policy for [request], under this client's settings (SPEC §13 item 2). */
    private fun declaredPolicy(request: ExecutorRequest): RetryPolicy =
        if (request.operation.operation in DOWNLOAD_OPERATIONS) {
            downloadRetryPolicy(config)
        } else {
            retryPolicyFor(Metadata.operations[request.operation.operation]?.retry, request.idempotent)
        }

    private suspend fun answerOf(request: ExecutorRequest, response: HttpResponse): ExecutorResponse {
        // A 504 answering an only-if-cached that configure alone added is
        // "nothing stored" (SPEC §13), but a wrapper above judges [request],
        // which never carried the directive, and would resend it: surfaced as
        // the cache miss, which nothing resends. A request that carried the
        // directive already gets its 504, as every wrapper expects.
        if (response.status.value == 504 && carriesOnlyIfCached(response.request.headers) &&
            !carriesOnlyIfCached(request.headers)
        ) {
            throw ExecutorException.CacheMiss()
        }
        val finalUrl = response.request.url.toString()
        return ExecutorResponse(
            status = response.status.value,
            headers = response.headers,
            body = if (leavesBodyUnread(request.operation.operation, response)) ByteArray(0) else response.readRawBytes(),
            url = finalUrl.takeIf { it != request.url },
        )
    }

    /**
     * One attempt of [request] on the Ktor client, in the stack's order:
     * authentication, the SDK's headers, the body, then the caller's options
     * (headers, values, configure).
     */
    private suspend fun sendOnStack(request: ExecutorRequest, client: HttpClient, sentKey: String? = null): HttpResponse {
        requireSameOrigin(request.url)
        // A file on a slow link outlasts any whole-request budget while its
        // bytes still move, so on the client the SDK built only a silence ends it.
        val streams = request.body != null && request.body.source !is RequestBody.Source.Bytes
        var silence = requestTimeoutMillis?.takeIf { streams }?.let(::UploadSilence)
        return try {
            val statement = client.prepareRequest(request.url) {
                this.method = request.method
                sentKey?.let { attributes.put(SENT_IDEMPOTENCY_KEY, it) }
                authenticateClassified(this)
                // What the auth strategy set wins over a same-named header the
                // request carries (a hand-built or wrapper's Authorization), as
                // it does on every other stack.
                val strategySet = attributes.getOrNull(AUTH_HEADER_NAMES).orEmpty()
                request.headers.forEach { name, values ->
                    // The body's own content type is set with it below.
                    if (!name.equals(HttpHeaders.ContentType, ignoreCase = true) &&
                        strategySet.none { it.equals(name, ignoreCase = true) }
                    ) {
                        headers.remove(name)
                        headers.appendAll(name, values)
                    }
                }
                request.body?.let { setRequestBody(this, it) { sent -> silence?.sent(sent) } }
                // The caller's headers already sit in request.headers, as the
                // executor (or a wrapper of it) left them: applying them again
                // would undo a wrapper's replacement. Values and configure only.
                applyRequestOptionsClassified(this, request.requestOptions, applyHeaders = false)
                // A `timeout { }` in the caller's configure stands alone.
                if (getCapabilityOrNull(HttpTimeoutCapability) != null) silence = null
                silence?.let {
                    timeout {
                        requestTimeoutMillis = HttpTimeoutConfig.INFINITE_TIMEOUT_MS
                        // Only for an engine that a cancelled call can't interrupt.
                        // CIO's counts the wait for an answer from the first byte
                        // sent, so it would end an upload that is still moving.
                        socketTimeoutMillis =
                            if (client.engineIsCio()) HttpTimeoutConfig.INFINITE_TIMEOUT_MS else it.longestWaitMillis
                    }
                }
            }
            val send = suspend { statement.execute { observedThenRead(it, request.operation.operation) } }
            silence?.enforce(send) ?: send()
        } catch (e: ResponseException) {
            e.response
        }
    }

    /**
     * Builds [operation]'s request without sending it (SPEC §13 "Prepared
     * Requests"): the headers [buildExecutorRequest] gives every request, a
     * Content-Length when the body's length is known, and whatever the
     * [AuthStrategy] sets, applied now. Under an app [executor] no credential
     * is added: the app's runtime authorizes its own requests.
     */
    internal suspend fun <T> prepare(
        operation: OperationInfo,
        method: HttpMethod,
        requestUrl: String,
        body: RequestBody?,
        requestOptions: RequestOptions,
        decoder: (String) -> T,
    ): PreparedRequest<T> {
        requireSameOrigin(requestUrl)
        val request = buildExecutorRequest(
            operation, operation.operation, method, requestUrl, body, requestOptions,
            idempotencyKey = keyedCallFor(method, operation.operation, requestOptions)?.mintedKey,
        )
        val headers = HeadersBuilder().apply {
            appendAll(request.headers)
            body?.length?.let { set(HttpHeaders.ContentLength, it.toString()) }
            if (executor == null) {
                val builder = HttpRequestBuilder().apply { this.method = method; url(requestUrl) }
                try {
                    authenticateClassified(builder)
                } catch (e: AuthPhaseFailure) {
                    throw e.original
                }
                for (name in builder.attributes.getOrNull(AUTH_HEADER_NAMES).orEmpty()) {
                    remove(name)
                    appendAll(name, builder.headers.getAll(name).orEmpty())
                }
            }
        }.build()
        return PreparedRequest(operation, method, requestUrl, headers, body, json, decoder)
    }

    /**
     * Sets [body] on [builder]: bytes as they are, a file or stream as a
     * streaming body opened when the engine writes it (so once per attempt),
     * with Ktor's upload progress forwarded to [RequestBody.onProgress] and
     * [onSent] given the size of each chunk of a streaming body as it is written.
     */
    private fun setRequestBody(builder: HttpRequestBuilder, body: RequestBody, onSent: (Int) -> Unit) {
        // A content type that does not parse is the caller's, refused as usage:
        // raised inside the attempt it would read as a retryable network error.
        val contentType = try {
            ContentType.parse(body.contentType)
        } catch (e: Exception) {
            throw BasecampException.Usage(
                "Request body content type does not parse: " + BasecampException.truncateMessage(body.contentType),
            )
        }
        when (val source = body.source) {
            is RequestBody.Source.Bytes -> builder.setBody(ByteArrayContent(source.bytes, contentType))
            else -> builder.setBody(object : OutgoingContent.WriteChannelContent() {
                override val contentType: ContentType = contentType
                override val contentLength: Long? = body.length
                override suspend fun writeTo(channel: ByteWriteChannel) {
                    val source = body.open()
                    val chunk = ByteArray(8 * 1024)
                    try {
                        while (true) {
                            val read = source.readAvailable(chunk, 0, chunk.size)
                            if (read < 0) break
                            channel.writeFully(chunk, 0, read)
                            channel.flush()
                            onSent(read)
                        }
                    } catch (e: Throwable) {
                        // Releases the file or producer behind it.
                        source.cancel(e)
                        throw e
                    }
                    // A source that failed reads as its end too.
                    source.closedCause?.let { throw it }
                }
            })
        }
        body.onProgress?.let { report -> builder.onUpload { sent, total -> report(sent, total) } }
    }

    // ------------------------------------------------------------------
    // Read-your-writes tokens and idempotency keys (SPEC §13)
    // ------------------------------------------------------------------

    /** The operation a request belongs to: its [OperationInfo]'s, else the name the call passed. */
    private fun operationNameOf(operation: OperationInfo?, operationName: String?): String? =
        operation?.operation?.takeIf { it.isNotEmpty() } ?: operationName

    /**
     * A POST that sent twice can create twice (SPEC §13 "Which requests carry
     * a key"): one of a named operation not known to be idempotent. A name the
     * SDK has no metadata for, from an app's own [com.basecamp.sdk.services.BaseService],
     * is one.
     */
    private fun isCreate(method: HttpMethod, operation: String?): Boolean =
        method == HttpMethod.Post && !operation.isNullOrEmpty() && Metadata.operations[operation]?.idempotent != true

    /**
     * The call's keyed state (SPEC §13 "Idempotency Keys"): for a create, the
     * key the SDK mints now, once per call, unless the caller passed their own
     * (theirs, validated up front, is sent as given). Null for every other
     * request.
     */
    private fun keyedCallFor(method: HttpMethod, operation: String?, requestOptions: RequestOptions): KeyedCall? {
        if (!isCreate(method, operation)) return null
        val callerKey = IdempotencyKeys.callerKey(requestOptions.headers)
        return KeyedCall(mintedKey = if (callerKey == null) IdempotencyKeys.mint() else null, callerKey = callerKey)
    }

    /**
     * Sets the call's minted key on an attempt, before the caller's headers,
     * and records the key the attempt sends for the error it may map to.
     */
    private fun setIdempotencyKey(builder: HttpRequestBuilder, keyed: KeyedCall?) {
        if (keyed == null || keyed.resent) return
        keyed.mintedKey?.let { builder.header(IdempotencyKeys.HEADER, it) }
        keyed.sentKey?.let { builder.attributes.put(SENT_IDEMPOTENCY_KEY, it) }
    }

    /**
     * Hands a call's request to the app's executor once, as [build] makes it
     * with the call's minted key; and, when the server refuses that key with a
     * 400 `idempotency_unsupported`, the same request without it, once more
     * (SPEC §13 "Refusals"). An error either fails with names the key the
     * request sent.
     */
    private suspend fun executeKeyed(keyed: KeyedCall?, build: (String?) -> ExecutorRequest): HttpResponse {
        val first = executeNaming(build(keyed?.mintedKey), keyed?.sentKey)
        if (keyed?.mintedKey == null || first.status.value != 400 ||
            IdempotencyKeys.errorCode(bodyTextOrNull(first)) != IdempotencyKeys.UNSUPPORTED
        ) {
            return first
        }
        keyed.resent = true
        return executeNaming(build(null), null)
    }

    private suspend fun executeNaming(request: ExecutorRequest, sentKey: String?): HttpResponse = try {
        executeOnce(request, sentKey = sentKey)
    } catch (e: BasecampException) {
        if (sentKey == null || e.idempotencyKey != null) throw e
        // A keyed create's network error is not retryable: resent blind, it
        // can create twice (SPEC §13 "The key on an ambiguous failure").
        throw (if (e is BasecampException.Network && e.retryable) {
            BasecampException.Network(e.message ?: "Network error", e.hint, e.cause ?: e, retryable = false)
        } else {
            e
        }).also { it.idempotencyKey = sentKey }
    }

    /**
     * Fails a keyed create the server refused with an outcome it cannot know
     * (SPEC §13 "The outcome-unknown error"): a 409 `idempotency_outcome_unknown`
     * or `idempotency_unreplayable`, or a 410 `idempotency_key_expired`.
     */
    private suspend fun refuseOutcomeUnknown(response: HttpResponse) {
        val key = response.request.attributes.getOrNull(SENT_IDEMPOTENCY_KEY) ?: return
        val status = response.status.value
        if (status != 409 && status != 410) return
        val body = bodyTextOrNull(response)
        if (!IdempotencyKeys.isOutcomeUnknown(status, IdempotencyKeys.errorCode(body))) return
        val message = body?.let {
            runCatching {
                ((json.parseToJsonElement(it) as? kotlinx.serialization.json.JsonObject)?.get("error")
                    as? kotlinx.serialization.json.JsonPrimitive)?.takeIf { p -> p.isString }?.content
            }.getOrNull()
        }?.takeIf { it.isNotBlank() }
        throw OutcomeUnknownException(
            idempotencyKey = key,
            httpStatus = status,
            message = BasecampException.truncateMessage(message ?: OutcomeUnknownException.DEFAULT_MESSAGE),
            requestId = response.headers["X-Request-Id"],
        )
    }

    /**
     * SPEC §13 "Probe on ambiguity": a keyed create's response was lost (a
     * network error once the request may have been sent; never a status,
     * which is an answer), while its origin's support is unknown. One
     * `GetMyProfile` on the create's account, through the generated method
     * and this stack, single attempt, carrying no `Fresh-After`, none of the
     * call's options and no key; only its headers count (support), and its
     * body, status and any failure are discarded. At most once per call, never
     * while support is known, never under an app executor.
     */
    private suspend fun probeSupport(url: String, keyed: KeyedCall, canResend: Boolean) {
        if (keyed.probed || keyed.resent || executor != null || !idempotency.unknown) return
        // Only when the resend could follow (SPEC §13 "Probe on ambiguity"):
        // the client retries at all, with an attempt left, and would resend
        // this kind of failure on an honoured origin, which excludes
        // HttpTimeout's request timeout. Every body this client sends can be
        // sent again (a String, bytes, or a RequestBody, whose every source
        // reopens), and the call's own time is spent only when its coroutine
        // is no longer active: the caller cancelled it, or a withTimeout over
        // the whole call expired.
        if (!config.enableRetry || !canResend) return
        if (!currentCoroutineContext().isActive) return
        val send = probe ?: return
        val account = accountOf(url) ?: return
        keyed.probed = true
        try {
            withContext(ProbeMarker()) { send(account) }
        } catch (e: CancellationException) {
            if (!currentCoroutineContext().isActive) throw e
        } catch (_: Exception) {
            // Discarded: only what its response said about support counts.
        }
    }

    /** The account a generated request addresses: the first path segment past the base URL's path, when it is a number. */
    private fun accountOf(url: String): String? {
        val base = runCatching { Url(config.baseUrl) }.getOrNull() ?: return null
        val path = runCatching { Url(url) }.getOrNull()?.encodedPath ?: return null
        val prefix = base.encodedPath.trimEnd('/') + "/"
        if (!path.startsWith(prefix)) return null
        return path.removePrefix(prefix).substringBefore('/').takeIf { it.isNotEmpty() && it.all { c -> c in '0'..'9' } }
    }

    private suspend fun bodyTextOrNull(response: HttpResponse): String? = try {
        response.bodyAsText()
    } catch (e: CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }

    /**
     * Sets a GET's or HEAD's `Fresh-After` to the jar's live tokens, and
     * `Cache-Control: no-cache` unless the SDK set one of its own (SPEC §13
     * "Attach"), through [set]. Nothing on a cache-only read (the
     * [CachePolicy.CacheOnly] policy, or a caller `Cache-Control` header
     * carrying `only-if-cached`, which is applied after this and so is read
     * from the options here), under [FreshnessMode.Omit], or with no live token.
     */
    internal fun attachFreshAfter(
        method: HttpMethod,
        requestOptions: RequestOptions,
        hasCacheControl: Boolean = method == HttpMethod.Get && cacheControlFor(requestOptions[CachePolicy.Key]) != null,
        set: (String, String) -> Unit,
    ) {
        val callerCacheOnly = carriesOnlyIfCached(
            Headers.build {
                requestOptions.headers
                    .filterKeys { it.equals(HttpHeaders.CacheControl, ignoreCase = true) }
                    .values.forEach { append(HttpHeaders.CacheControl, it) }
            },
        )
        val reads = (method == HttpMethod.Get || method == HttpMethod.Head) &&
            requestOptions[CachePolicy.Key] != CachePolicy.CacheOnly && !callerCacheOnly &&
            requestOptions[FreshnessMode.Key] != FreshnessMode.Omit
        val tokens = if (reads) freshAfter.sendable() else emptyList()
        if (tokens.isNotEmpty()) {
            set(FreshAfterJar.FRESH_AFTER, tokens.joinToString(FreshAfterJar.SEPARATOR))
            if (!hasCacheControl) set(HttpHeaders.CacheControl, "no-cache")
        }
    }

    /**
     * Reads what a response tells the client (SPEC §13), before anything maps
     * it, whatever its status: what it says about its origin's `Idempotency-Key`
     * support, and its `Fresh-After` token. Only support from the probe ([supportOnly]). Nothing from a cache-only read
     * ([cacheOnly], as [isCacheOnly] judges the request as sent: its answer
     * came from a store) or from a response off the API origin.
     */
    internal fun observeResponse(
        responseUrl: String,
        status: Int,
        received: Headers,
        cacheOnly: Boolean,
        revalidated: Boolean = false,
        supportOnly: Boolean = false,
    ) {
        // SPEC §13 "Capture": only a response to a request on the API origin,
        // judged by the URL that response answered (a redirect's last hop),
        // the origin tokens are sent to. No localhost carve-out: a second
        // loopback port is another origin.
        val origin = isSameOrigin(responseUrl, config.baseUrl)
        if (origin && !cacheOnly) {
            idempotency.observe(status, received, revalidated)
            if (supportOnly) return
            FreshAfterJar.tokenOf(received)?.let { freshAfter.capture(it) }
        }
    }

    /**
     * A streamed [response], its status and headers in and its body not yet
     * read: observed now, for the attempt [requestRetrying] is running (its
     * [WireObservation]), then buffered as `HttpClient.request` buffers it,
     * unless [operation] [leavesBodyUnread].
     */
    private suspend fun observedThenRead(response: HttpResponse, operation: String? = null): HttpResponse {
        currentCoroutineContext()[WireObservation]?.let { wire ->
            wire.observe?.invoke(response)
            wire.observed = true
        }
        return readUnlessResolving(operation, response)
    }

    /** [response] with its body in memory, or unread and discarded when [operation] [leavesBodyUnread]. */
    internal suspend fun readUnlessResolving(operation: String?, response: HttpResponse): HttpResponse =
        if (leavesBodyUnread(operation, response)) response else response.call.save().response

    /**
     * Whether `ResolveDownloadURL` settles on [response]'s status and headers
     * alone: a redirect, or the file itself, of any size, from a server without
     * signed URLs (SPEC §14 "Temporary Download URL Handoff").
     */
    private fun leavesBodyUnread(operation: String?, response: HttpResponse): Boolean =
        operation == RESOLVE_DOWNLOAD_OPERATION &&
            (response.status.isSuccess() || response.status.value in REDIRECT_STATUSES)

    /**
     * [FreshnessMode.Require] (SPEC §13): a GET or HEAD whose response maps to
     * success fails unless the server answered `Freshness: fresh`; a
     * cache-only read always does. Never resent. An error status passes, to
     * surface as itself.
     */
    private fun requireFresh(method: HttpMethod, requestOptions: RequestOptions, response: HttpResponse) {
        if ((method == HttpMethod.Get || method == HttpMethod.Head) &&
            requestOptions[FreshnessMode.Key] == FreshnessMode.Require &&
            response.status.isSuccess()
        ) {
            // A cache-only read, or an answer from off the API origin (a read
            // redirected elsewhere; materialize requests an executor's answered
            // URL), is unknown whatever it says (SPEC §13). Cache-only as the
            // request was sent, after configure: a store's answer to it
            // confirms nothing, whatever asked for it.
            val freshness = if (isCacheOnly(method, requestOptions, response.request.headers) ||
                !isSameOrigin(response.request.url.toString(), config.baseUrl)
            ) {
                null
            } else {
                FreshAfterJar.freshnessOf(response.headers)
            }
            if (freshness != "fresh") throw NotConfirmedException(freshness ?: "unknown", response.status.value)
        }
    }

    /**
     * Attach-point backstop: refuse to attach credentials to a foreign origin.
     * Localhost is carved out for dev/test. Mirrors the same-origin guard used
     * for pagination Link headers. Development HTTP hosts get no such carve-out
     * (an HTTPS exemption only): a listed host is reached only as the base origin.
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
        /** The header names the [AuthStrategy] set on a request. */
        internal val AUTH_HEADER_NAMES: AttributeKey<Set<String>> = AttributeKey("com.basecamp.sdk.AuthHeaderNames")

        /**
         * The `Idempotency-Key` a keyed create's request sent (SPEC §13): set
         * only on such a request, so the error its answer maps to names it.
         */
        internal val SENT_IDEMPOTENCY_KEY: AttributeKey<String> = AttributeKey("com.basecamp.sdk.SentIdempotencyKey")

        /** The origin of a request's first hop, carried onto its redirect hops. */
        private val FIRST_HOP_ORIGIN: AttributeKey<String> = AttributeKey("com.basecamp.sdk.FirstHopOrigin")

        /** Redirect hops the SDK's client follows before surfacing the 3xx (Ktor's own send cap is 20). */
        internal const val MAX_REDIRECT_HOPS = 10

        private const val EXECUTOR_TIMED_OUT = "Network error: the request executor timed out"
        private const val DOWNLOAD_CANCELLED = "The download was cancelled"

        /** The operation a download's hop 1 carries (SPEC §14): the stack never follows its redirect. */
        internal const val DOWNLOAD_OPERATION = "DownloadURL"

        /** The same hop 1, resolved to its redirect's address alone (SPEC §14 "Temporary Download URL Handoff"). */
        internal const val RESOLVE_DOWNLOAD_OPERATION = "ResolveDownloadURL"

        /** Every operation whose request is a download's hop 1. */
        internal val DOWNLOAD_OPERATIONS = setOf(DOWNLOAD_OPERATION, RESOLVE_DOWNLOAD_OPERATION)

        private val HOP_COUNT: AttributeKey<Int> = AttributeKey("com.basecamp.sdk.RedirectHop")

        /**
         * The origin only of a 3xx's Location, resolved against the request:
         * never its path or query, which can carry a signature (SPEC §13
         * "Redirect Handling"). Null without a Location.
         */
        internal fun locationOrigin(requestUrl: Url, location: String?): String? = location?.let {
            runCatching {
                val u = URLBuilder(requestUrl).takeFrom(it).build()
                // Only an http(s) Location has an origin: for another scheme
                // (data:, about:) the parser puts the payload in the host.
                if (u.protocol.name != "http" && u.protocol.name != "https") return@runCatching null
                com.basecamp.sdk.originOf(u)
            }.getOrNull()
        }

        /** The api_error a 3xx the stack did not follow surfaces as. */
        internal fun redirectNotFollowed(
            status: Int,
            origin: String?,
            why: String? = null,
            headers: Headers = Headers.Empty,
        ): BasecampException =
            BasecampException.fromHttpStatus(
                status,
                "Redirect (HTTP $status) " + (origin?.let { "to $it " } ?: "with no usable Location ") +
                    "was not followed" + (why?.let { ": $it" } ?: ""),
                // The 3xx is a response like any other (SPEC §6): its request id
                // and Retry-After ride on the error.
                requestId = headers["X-Request-Id"],
                retryAfterSeconds = parseRetryAfter(headers[HttpHeaders.RetryAfter]),
            )

        /**
         * After a hop's answer, on the SDK's own client: a redirect the SDK will
         * not follow is an api_error carrying the 3xx, raised here so no further
         * hop is sent. That is a hop off the API origin under `configure`
         * (whose changes are not known by name and could be a credential), a
         * hop from https down to http, and a redirect past [MAX_REDIRECT_HOPS].
         */
        internal fun refuseUnfollowedRedirect(request: HttpRequestBuilder, response: HttpResponse, apiBaseUrl: String) {
            val status = response.status.value
            if (status !in 300..399 || status == 304) return
            val location = response.headers[HttpHeaders.Location] ?: return
            // A Location that does not parse is not followed: api_error here,
            // not the transport's parse failure (retried as a network error).
            val origin = locationOrigin(response.request.url, location)
                ?: throw redirectNotFollowed(status, null, "its Location does not parse", response.headers)
            // HOP_COUNT counts requests, so this 3xx is redirect number [hops]:
            // the first $MAX_REDIRECT_HOPS are followed.
            // A hop from https down to http would send the request in
            // plaintext. Ktor's HttpRedirect refuses it by default
            // (allowHttpsDowngrade = false); refusing it here too keeps the
            // policy the SDK's, whatever the plugin's configuration.
            if (response.request.url.protocol.name == "https" && origin.startsWith("http://")) {
                throw redirectNotFollowed(status, origin, "it would downgrade the request from https to http", response.headers)
            }
            // A write is never followed, on any origin: its 3xx is its answer
            // (SPEC §13 "Redirect Handling"). bc3 302s a recurring schedule
            // entry's PUT to its occurrence, which takes a PUT as a one-off
            // edit of that occurrence. Ktor's HttpRedirect follows only GET
            // and HEAD by default; refusing here keeps the rule the SDK's,
            // whatever the plugin's configuration.
            val method = response.request.method
            if (method != HttpMethod.Get && method != HttpMethod.Head) {
                throw redirectNotFollowed(status, origin, "the SDK does not follow a redirect of a ${method.value} request", response.headers)
            }
            val hops = request.attributes.getOrNull(HOP_COUNT) ?: 1
            if (hops > MAX_REDIRECT_HOPS) {
                throw redirectNotFollowed(status, origin, "more than $MAX_REDIRECT_HOPS redirects", response.headers)
            }
            val configure = request.attributes.getOrNull(RequestOptions.Key)?.configure
            if (configure != null && !isSameOrigin(URLBuilder(response.request.url).takeFrom(location).buildString(), apiBaseUrl)) {
                throw redirectNotFollowed(
                    status, origin, "a call whose request options set configure is not redirected off the API origin", response.headers,
                )
            }
        }

        /**
         * Runs on every hop of a request on the client the SDK builds (SPEC §13
         * "Redirect Handling"): a hop that leaves the first hop's origin carries
         * no credential, so Authorization, Cookie and every header the
         * [AuthStrategy] set are removed (Ktor's HttpRedirect drops only
         * Authorization), and the caller's request-option headers with them.
         */
        internal fun stripCredentialsOffOrigin(request: HttpRequestBuilder) {
            request.attributes.put(HOP_COUNT, (request.attributes.getOrNull(HOP_COUNT) ?: 0) + 1)
            // Origins compare case-insensitively (RFC 3986 §6.2.2.1).
            val origin = Url(request.url.buildString()).let {
                "${it.protocol.name.lowercase()}://${it.host.lowercase()}:${it.port}"
            }
            val first = request.attributes.getOrNull(FIRST_HOP_ORIGIN)
            if (first == null) {
                request.attributes.put(FIRST_HOP_ORIGIN, origin)
            } else if (first != origin) {
                // An allowlist, not a deny-list: a header the SDK cannot name
                // (a wrapper's, through DefaultExecutor) never leaves the
                // origin. Only User-Agent, Accept and, with a body, Content-Type
                // go on, and none of those the auth strategy set or changed.
                val byStrategy = request.attributes.getOrNull(AUTH_HEADER_NAMES).orEmpty().map { it.lowercase() }.toSet()
                val hasBody = request.body !is EmptyContent
                val kept = CROSS_ORIGIN_HEADERS.filter { it != HttpHeaders.ContentType || hasBody }
                    .map { it.lowercase() }.toSet() - byStrategy
                request.headers.names().filter { it.lowercase() !in kept }.forEach { request.headers.remove(it) }
            }
        }

        /** The only headers a redirect hop that leaves the first hop's origin carries. */
        private val CROSS_ORIGIN_HEADERS = listOf(HttpHeaders.UserAgent, HttpHeaders.Accept, HttpHeaders.ContentType)

        /** Headers a materialized request cannot carry without a body. */
        private val MATERIALIZER_DROPPED_HEADERS = listOf(
            HttpHeaders.ContentType, HttpHeaders.ContentLength, HttpHeaders.TransferEncoding, HttpHeaders.Upgrade,
        )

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
        internal fun calculateBackoffDelay(
            baseDelayMs: Long,
            attempt: Int,
            backoff: RetryPolicy.Backoff = RetryPolicy.Backoff.Exponential,
        ): Long {
            val base = baseDelayMs.coerceAtLeast(0L)
            // The policy's curve (SPEC §13 RetryPolicy.backoff): constant keeps
            // the base, linear grows by it each retry, exponential doubles it.
            // Each is held under the ceiling the same way.
            val multiplier = when (backoff) {
                RetryPolicy.Backoff.Constant -> 1L
                RetryPolicy.Backoff.Linear -> attempt.coerceAtLeast(1).toLong()
                RetryPolicy.Backoff.Exponential -> 1L shl (attempt - 1).coerceIn(0, 62)
            }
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

    /** [sent]: whether the request may have reached the server (a connection was made). */
    class NetworkFailure(val cause: Throwable, val sent: Boolean) : AttemptOutcome
}

/**
 * One attempt of [BasecampHttpClient]'s retry loop: how it reads what a
 * response tells the client ([observe], null when the client above an executor
 * already reads it), and whether the send already did, off the wire, before
 * the body was read (SPEC §13 "Capture": whatever the body then does).
 */
internal class WireObservation(
    val observe: ((HttpResponse) -> Unit)?,
) : kotlin.coroutines.AbstractCoroutineContextElement(Key) {
    var observed: Boolean = false

    companion object Key : kotlin.coroutines.CoroutineContext.Key<WireObservation>
}

/**
 * Marks the probe's coroutine (SPEC §13 "Probe on ambiguity"): its request is
 * sent once and its response read for its origin's key support alone.
 */
internal class ProbeMarker : kotlin.coroutines.AbstractCoroutineContextElement(Key) {
    companion object Key : kotlin.coroutines.CoroutineContext.Key<ProbeMarker>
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

/**
 * Ends a client that replays a caller's configuration without closing it: its
 * job completes, so it detaches from the engine it shares and the engine can
 * still close, and nothing else is touched. [HttpClient.close] would close the
 * plugins it replayed, whose state can be the caller's own object (a cookie
 * storage passed in), still in use by the caller's client.
 */
internal fun HttpClient.releaseSharingEngine() {
    (coroutineContext[Job] as? CompletableJob)?.complete()
}

/** Named by Ktor's own coroutine name for the engine: the SDK doesn't depend on CIO. */
private fun HttpClient.engineIsCio(): Boolean =
    engine.coroutineContext[CoroutineName]?.name?.startsWith("ktor-cio") == true

/**
 * Ends a file or stream upload once none of it has moved for [millis], the wait
 * for the answer included, and never for how long the whole takes.
 *
 * The SDK sees a chunk leave for Ktor's buffers and the system's, not for the
 * network. They can hold [BUFFERED] bytes, so a slow link looks silent while
 * they drain: each [BUFFERED_PER_WAIT] that may still be in them earns another
 * [millis].
 */
private class UploadSilence(private val millis: Long) {
    private val moves = Channel<Unit>(Channel.CONFLATED)

    @Volatile
    private var sent = 0L

    /** Within what an engine's own socket timeout takes: OkHttp refuses more than an Int. */
    val longestWaitMillis: Long get() = waitMillis(BUFFERED).coerceAtMost(Int.MAX_VALUE.toLong())

    private fun waitMillis(sent: Long) = millis + millis * minOf(sent, BUFFERED) / BUFFERED_PER_WAIT

    fun sent(bytes: Int) {
        sent += bytes
        moves.trySend(Unit)
    }

    /** Runs [send], failing it as the engine's own socket timeout would. */
    suspend fun <T> enforce(send: suspend () -> T): T = coroutineScope {
        // Not on the caller's dispatcher: a test's virtual clock would run it out at once.
        val timer = launch(Dispatchers.Default) {
            do {
                val moved = withTimeoutOrNull(waitMillis(sent)) { moves.receive() }
            } while (moved != null)
            throw SocketTimeoutException("The upload stopped moving")
        }
        try {
            send()
        } finally {
            timer.cancel()
        }
    }

    private companion object {
        const val BUFFERED = 2L * 1024 * 1024
        const val BUFFERED_PER_WAIT = 512L * 1024
    }
}
