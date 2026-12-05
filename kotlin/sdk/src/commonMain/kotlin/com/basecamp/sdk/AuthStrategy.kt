package com.basecamp.sdk

import io.ktor.client.request.*
import io.ktor.http.IllegalHeaderValueException

/**
 * Controls how authentication is applied to HTTP requests.
 * The default strategy is [BearerAuth], which uses a [TokenProvider] to set
 * the Authorization header with a Bearer token.
 *
 * Custom strategies can implement alternative auth schemes such as
 * cookie-based auth, API keys, or mutual TLS.
 *
 * Example - Cookie auth:
 * ```kotlin
 * class CookieAuth(private val sessionToken: String) : AuthStrategy {
 *     override suspend fun authenticate(request: HttpRequestBuilder) {
 *         request.header("Cookie", "session=$sessionToken")
 *     }
 * }
 * ```
 */
fun interface AuthStrategy {
    /**
     * Apply authentication to the given request builder.
     * Called before every HTTP request.
     */
    suspend fun authenticate(request: HttpRequestBuilder)
}

/**
 * Bearer token authentication strategy (default).
 * Sets the Authorization header with "Bearer {token}" from a [TokenProvider].
 */
class BearerAuth(private val tokenProvider: TokenProvider) : AuthStrategy {
    override suspend fun authenticate(request: HttpRequestBuilder) {
        val token = tokenProvider.accessToken()
        // Only the header write is judged: what the provider throws, Ktor's
        // own refusal of a header in a request it makes included, goes on as
        // it was.
        refusingUnsendableValue { request.header("Authorization", "Bearer $token") }
    }
}

private inline fun refusingUnsendableValue(write: () -> Unit) {
    try {
        write()
    } catch (refused: IllegalHeaderValueException) {
        throw BasecampException.Auth(
            "auth strategy set a header that is not a valid header value",
            "Check the access token or session value for a stray control character",
            httpStatus = null,
        )
    }
}

/**
 * Runs [strategy], refusing a header value it sets that Ktor cannot send
 * without the value. Ktor refuses a control character in a header value with an
 * IllegalHeaderValueException that keeps the value and quotes it in its
 * message, and a credential is exactly what a strategy sets, so that refusal
 * becomes an auth error that names no value, keeps no cause and has no status:
 * nothing was sent (SPEC §12, "The secrets are a closed set"). Only that
 * refusal: anything else the strategy or its token provider throws goes on as
 * it was. Every path that authenticates goes through the client's strategy, so
 * wrapping it once covers them all.
 *
 * [BearerAuth] judges its own header write, so a provider's failure is never
 * taken for it. A custom strategy is judged whole: the SDK cannot tell its
 * header writes from anything else in it that Ktor refuses.
 */
internal class RefusingUnsendableCredentials(private val strategy: AuthStrategy) : AuthStrategy {
    override suspend fun authenticate(request: HttpRequestBuilder) {
        if (strategy is BearerAuth) strategy.authenticate(request)
        else refusingUnsendableValue { strategy.authenticate(request) }
    }
}
