package com.basecamp.sdk

import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.serialization.normalizePersonIds
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.http.Url
import io.ktor.http.decodeURLPart
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json

/**
 * An operation's exact request, built and authorized but not sent (SPEC.md §13
 * "Prepared Requests"), for a runtime that cannot call back into the SDK's send
 * loop — an Android WorkManager job, say — to send itself.
 *
 * Built by the operation's own request path: the URL is absolute, on the
 * client's API origin, through the same route the generated method sends to;
 * [headers] are what that method sends, plus the credential the client's
 * [AuthStrategy] set at prepare time (none under an app [RequestExecutor],
 * whose runtime adds its own). No retry, hooks or cache: [decode] maps the one
 * answer the runtime brings back.
 */
class PreparedRequest<out T> internal constructor(
    /** What the request is (SPEC §12). */
    val operation: OperationInfo,
    val method: HttpMethod,
    /** Absolute, on the API origin; never a server-provided link. */
    val url: String,
    val headers: Headers,
    /** The file or stream for the transfer service to send, or null. */
    val body: RequestBody?,
    private val json: Json,
    private val decoder: (String) -> T,
) {
    /**
     * Maps the answer the runtime got: a 2xx decodes to [T]; anything else is
     * the [BasecampException] SPEC §6 makes of it (a 401 is
     * [BasecampException.Auth] — prepare again). Header names are matched
     * case-insensitively.
     */
    fun decode(status: Int, headers: Map<String, String>, body: ByteArray): T {
        val text = body.decodeToString()
        if (status !in 200..299) throw preparedAnswerError(url, status, headers, body, json)
        return try {
            decoder(normalizePersonIds(text, json))
        } catch (e: SerializationException) {
            throw BasecampException.Api.malformedBody(
                message = BasecampException.truncateMessage(
                    "${operation.operation} returned a body that does not decode: ${e.message}"
                ),
                decodeFailure = e,
            )
        }
    }

    /**
     * As [decode], but first refuses an answer that came from any URL but
     * this request's: pass the URL the runtime's response came from (OkHttp's
     * `response.request.url`, Ktor's `response.call.request.url`). A client
     * that follows redirects can bring back a 2xx from wherever a 3xx pointed;
     * that answer is not this request's, and it is an `api_error` here,
     * never success. Prefer this overload; a runtime that cannot follow a
     * redirect (OkHttp's `followRedirects(false)`) also keeps the bytes from
     * being sent there, which this check cannot.
     */
    fun decode(status: Int, headers: Map<String, String>, body: ByteArray, responseUrl: String): T {
        answeredElsewhere(url, responseUrl, status, "The request", hint = null)?.let { throw it }
        return decode(status, headers, body)
    }

    /** Names the method and the URL only: the headers carry a credential. */
    override fun toString(): String = "PreparedRequest(${operation.operation}, ${method.value} $url)"
}

/**
 * The [BasecampException] a prepared request's non-2xx answer maps to, as the
 * SDK's own send loop maps it: a 3xx the runtime did not follow names only its
 * Location's origin and leaves the body unread, since the Location's path and
 * query (and the body) can carry a signature (SPEC §13 "Redirect Handling");
 * anything else is SPEC §6's mapping of the body. [requestUrl] resolves a
 * relative Location.
 */
internal fun preparedAnswerError(
    requestUrl: String,
    status: Int,
    headers: Map<String, String>,
    body: ByteArray,
    json: Json,
): BasecampException {
    fun header(name: String) = headers.entries.firstOrNull { it.key.equals(name, ignoreCase = true) }?.value
    return if (status in 300..399 && status != 304) {
        BasecampHttpClient.redirectNotFollowed(
            status,
            runCatching { Url(requestUrl) }.getOrNull()?.let { BasecampHttpClient.locationOrigin(it, header("Location")) },
        )
    } else {
        exceptionFromErrorBody(
            status = status,
            bodyText = body.decodeToString(),
            requestId = header("X-Request-Id"),
            retryAfter = parseRetryAfter(header("Retry-After")),
            json = json,
        )
    }
}

/**
 * Whether two URLs name the same resource: the same origin (scheme, host and
 * port, in any case), the same path once percent-decoded, and the same query.
 * A response's URL is compared this way with the URL its request was sent to,
 * so that a redirected answer is never taken for the request's own (SPEC §13
 * "Prepared Requests"; Swift's `isSameResource`).
 */
internal fun isSameResource(answered: String, sent: String): Boolean {
    val a = runCatching { Url(answered) }.getOrNull() ?: return false
    val s = runCatching { Url(sent) }.getOrNull() ?: return false
    return sameOrigin(a, s) &&
        runCatching { a.encodedPath.decodeURLPart() == s.encodedPath.decodeURLPart() }.getOrDefault(false) &&
        rawQuery(answered) == rawQuery(sent)
}

/**
 * The query as written, or null for none: a bare trailing "?" is an empty
 * query, not none, as Swift's URL.query reads it, and repeated keys keep
 * their order (Ktor's encodedQuery groups them).
 */
private fun rawQuery(url: String): String? {
    val beforeFragment = url.substringBefore('#')
    return if ('?' in beforeFragment) beforeFragment.substringAfter('?') else null
}

/**
 * Same scheme, host and port: the host compared in any case and
 * percent-decoded, as Foundation reads it. A host that does not decode
 * matches nothing.
 */
internal fun sameOrigin(a: Url, b: Url): Boolean = runCatching {
    a.protocol.name.equals(b.protocol.name, ignoreCase = true) &&
        a.port == b.port &&
        a.host.decodeURLPart().equals(b.host.decodeURLPart(), ignoreCase = true)
}.getOrDefault(false)

/**
 * The error for an answer from [responseUrl] to a request sent to [sentUrl],
 * or null when they name the same resource. Only the answering origin is
 * named: a redirect's path and query can carry a signature.
 */
internal fun answeredElsewhere(
    sentUrl: String,
    responseUrl: String,
    status: Int,
    what: String,
    hint: String?,
): BasecampException? {
    if (isSameResource(responseUrl, sentUrl)) return null
    val origin = runCatching { originOf(Url(responseUrl)) }.getOrNull() ?: "an unreadable URL"
    return BasecampException.Api(
        "$what was answered at another URL, on $origin, not the one it was sent to",
        httpStatus = status,
        hint = hint,
        retryable = false,
    )
}

/** A prepared request is built for another runtime to send, so it takes no `configure`. */
internal fun refuseConfigureOnPrepared(requestOptions: RequestOptions) {
    if (requestOptions.configure != null) {
        throw BasecampException.Usage(
            "Request options configure is not supported on a prepared request; " +
                "the app's runtime builds the request it sends"
        )
    }
}
