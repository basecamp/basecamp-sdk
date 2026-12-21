package com.basecamp.sdk

import com.basecamp.sdk.generated.Metadata
import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.http.ExecutorResend
import com.basecamp.sdk.http.KeyChangedOnResend
import io.ktor.client.plugins.HttpRequestTimeoutException
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlinx.io.IOException

/**
 * This executor, resending each request as its own [ExecutorRequest.retryPolicy]
 * says (SPEC.md §13 "Retrying an App Executor").
 *
 * The SDK never resends under an app executor: each call is one
 * [RequestExecutor.execute], and the request carries the operation's SPEC §7
 * policy for the executor to honour. This applies that policy the way
 * [DefaultExecutor] does, so an app's runtime doesn't write the retry rules
 * again:
 *
 * - A status in `retryOn` is resent while attempts remain, after the
 *   response's `Retry-After` when it carries one, else the policy's backoff
 *   (capped at 30 s, plus up to 100 ms of jitter). Any other status, and the
 *   last attempt's, is returned as it came.
 * - A thrown exception is resent while attempts remain when [isRetryable] says
 *   so; by default, [ExecutorRetry.isNetworkFailure]. Anything else is thrown
 *   at once, as are [ExecutorException] and cancellation.
 * - A request that may not be resent ([ExecutorRequest.idempotent] false) is
 *   sent once, whatever its policy says, and so is a cache-only read, which
 *   reaches no origin a resend could change. A hand-built request carrying
 *   [RetryPolicy.OPERATION_DEFAULT] gets its operation's declared policy.
 * - The wait between attempts ends with the caller's cancellation.
 *
 * Each attempt reaches this executor carrying its policy cut to one attempt,
 * so wrapping [DefaultExecutor] doesn't multiply its retries. It is
 * optional: an executor with its own retry rules keeps them and needs none of
 * this. What it can't do is the SDK's `onRetry` hook, which never fires under
 * an app executor; the request hooks still see one `execute` per call.
 *
 * When this executor implements [PageWalkStaging], so does the result,
 * forwarding both calls to it.
 */
fun RequestExecutor.retrying(
    isRetryable: (Throwable) -> Boolean = ExecutorRetry::isNetworkFailure,
): RequestExecutor =
    if (this is PageWalkStaging) {
        StagingRetryingExecutor(this, this, isRetryable)
    } else {
        RetryingExecutor(this, isRetryable)
    }

/** What [retrying] resends by default. */
object ExecutorRetry {
    /**
     * The thrown failures [DefaultExecutor] resends: an [IOException] (a
     * refused or reset connection, a connect or socket timeout) or the SDK's
     * own [BasecampException.Network], but not a request that used up its
     * whole time budget ([HttpRequestTimeoutException]), which a resend tends
     * to repeat. An app passing its own predicate to [retrying] can call this
     * for the failures it doesn't recognise.
     */
    fun isNetworkFailure(e: Throwable): Boolean = when (e) {
        is HttpRequestTimeoutException -> false
        is BasecampException.Network -> e.cause !is HttpRequestTimeoutException
        is IOException -> true
        else -> false
    }
}

internal open class RetryingExecutor(
    private val inner: RequestExecutor,
    private val isRetryable: (Throwable) -> Boolean,
) : RequestExecutor {
    override val supportsUploadProgress: Boolean get() = inner.supportsUploadProgress

    override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
        val policy = policyOf(request)
        val cacheOnly = isCacheOnly(request.requestOptions, request.headers)
        val maxAttempts = if (request.idempotent && !cacheOnly) policy.maxAttempts.coerceAtLeast(1) else 1

        // Each attempt is one send: a wrapped DefaultExecutor must not run its
        // own loop inside this one.
        val single = ExecutorRequest(
            request.operation, request.method, request.url, request.headers, request.body,
            request.idempotent, request.requestOptions,
            RetryPolicy(1, policy.retryOn, policy.baseDelayMs, policy.backoff),
        )

        var attempt = 1
        // The previous attempt's outcome, which ends the call when a resend is
        // refused before it is sent ([KeyChangedOnResend]).
        var previous: Result<ExecutorResponse>? = null
        while (true) {
            val delayMs: Long = try {
                // Past the first attempt, a DefaultExecutor beneath knows its
                // request is a resend, and refuses one whose `configure` changed
                // the Idempotency-Key the request carries (SPEC §13).
                val response = if (attempt > 1) withContext(ExecutorResend.element) { inner.execute(single) } else inner.execute(single)
                previous = Result.success(response)
                if (attempt >= maxAttempts || response.status !in policy.retryOn) return response
                parseRetryAfter(response.headers["Retry-After"])?.let { it.toLong() * 1000 }
                    ?: BasecampHttpClient.calculateBackoffDelay(policy.baseDelayMs, attempt, policy.backoff)
            } catch (e: CancellationException) {
                throw e
            } catch (e: KeyChangedOnResend) {
                // Never sent: the previous attempt's outcome stands, as with no retry.
                return checkNotNull(previous) { "a first attempt is never a resend" }.getOrThrow()
            } catch (e: ExecutorException) {
                throw e
            } catch (e: Exception) {
                previous = Result.failure(e)
                // A cancellation stays one when an executor wraps it, as Swift's check does.
                if (attempt >= maxAttempts || e.cause is CancellationException || !isRetryable(e)) throw e
                BasecampHttpClient.calculateBackoffDelay(policy.baseDelayMs, attempt, policy.backoff)
            }
            delay(delayMs)
            attempt += 1
        }
    }

    private companion object {
        /**
         * The request's policy, or for a hand-built one carrying
         * [RetryPolicy.OPERATION_DEFAULT], its operation's declared policy
         * under the client defaults (SPEC §13 item 2).
         */
        private fun policyOf(request: ExecutorRequest): RetryPolicy {
            val policy = request.retryPolicy
            if (policy !== RetryPolicy.OPERATION_DEFAULT) return policy
            if (request.operation.operation == BasecampHttpClient.DOWNLOAD_OPERATION) {
                return RetryPolicy(
                    BasecampConfig.DEFAULT_MAX_RETRIES, DOWNLOAD_RETRY_ON, policy.baseDelayMs,
                    RetryPolicy.Backoff.Exponential,
                )
            }
            val declared = Metadata.operations[request.operation.operation]?.retry ?: return policy
            return RetryPolicy(
                BasecampHttpClient.computeMaxAttempts(BasecampConfig.DEFAULT_MAX_RETRIES, declared.maxRetries),
                declared.retryOn, declared.baseDelayMs, RetryPolicy.Backoff.from(declared.backoff),
            )
        }
    }
}

internal class StagingRetryingExecutor(
    inner: RequestExecutor,
    private val staging: PageWalkStaging,
    isRetryable: (Throwable) -> Boolean,
) : RetryingExecutor(inner, isRetryable), PageWalkStaging {
    override suspend fun beginWalk(id: String) = staging.beginWalk(id)

    override suspend fun finishWalk(id: String, commit: Boolean) = staging.finishWalk(id, commit)
}
