package com.basecamp.sdk

import com.basecamp.sdk.http.AuthPhaseFailure
import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.http.currentTimeMillis
import com.basecamp.sdk.http.millisToDuration
import com.basecamp.sdk.http.safeOnRequestEnd
import com.basecamp.sdk.http.safeOnRequestStart
import com.basecamp.sdk.http.safeOnRetry
import io.ktor.client.*
import io.ktor.client.network.sockets.ConnectTimeoutException
import io.ktor.client.network.sockets.SocketTimeoutException
import io.ktor.client.plugins.HttpRequestTimeoutException
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.HttpTimeoutCapability
import io.ktor.client.plugins.HttpTimeoutConfig
import io.ktor.client.plugins.ResponseException
import io.ktor.client.request.*
import io.ktor.client.statement.*
import io.ktor.http.*
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.readAvailable
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

/**
 * SPEC §14's declared hop-1 retry set for downloads — never 500, which stays
 * aligned with the main GET loop's declared-set discipline rather than the
 * error taxonomy's broader "all 5xx retryable" flag.
 */
internal val DOWNLOAD_RETRY_ON = setOf(429, 502, 503, 504)

/**
 * SPEC §14's hop-1 retry policy, as the default stack applies it and as an
 * app executor is handed it: [DOWNLOAD_RETRY_ON], exponential from
 * [BasecampConfig.baseRetryDelay], and the public maxRetries total-attempt cap
 * coerced to at least one (an accepted maxRetries = 0 still sends one
 * attempt), collapsed to exactly one attempt when enableRetry is false.
 */
internal fun downloadRetryPolicy(config: BasecampConfig): RetryPolicy = RetryPolicy(
    maxAttempts = if (config.enableRetry) config.maxRetries.coerceAtLeast(1) else 1,
    retryOn = DOWNLOAD_RETRY_ON,
    baseDelayMs = config.baseRetryDelay.inWholeMilliseconds,
    backoff = RetryPolicy.Backoff.Exponential,
)

/** The redirects hop 1 dispatches on (SPEC §14 step 3d) and hop 2 refuses. */
internal val REDIRECT_STATUSES = setOf(301, 302, 303, 307, 308)

/**
 * Result of downloading file content from a URL.
 *
 * @property body Raw file content.
 * @property contentType MIME type of the file.
 * @property contentLength Size in bytes, or -1 if unknown.
 * @property filename Filename extracted from the URL.
 */
data class DownloadResult(
    val body: ByteArray,
    val contentType: String,
    val contentLength: Long,
    val filename: String,
) {
    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is DownloadResult) return false
        return body.contentEquals(other.body) &&
            contentType == other.contentType &&
            contentLength == other.contentLength &&
            filename == other.filename
    }

    override fun hashCode(): Int {
        var result = body.contentHashCode()
        result = 31 * result + contentType.hashCode()
        result = 31 * result + contentLength.hashCode()
        result = 31 * result + filename.hashCode()
        return result
    }
}

/**
 * Where a file can be fetched from, for a while: what [resolveDownloadURL]
 * returns.
 *
 * @property url The temporary storage address. It is a credential: anyone who
 *   has it can download the file until it expires, so never log or save it.
 *   [toString] renders it as `[REDACTED]`.
 * @property filename Filename extracted from the URL.
 */
data class DownloadLocation(
    val url: String,
    val filename: String,
) {
    /** Renders [url] as `[REDACTED]` (SPEC.md §9). */
    override fun toString(): String = "DownloadLocation(url=[REDACTED], filename=$filename)"
}

/**
 * Extracts a filename from the last path segment of a URL.
 * Falls back to "download" if the URL is unparseable or has no path segments.
 */
fun filenameFromURL(rawURL: String): String {
    if (rawURL.isBlank()) return "download"
    return try {
        val url = Url(rawURL)
        // Use rawSegments to detect trailing slashes (empty last segment)
        val raw = url.rawSegments
        if (raw.isEmpty()) return "download"
        val last = raw.last()
        if (last.isEmpty() || last == "." || last == "/") return "download"
        try {
            last.decodeURLPart()
        } catch (_: Exception) {
            last
        }
    } catch (_: Exception) {
        "download"
    }
}

/**
 * Downloads file content from any API-routable download URL.
 *
 * Handles the full download flow: URL rewriting to the configured API host,
 * authenticated first hop (which typically 302s to a signed download URL),
 * and unauthenticated second hop to fetch the actual file content. Neither
 * hop follows a redirect on its own: hop 1's is the dispatch to hop 2, and a
 * redirect on hop 2 is an error (SPEC §14 "Hop-2 Redirect Policy").
 *
 * The first hop retries under the SPEC §14 policy — network errors plus
 * {429, 502, 503, 504}, never 500 — with exponential backoff (Retry-After
 * honored at every status in the set) under the public maxRetries total-attempt cap coerced to at
 * least one; `enableRetry = false` collapses it to exactly one attempt. The
 * second hop is exempt: no retry, no auth.
 *
 * The whole file is returned in memory. For a large one, call
 * [resolveDownloadURL] and stream it to disk with your own HTTP client.
 *
 * @param rawURL Absolute download URL (e.g., from bc-attachment elements).
 * @return [DownloadResult] with body, contentType, contentLength, and filename.
 * @throws BasecampException.Usage if rawURL is blank or not absolute.
 * @throws BasecampException.Network on transport failure.
 * @throws BasecampException on API errors.
 */
suspend fun AccountClient.downloadURL(rawURL: String): DownloadResult =
    withDownloadHop1(BasecampHttpClient.DOWNLOAD_OPERATION, rawURL) { response, rewrittenURL ->
        if (parent.executor != null) {
            // Hop 2 (if the executor hands back the redirect) runs on the SDK's
            // own bare client, never the executor. The client is built only
            // when hop 2 runs (SPEC §13): a hop 1 that answers 200 builds no
            // engine. It lives as long as the BasecampClient, which closes it.
            completeDownload({ parent.downloadClient }, closeHop2Client = false, response, rawURL, rewrittenURL)
        } else {
            // Hop 2 runs on the API client's engine alone, so no plugin of the
            // caller's reaches the storage host, and refuses a further redirect
            // (SPEC §14 "Hop-2 Redirect Policy").
            completeDownload({ httpClient.downloadHop2Client() }, closeHop2Client = true, response, rawURL, rewrittenURL)
        }
    }

/**
 * Resolves an API-routable download URL to the temporary storage address
 * Basecamp redirects to, without fetching the file. Your own HTTP client or
 * download manager can then stream a file of any size to disk.
 *
 * ```kotlin
 * val location = account.resolveDownloadURL(upload.downloadUrl!!)
 * // GET location.url with a plain client: it needs no Basecamp credential.
 * ```
 *
 * Shares [downloadURL]'s authenticated first hop (origin rewriting, retries,
 * hooks, the app's executor) and stops at its redirect. Never contacts storage.
 * Fetch the address promptly: Basecamp decides when it expires, and it is not a
 * permalink. Send it no Basecamp credential, and follow no redirect from it
 * (SPEC §14 "Temporary Download URL Handoff").
 *
 * A server that answers with the file itself (a local Basecamp storing files on
 * disk) has no such address, and throws [BasecampException.Usage]: read that
 * file with [downloadURL]. An app's [RequestExecutor] must return the 3xx for
 * the operation `ResolveDownloadURL`; following it fetches the whole file, and
 * throws the same.
 *
 * @param rawURL Absolute download URL (e.g., from bc-attachment elements).
 * @throws BasecampException.Usage if rawURL is blank or not absolute, or the
 *   answer was the file itself.
 * @throws BasecampException.Network on transport failure.
 * @throws BasecampException on API errors.
 */
suspend fun AccountClient.resolveDownloadURL(rawURL: String): DownloadLocation =
    withDownloadHop1(BasecampHttpClient.RESOLVE_DOWNLOAD_OPERATION, rawURL) { response, rewrittenURL ->
        when (val status = response.status.value) {
            in REDIRECT_STATUSES -> DownloadLocation(
                url = storageAddress(rewrittenURL, response.headers[HttpHeaders.Location], status),
                filename = filenameFromURL(rawURL),
            )

            in 200..299 -> throw BasecampException.Usage(
                "the answer was the file itself; no temporary download URL is available",
                hint = "Use downloadURL to read the file instead. A RequestExecutor must return the redirect of ResolveDownloadURL, not follow it",
            )

            else -> throw downloadError(response)
        }
    }

/**
 * [location] resolved against hop 1's URL, as an address safe to hand out
 * (SPEC §14 "Temporary Download URL Handoff"): HTTP(S) without userinfo, never
 * plain HTTP from an HTTPS API, and plain HTTP only on a development host. No
 * failure renders any of it: a storage URL can carry a credential in its path
 * as well as its query.
 */
private fun AccountClient.storageAddress(rewrittenURL: String, location: String?, status: Int): String {
    val address = location?.takeIf { it.isNotEmpty() }?.let { resolveReference(rewrittenURL, it) }
    val target = address?.let(::parseAbsoluteUrl)
    if (address == null || target == null || !namesAHost(address, target)) {
        throw BasecampException.Api("download redirect has no usable storage URL", status)
    }
    val secure = when (target.protocol.name) {
        "https" -> true
        "http" -> parseAbsoluteUrl(rewrittenURL)?.protocol?.name == "http" &&
            permitsCleartext(address, parent.config.normalizedDevelopmentHttpHosts)
        else -> false
    }
    if (!secure || target.encodedUser != null) {
        throw BasecampException.Api("download redirect has no secure storage URL", status)
    }
    return address
}

/** Whether [url] names a host itself: Ktor's parser, which read it as [parsed], takes `https:///key`'s from its path. */
private fun namesAHost(url: String, parsed: Url): Boolean =
    parsed.host.isNotEmpty() && url.substringAfter("://").firstOrNull() !in setOf(null, '/', '?', '#')

/**
 * Runs hop 1, the authenticated API request every download starts with, as
 * [operation], and [finish] on its answer and the URL it was sent to, between
 * one pair of operation hooks.
 */
private suspend fun <T> AccountClient.withDownloadHop1(
    operation: String,
    rawURL: String,
    finish: suspend (response: HttpResponse, rewrittenURL: String) -> T,
): T {
    // Validation
    if (rawURL.isBlank()) {
        throw BasecampException.Usage("download URL is required")
    }
    if (!rawURL.startsWith("http://") && !rawURL.startsWith("https://")) {
        throw BasecampException.Usage("download URL must be an absolute URL")
    }
    if (parseAbsoluteUrl(rawURL)?.let { namesAHost(rawURL, it) } != true) {
        throw BasecampException.Usage("download URL must be an absolute URL")
    }

    // Operation hooks
    val op = OperationInfo(
        service = "Account",
        operation = operation,
        resourceType = "download",
        isMutation = false,
    )
    val opStart = currentTimeMillis()
    parent.hooks.safeOnOperationStart(op)

    var operationError: Throwable? = null
    return try {
        // URL rewriting: replace origin with config.baseUrl, preserve path+query+fragment
        val rewrittenURL = rewriteOrigin(rawURL, parent.config.baseUrl)

        if (parent.executor != null) {
            // SPEC §13 "Downloads": hop 1 is an API request, so it goes through
            // the app's executor, once, unauthenticated by the SDK and never
            // retried.
            val response = httpClient.executeOnce(
                httpClient.buildExecutorRequest(
                    op, op.operation, HttpMethod.Get, rewrittenURL, null, RequestOptions.Default,
                    descriptiveHeaders = false,
                    retryPolicy = downloadRetryPolicy(parent.config),
                ),
                hookUrl = displayUrl(rewrittenURL),
                opaqueNetworkError = true,
            )
            finish(response, rewrittenURL)
        } else {
            // SPEC §14 "Hop Transports": hop 1 is an API request, sent on the
            // client every other API request uses (a caller's HttpClient with its
            // plugins), less redirect following, so the SDK reads the redirect
            // itself.
            httpClient.withDownloadHop1Client { client ->
                // Hop 1: Authenticated API request (capture redirect) under the
                // SPEC §14 hop-1 retry policy.
                val policy = downloadRetryPolicy(parent.config)
                finish(downloadHop1(client, operation, rewrittenURL, policy.maxAttempts, policy.baseDelayMs), rewrittenURL)
            }
        }
    } catch (e: CancellationException) {
        throw e
    } catch (e: Throwable) {
        operationError = e
        throw e
    } finally {
        val opDuration = currentTimeMillis() - opStart
        parent.hooks.safeOnOperationEnd(op, OperationResult(
            duration = opDuration.millisToDuration(),
            error = operationError,
        ))
    }
}

/**
 * Dispatches on hop 1's answer (SPEC §14 steps 3d–3f): a redirect is followed
 * by an unauthenticated, unredirected hop 2 on [hop2Client] (closed after when
 * [closeHop2Client]); a 2xx is the file; any
 * other status is mapped by the shared SPEC §6 parser.
 */
private suspend fun AccountClient.completeDownload(
    hop2Client: () -> HttpClient,
    closeHop2Client: Boolean,
    response: HttpResponse,
    rawURL: String,
    rewrittenURL: String,
): DownloadResult {
    val status = response.status.value

    return when {
        status in REDIRECT_STATUSES -> {
            // Redirect — extract Location, proceed to hop 2
            val location = response.headers[HttpHeaders.Location]
            if (location.isNullOrEmpty()) {
                // A hop-1 response, so its Retry-After rides on the
                // error like any other status's (SPEC §6 Status Mapping).
                throw BasecampException.Api(
                    "redirect $status with no Location header", status,
                    retryAfterSeconds = parseRetryAfter(response.headers[HttpHeaders.RetryAfter])
                )
            }

            // Resolve Location by RFC 3986 against the rewritten URL: a
            // relative path keeps hop 1's directory, `//host` its scheme.
            val resolvedLocation = resolveReference(rewrittenURL, location)
                ?: throw BasecampException.Api("redirect $status with a Location that does not parse", status)

            // Built before the transport's try: a client that cannot be built
            // (no engine under an app executor) is a usage error, not the
            // transport failure below.
            val client = hop2Client()
            try {
                fetchSigned(client, resolvedLocation, rawURL, parent.config.timeout.takeIf { it.isFinite() }?.inWholeMilliseconds)
            } finally {
                if (closeHop2Client) client.close()
            }
        }

        status in 200..299 -> {
            // Direct download — no second hop
            DownloadResult(
                body = response.readRawBytes(),
                contentType = response.headers[HttpHeaders.ContentType] ?: "",
                contentLength = parseContentLength(response.headers[HttpHeaders.ContentLength]),
                filename = filenameFromURL(rawURL),
            )
        }

        else -> throw downloadError(response)
    }
}

/**
 * Hop 1's error status, by the shared SPEC §6 parser the service layer uses, so
 * a download's failure carries the same message fallback and field-keyed
 * validation data.
 */
private suspend fun AccountClient.downloadError(response: HttpResponse): BasecampException {
    val bodyText = try {
        response.bodyAsText()
    } catch (e: CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }
    return exceptionFromErrorBody(
        status = response.status.value,
        bodyText = bodyText,
        requestId = response.headers["X-Request-Id"],
        retryAfter = parseRetryAfter(response.headers["Retry-After"]),
        json = parent.json,
    )
}

/**
 * The phases of hop 2 where no bytes move, each bounded by the configured
 * timeout (SPEC §14 "Hop Transports"), and the message a stall in each
 * surfaces with. None renders the signed URL, which is a credential.
 */
private enum class StorageHopPhase(val message: String) {
    Connect("Download timed out connecting to the storage service"),
    Answer("Download timed out waiting for the storage service to answer"),
    Body("Download stalled reading the file from the storage service"),
}

/** The SDK's own idle bound fired in [phase]: carries no URL, no cause, no trace. */
private class StorageHopStalled(val phase: StorageHopPhase) : Exception(phase.message) {
    override fun fillInStackTrace(): Throwable = this
}

/** An error hop 2 itself decided on (a status, a redirect, a size), carried out of the request as it is. */
private class StorageHopAnswered(val error: BasecampException) : Exception() {
    override fun fillInStackTrace(): Throwable = this
}

/**
 * Installs hop 2's transport budgets (SPEC §14 "Hop Transports") on a hop-2
 * client: connect and socket idle bounded by [idleTimeoutMs] (the engine's
 * own when null), and never a whole-request cap, so a large file on a slow but
 * progressing link completes. Installed even when every value is infinite:
 * a request carrying the HttpTimeout capability is one CIO arms no 15 s
 * request timeout of its own for (Ktor 3.6.1 CIO `getRequestTimeout`).
 * The engine's budgets cover connect and TLS where it honors them;
 * [fetchSigned] enforces the idle bound itself, so it holds on any engine.
 */
internal fun HttpClientConfig<*>.installStorageHopTimeout(idleTimeoutMs: Long?) {
    install(HttpTimeout) {
        requestTimeoutMillis = HttpTimeoutConfig.INFINITE_TIMEOUT_MS
        // With no bound configured, the engine's own connect and socket
        // settings (an OkHttp client's read timeout) stand.
        if (idleTimeoutMs != null) {
            connectTimeoutMillis = idleTimeoutMs
            socketTimeoutMillis = idleTimeoutMs
        }
    }
}

/**
 * A client for hop 2 on [engine], which it does not manage: no plugin of the
 * caller's, no redirect following, and [installStorageHopTimeout] where the
 * engine advertises the timeout capability. An engine that doesn't would
 * refuse every request carrying it; on such an engine nothing is installed,
 * and [fetchSigned]'s own bounds hold alone. Every hop-2 client, on a
 * caller's engine or under an app executor, is built here.
 */
internal fun storageHopClient(engine: HttpClientEngine, idleTimeoutMs: Long?): HttpClient = HttpClient(engine) {
    followRedirects = false
    expectSuccess = false
    if (HttpTimeoutCapability in engine.supportedCapabilities) {
        installStorageHopTimeout(idleTimeoutMs)
    }
}

/**
 * Hop 2 (SPEC §14 step 4): the signed URL, bare, on [client], read whole.
 *
 * Bounded by [idleTimeoutMs] wherever no bytes move and never as a whole: a
 * timer bounds the wait for the answer (connect, TLS and the response
 * headers, as one budget) and is disarmed once the headers arrive; then each
 * read of the body is bounded afresh, so only a body that stops for the
 * bound fails. Null (an infinite configured timeout) arms nothing.
 */
private suspend fun fetchSigned(
    client: HttpClient,
    resolvedLocation: String,
    rawURL: String,
    idleTimeoutMs: Long?,
): DownloadResult {
    var phase = StorageHopPhase.Answer
    try {
        return coroutineScope {
            val answerTimer = idleTimeoutMs?.let { ms ->
                launch {
                    delay(ms)
                    throw StorageHopStalled(StorageHopPhase.Answer)
                }
            }
            try {
                // No auth, no User-Agent — bare request
                client.prepareRequest(resolvedLocation) { method = HttpMethod.Get }.execute { signedResponse ->
                    answerTimer?.cancel()
                    phase = StorageHopPhase.Body

                    // The client above does not follow, so a redirect lands
                    // here: the signed URL is the one destination the API host
                    // named, and its Location is never dialled (#805).
                    if (signedResponse.status.value in REDIRECT_STATUSES) {
                        throw StorageHopAnswered(BasecampException.Api(
                            "redirect ${signedResponse.status.value} on the signed download hop is not followed",
                            signedResponse.status.value,
                        ))
                    }

                    if (signedResponse.status.value !in 200..299) {
                        throw StorageHopAnswered(BasecampException.Api(
                            "download failed with status ${signedResponse.status.value}",
                            signedResponse.status.value,
                        ))
                    }

                    DownloadResult(
                        body = readIdleBounded(signedResponse.bodyAsChannel(), idleTimeoutMs),
                        contentType = signedResponse.headers[HttpHeaders.ContentType] ?: "",
                        contentLength = parseContentLength(signedResponse.headers[HttpHeaders.ContentLength]),
                        filename = filenameFromURL(rawURL),
                    )
                }
            } finally {
                answerTimer?.cancel()
            }
        }
    } catch (e: StorageHopAnswered) {
        // Only the SDK's own verdicts pass through. Any other BasecampException
        // (an engine or plugin that raised one, possibly rendering the signed
        // URL, or a sibling's carried as the caller's cancellation cause) takes
        // the generic path below.
        throw e.error
    } catch (e: StorageHopStalled) {
        throw BasecampException.Network(message = e.phase.message, cause = null)
    } catch (e: CancellationException) {
        // The caller's own cancellation (or an enclosing withTimeout) is
        // terminal and propagates raw. One that ends the call while this
        // coroutine is still active is the transport's own: an engine that
        // cancels the call when its timeout fires.
        if (!currentCoroutineContext().isActive) throw e
        throw storageHopFailure(e, phase)
    } catch (e: Exception) {
        // Ktor's JVM HttpStatement unwraps a cancellation carrying a
        // non-cancellation cause to that cause, so the caller's
        // cancel(CancellationException(.., IOException())) can land here as
        // the IOException: a cancelled caller surfaces its cancellation, never
        // a (retryable) Network error.
        currentCoroutineContext().ensureActive()
        throw storageHopFailure(e, phase)
    }
}

/**
 * SPEC §9: the transport's errors render the signed URL, so hop 2's failure
 * is a fixed message naming at most the phase, with no cause chained. Only
 * the exception types are read, never their text.
 */
private fun storageHopFailure(e: Throwable, phase: StorageHopPhase): BasecampException.Network {
    val timedOut = generateSequence(e) { it.cause }.take(8).firstNotNullOfOrNull {
        when (it) {
            is ConnectTimeoutException -> StorageHopPhase.Connect
            is SocketTimeoutException, is HttpRequestTimeoutException, is TimeoutCancellationException -> phase
            else -> null
        }
    }
    return BasecampException.Network(message = timedOut?.message ?: "Download failed", cause = null)
}

/** The largest array the JVM reliably allocates. */
private const val MAX_DOWNLOAD_BYTES = Int.MAX_VALUE - 8

/** [channel] read to its end, each read bounded afresh by [idleTimeoutMs] (none when null). */
private suspend fun readIdleBounded(channel: ByteReadChannel, idleTimeoutMs: Long?): ByteArray {
    val chunks = mutableListOf<ByteArray>()
    var total = 0
    val buffer = ByteArray(64 * 1024)
    while (true) {
        val read = if (idleTimeoutMs == null) {
            channel.readAvailable(buffer, 0, buffer.size)
        } else {
            withTimeoutOrNull(idleTimeoutMs) { channel.readAvailable(buffer, 0, buffer.size) }
                ?: throw StorageHopStalled(StorageHopPhase.Body)
        }
        if (read < 0) {
            // A channel closed by a failure reads as its end too: the engine's
            // socket error or reset between two reads must not return the
            // bytes so far as the whole file.
            channel.closedCause?.let { throw it }
            break
        }
        if (read > 0) {
            // A file past what one ByteArray can hold can't be returned:
            // that is the caller's request, not a (retryable) network fault.
            if (read > MAX_DOWNLOAD_BYTES - total) {
                throw StorageHopAnswered(BasecampException.Usage(
                    "download exceeds $MAX_DOWNLOAD_BYTES bytes, the most a ByteArray can hold",
                ))
            }
            chunks += buffer.copyOf(read)
            total += read
        }
    }
    val body = ByteArray(total)
    var at = 0
    for (chunk in chunks) {
        chunk.copyInto(body, at)
        at += chunk.size
    }
    return body
}

/**
 * Runs the download's authenticated hop 1 under the SPEC §14 retry policy:
 * network errors plus [DOWNLOAD_RETRY_ON] — never 500 — retried with
 * exponential backoff (Retry-After honored at every status in the set) while attempts remain.
 * DownloadURL is deliberately absent from the behavior model, so the policy
 * lives here rather than being looked up by operation.
 *
 * Mirror of [BasecampHttpClient.requestWithRetry]'s directive shape (#517):
 * the catch clauses only classify the attempt's outcome; retry side effects
 * (on_retry, the backoff sleep, the next attempt) run outside any catch, so a
 * CancellationException from the sleep propagates raw and no phantom request
 * events fire for an attempt that already ended.
 *
 * Every attempt re-runs the auth strategy so a rotated token is picked up. A
 * throwing strategy is a configuration or credential-provider fault, not a
 * transport fault: it is tagged with the shared [AuthPhaseFailure], surfaces
 * raw, and spends no retry budget — the same classification
 * [BasecampHttpClient] applies.
 */
private suspend fun AccountClient.downloadHop1(
    client: HttpClient,
    operation: String,
    url: String,
    maxAttempts: Int,
    baseDelayMs: Long,
): HttpResponse {
    // Hooks render this flow's URL as origin+path only (SPEC §9): the
    // caller's URL can smuggle a signed query through the rewrite into hop 1.
    // The wire request keeps the query; only the rendering is projected.
    val hookUrl = displayUrl(url)
    var attempt = 1
    while (true) {
        val requestInfo = RequestInfo(method = "GET", url = hookUrl, attempt = attempt)
        parent.hooks.safeOnRequestStart(requestInfo)
        val reqStart = currentTimeMillis()

        var failure: Exception? = null
        var attemptResponse: HttpResponse? = null
        // SPEC §13 "Read-Your-Writes Tokens": hop 1 is an API read, so it
        // carries the client's live tokens and its response is read for one.
        try {
            attemptResponse = client.prepareRequest(url) {
                method = HttpMethod.Get
                try {
                    parent.authStrategy.authenticate(this)
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    throw AuthPhaseFailure(e)
                }
                header(HttpHeaders.UserAgent, parent.config.userAgent)
                httpClient.attachFreshAfter(HttpMethod.Get, RequestOptions.Default) { name, value -> headers[name] = value }
            }.execute { httpClient.readUnlessResolving(operation, it) }
        } catch (e: CancellationException) {
            // A cancelled attempt still ends: start and end pair once per attempt.
            parent.hooks.safeOnRequestEnd(requestInfo, RequestResult(
                statusCode = 0,
                duration = (currentTimeMillis() - reqStart).millisToDuration(),
                // Hooks see this flow's projection (SPEC §9), never the transport's text.
                error = CancellationException("The download was cancelled"),
            ))
            throw e
        } catch (e: ResponseException) {
            // A caller's HttpClient whose own validator throws on a status:
            // the response, for the dispatch below, as on every API request.
            attemptResponse = e.response
        } catch (e: AuthPhaseFailure) {
            val duration = currentTimeMillis() - reqStart
            parent.hooks.safeOnRequestEnd(requestInfo, RequestResult(
                statusCode = 0,
                duration = duration.millisToDuration(),
                error = e.original,
            ))
            throw e.original
        } catch (e: Exception) {
            failure = e
        }

        if (failure != null) {
            // SPEC §9: the transport error renders the hop-1 URL (and any
            // signed query smuggled into it) — fixed message, no cause
            // chained, and constructed BEFORE the request-end hook so hooks
            // and the caller see the same projection. Cancellation was
            // rethrown raw above, so nothing here needs the chain.
            val wrapped = BasecampException.Network(
                message = "Network error",
                cause = null,
            )
            val duration = currentTimeMillis() - reqStart
            parent.hooks.safeOnRequestEnd(requestInfo, RequestResult(
                statusCode = 0,
                duration = duration.millisToDuration(),
                error = wrapped,
            ))
            // Same total-budget carve-out as the client loop: an attempt that
            // consumed its entire per-attempt time budget is a slowness shape
            // a retry tends to repeat, not a transient blip.
            val retryableFailure = failure !is HttpRequestTimeoutException
            if (!retryableFailure || attempt >= maxAttempts) {
                throw wrapped
            }
            val delayMs = BasecampHttpClient.calculateBackoffDelay(baseDelayMs, attempt)
            parent.hooks.safeOnRetry(requestInfo, attempt + 1, wrapped, delayMs)
            delay(delayMs)
            attempt += 1
            continue
        }

        val response = attemptResponse!!
        httpClient.observeResponse(
            response.request.url.toString(), response.status.value, response.headers,
            cacheOnly = isCacheOnly(response.request.method, null, response.request.headers),
        )
        val duration = currentTimeMillis() - reqStart
        parent.hooks.safeOnRequestEnd(requestInfo, RequestResult(
            statusCode = response.status.value,
            duration = duration.millisToDuration(),
        ))

        val status = response.status.value
        if (status !in DOWNLOAD_RETRY_ON || attempt >= maxAttempts) {
            return response
        }

        // Honoured at every status in DOWNLOAD_RETRY_ON, not at 429 alone
        // (SPEC §14 "Hop-1 Retry").
        val retryAfter = parseRetryAfter(response.headers["Retry-After"])
        val delayMs = if (retryAfter != null) {
            retryAfter.toLong() * 1000
        } else {
            BasecampHttpClient.calculateBackoffDelay(baseDelayMs, attempt)
        }
        parent.hooks.safeOnRetry(
            requestInfo, attempt + 1, BasecampException.Api("HTTP $status", status, retryAfterSeconds = retryAfter), delayMs,
        )
        delay(delayMs)
        attempt += 1
    }
}


/**
 * Rewrites a URL's origin (scheme + host + port) to match the base URL,
 * preserving the path, query, and fragment.
 */
private fun rewriteOrigin(rawURL: String, baseUrl: String): String {
    val schemeEnd = rawURL.indexOf("://")
    if (schemeEnd < 0) return rawURL
    val afterScheme = schemeEnd + 3
    val pathStart = rawURL.indexOf('/', afterScheme)
    val pathAndRest = if (pathStart < 0) "" else rawURL.substring(pathStart)
    val base = baseUrl.trimEnd('/')
    return "$base$pathAndRest"
}

/** Parse Content-Length header defensively, returning -1 for missing/invalid values. */
private fun parseContentLength(value: String?): Long {
    if (value.isNullOrEmpty()) return -1
    val parsed = value.toLongOrNull() ?: return -1
    return if (parsed >= 0) parsed else -1
}

/** Safely call onOperationStart, catching hook exceptions. */
private fun BasecampHooks.safeOnOperationStart(info: OperationInfo) {
    runCatching { onOperationStart(info) }
}

/** Safely call onOperationEnd, catching hook exceptions. */
private fun BasecampHooks.safeOnOperationEnd(info: OperationInfo, result: OperationResult) {
    runCatching { onOperationEnd(info, result) }
}
