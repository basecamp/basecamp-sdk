package com.basecamp.sdk.http

import io.ktor.client.HttpClient
import io.ktor.client.HttpClientConfig

/**
 * The message a caller sees when the SDK has to build its own [HttpClient] and
 * no Ktor engine is on the classpath. `basecamp-sdk` depends on the Ktor client
 * API only and bundles no engine, so the engine comes from the application:
 * `com.basecamp:basecamp-sdk-cio` (CIO), any other Ktor engine artifact (an
 * Android app's `ktor-client-okhttp`), or an explicit `engine`/`httpClient`.
 */
internal const val NO_ENGINE_MESSAGE: String =
    "No Ktor HTTP client engine is on the classpath. basecamp-sdk bundles none: " +
        "add com.basecamp:basecamp-sdk-cio, or a Ktor engine such as io.ktor:ktor-client-okhttp, " +
        "or pass one: BasecampClient { engine = ... } or { httpClient = ... }, " +
        "and client = ... to the OAuth helpers."

/**
 * Why a download's hop 2 cannot run under an app executor with no engine on
 * the classpath (SPEC §13 "Downloads"): the SDK fetches the signed URL itself,
 * never through the executor, and the builder refuses `engine` beside one.
 */
internal const val NO_ENGINE_DOWNLOAD_MESSAGE: String =
    "A download's second hop needs a Ktor HTTP client engine, and none is on the classpath. " +
        "Under a request executor the SDK fetches the signed file URL itself, never through the executor: " +
        "add com.basecamp:basecamp-sdk-cio or a Ktor engine such as io.ktor:ktor-client-okhttp, " +
        "or have your executor follow the redirect, so its final response is the file."

/**
 * Whether the platform can find a Ktor engine without being handed one. On the
 * JVM (Android included) that is Ktor's own lookup: a
 * `META-INF/services/io.ktor.client.HttpClientEngineContainer` entry, which every
 * Ktor engine artifact ships.
 */
internal expect fun defaultEngineAvailable(): Boolean

/**
 * Builds an [HttpClient] on whatever engine the classpath provides, the way
 * `HttpClient { }` does, but fails with [NO_ENGINE_MESSAGE] rather than Ktor's
 * generic one when there is none. Every site where the SDK builds a client
 * without a caller's engine goes through here.
 */
internal fun defaultHttpClient(block: HttpClientConfig<*>.() -> Unit): HttpClient {
    check(defaultEngineAvailable()) { NO_ENGINE_MESSAGE }
    return HttpClient(block)
}
