package com.basecamp.sdk

import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.serialization.normalizePersonIds
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.http.Url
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

/** A prepared request is built for another runtime to send, so it takes no `configure`. */
internal fun refuseConfigureOnPrepared(requestOptions: RequestOptions) {
    if (requestOptions.configure != null) {
        throw BasecampException.Usage(
            "Request options configure is not supported on a prepared request; " +
                "the app's runtime builds the request it sends"
        )
    }
}
