package com.basecamp.sdk.http

import com.basecamp.sdk.ExecutorResponse
import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngineBase
import io.ktor.client.engine.HttpClientEngineConfig
import io.ktor.client.engine.callContext
import io.ktor.client.request.HttpRequestData
import io.ktor.client.request.HttpResponseData
import io.ktor.http.HttpProtocolVersion
import io.ktor.http.HttpStatusCode
import io.ktor.util.AttributeKey
import io.ktor.util.date.GMTDate
import io.ktor.utils.io.ByteReadChannel
import io.ktor.utils.io.InternalAPI

/** The executor's answer, stashed on the materializing request for [MaterializerEngine]. */
internal val MaterializedResponseKey: AttributeKey<ExecutorResponse> =
    AttributeKey("com.basecamp.sdk.MaterializedResponse")

/**
 * Not a transport. Under an app executor the request has already been sent,
 * by the executor, in the caller's coroutine, before this runs; the engine
 * only turns the [ExecutorResponse] stashed under [MaterializedResponseKey]
 * into the [io.ktor.client.statement.HttpResponse] the service layer reads.
 * It never touches the network, so a request without a stashed response is a
 * bug, not a fallback.
 */
internal class MaterializerEngine : HttpClientEngineBase("basecamp-executor-materializer") {
    override val config: HttpClientEngineConfig = HttpClientEngineConfig()

    @InternalAPI
    override suspend fun execute(data: HttpRequestData): HttpResponseData {
        val response = data.attributes.getOrNull(MaterializedResponseKey)
            ?: error("The executor materializer was asked to send a request; under an app executor nothing is sent here")
        return HttpResponseData(
            statusCode = HttpStatusCode.fromValue(response.status),
            requestTime = GMTDate(),
            headers = response.headers,
            version = HttpProtocolVersion.HTTP_1_1,
            body = ByteReadChannel(response.body),
            callContext = callContext(),
        )
    }
}

/** The materializer client: no redirects followed, no status validation, no plugins of the app's. */
internal fun materializerClient(): HttpClient = HttpClient(MaterializerEngine()) {
    followRedirects = false
    expectSuccess = false
}
