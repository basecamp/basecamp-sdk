package com.basecamp.sdk.http

import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngineBase
import io.ktor.client.engine.HttpClientEngineConfig
import io.ktor.client.engine.callContext
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.Headers
import io.ktor.http.HttpProtocolVersion
import io.ktor.http.HttpStatusCode
import io.ktor.util.AttributeKey
import io.ktor.util.date.GMTDate
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.InternalAPI

/** What a replayed call answers: a stored body under its (merged) stored headers. */
internal class CachedAnswer(val status: HttpStatusCode, val headers: Headers, val body: ByteArray)

/**
 * Marks a response the store answered (SPEC.md §17): the entry it came from,
 * and whether it answered a revalidation's 304 ([revalidated]) or a cacheOnly
 * read. BaseService reads it when a body does not decode, to remove the entry
 * and either refetch it once or fail with `cache_miss`.
 */
internal class CacheOrigin(val partition: String, val url: String, val revalidated: Boolean)

internal val CachedAnswerKey: AttributeKey<CachedAnswer> = AttributeKey("com.basecamp.sdk.CachedAnswer")
internal val CacheOriginKey: AttributeKey<CacheOrigin> = AttributeKey("com.basecamp.sdk.CacheOrigin")

/**
 * An engine that answers each request with the [CachedAnswer] its attributes
 * carry, and never touches the network. Generated services consume Ktor
 * [io.ktor.client.statement.HttpResponse]s, so a response the store answers is
 * made a real one here — status, headers, body and request URL all readable
 * the usual way — rather than a lookalike only some readers understand.
 */
private class CacheReplayEngine : HttpClientEngineBase("basecamp-response-cache") {
    override val config: HttpClientEngineConfig = HttpClientEngineConfig()

    @OptIn(InternalAPI::class)
    override suspend fun execute(data: HttpRequestData): HttpResponseData {
        val answer = data.attributes[CachedAnswerKey]
        return HttpResponseData(
            answer.status,
            GMTDate(),
            answer.headers,
            HttpProtocolVersion.HTTP_1_1,
            ByteReadChannel(answer.body),
            callContext(),
        )
    }
}

/** The client a [BasecampHttpClient] replays stored answers through. */
internal fun cacheReplayClient(): HttpClient = HttpClient(CacheReplayEngine()) {
    expectSuccess = false
    followRedirects = false
}
