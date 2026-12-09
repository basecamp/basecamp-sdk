package com.basecamp.sdk

/**
 * The SDK's own stack behind the [RequestExecutor] interface (SPEC.md §13
 * "Request Executor"): authentication, retry (§7, honouring
 * [ExecutorRequest.idempotent]), the caller's headers, values and
 * `configure`, and the Ktor client beneath, exactly as a client built with no
 * executor sends. The final response is returned whole, whatever its status,
 * save any redirect its redirect interceptor refuses (SPEC §13 "Redirect
 * Handling": a write's, on any origin; a hop down to http; a bad `Location`
 * or one hop too many, for example): that throws [BasecampException.Api]
 * carrying the 3xx's status and request id. A 3xx the interceptor passes
 * through (one without a `Location`, say) is returned, and a service maps it
 * to the same error.
 *
 * It exists to be wrapped: an app that wants to log every request, or route
 * some operations to its own runtime and the rest to the SDK's, builds one and
 * calls it from its own executor.
 *
 * ```kotlin
 * val sdkStack = DefaultExecutor { accessToken(token) }
 * val client = BasecampClient {
 *     executor = RequestExecutor { request ->
 *         log(request)
 *         sdkStack.execute(request)
 *     }
 * }
 * ```
 *
 * Configured with the same builder as [BasecampClient] (auth, engine or
 * httpClient, retry, timeout, baseUrl, hooks — its hooks fire per attempt,
 * beneath the client's own, which fire once per execute). [close] releases the
 * HTTP client it built, as [BasecampClient.close] does.
 */
class DefaultExecutor internal constructor(private val client: BasecampClient) : RequestExecutor, AutoCloseable {
    override suspend fun execute(request: ExecutorRequest): ExecutorResponse =
        client.httpClient.executeOnStack(request)

    /** Ktor reports a body's upload progress, which the stack forwards to [RequestBody.onProgress]. */
    override val supportsUploadProgress: Boolean get() = true

    override fun close() = client.close()
}

/** Builds a [DefaultExecutor] with the [BasecampClient] builder; setting `executor` there is refused. */
fun DefaultExecutor(block: BasecampClientBuilder.() -> Unit): DefaultExecutor {
    val builder = BasecampClientBuilder().apply(block)
    if (builder.executor != null) {
        throw BasecampException.Usage("DefaultExecutor is the SDK's own stack; it cannot take an executor")
    }
    return DefaultExecutor(builder.build())
}
