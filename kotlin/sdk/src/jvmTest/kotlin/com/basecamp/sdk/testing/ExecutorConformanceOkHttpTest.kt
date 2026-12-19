package com.basecamp.sdk.testing

import com.basecamp.sdk.CachePolicy
import com.basecamp.sdk.ExecutorException
import com.basecamp.sdk.ExecutorRequest
import com.basecamp.sdk.ExecutorResponse
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestExecutor
import io.ktor.client.HttpClient
import io.ktor.client.engine.okhttp.OkHttp
import io.ktor.client.request.header
import io.ktor.client.request.request
import io.ktor.client.request.setBody
import io.ktor.client.statement.readRawBytes
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.content.ByteArrayContent
import io.ktor.http.content.OutgoingContent
import io.ktor.utils.io.ByteWriteChannel
import io.ktor.utils.io.copyTo
import okhttp3.Cache
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import java.io.File
import java.nio.file.Files
import java.util.Collections
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * late-304 over the executor an Android app brings: a Ktor client on OkHttp
 * with an [okhttp3.Cache], shaped as basecamp/bc4-android's
 * `AppClientExecutor` is. The SDK's cache policy becomes the request's
 * Cache-Control: cacheOnly `only-if-cached` (OkHttp's 504 a miss),
 * networkOnly `max-age=0` (a conditional request while an entry is stored),
 * any other read none, so OkHttp answers a fresh entry itself. late-304 sends
 * its held read network-only, so this executor puts the late 304 on the wire.
 *
 * Run by jvmTestOkHttp (sdk/build.gradle.kts), not jvmTest, so that jvmTest's
 * classpath keeps one engine. Only late-304 is asserted: this executor is a
 * replica of the app's policy mapping, not a candidate for every case.
 */
class ExecutorConformanceOkHttpTest {

    private val clients = mutableListOf<HttpClient>()
    private val cacheDirs = mutableListOf<File>()

    /** Every network exchange OkHttp made for late-304's resources: "path status If-None-Match". */
    private val exchanges = Collections.synchronizedList(mutableListOf<String>())

    @AfterTest
    fun teardown() {
        clients.forEach { it.close() }
        cacheDirs.forEach { it.deleteRecursively() }
    }

    private val recording = Interceptor { chain ->
        val request = chain.request()
        chain.proceed(request).also { response ->
            if (request.url.encodedPath.startsWith("/late-304/")) {
                exchanges += "${request.url.encodedPath} ${response.code} ${request.header("If-None-Match")}"
            }
        }
    }

    private fun client(): HttpClient {
        val dir = Files.createTempDirectory("sdk-okhttp-cache").toFile().also { cacheDirs += it }
        return HttpClient(OkHttp) {
            expectSuccess = false
            followRedirects = false
            engine {
                preconfigured = OkHttpClient.Builder()
                    .cache(Cache(dir, 10L * 1024 * 1024))
                    .addNetworkInterceptor(recording)
                    .build()
            }
        }.also { clients += it }
    }

    private class OkHttpCacheExecutor(private val client: HttpClient) : RequestExecutor {
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            val policy = request.requestOptions[CachePolicy.Key]
            val response = client.request(request.url) {
                method = request.method
                request.headers.forEach { name, values ->
                    // Content-Type goes with the body, and Cache-Control comes from the policy.
                    if (!name.equals(HttpHeaders.ContentType, true) && !name.equals(HttpHeaders.CacheControl, true)) {
                        values.forEach { header(name, it) }
                    }
                }
                when {
                    policy == CachePolicy.CacheOnly -> header(HttpHeaders.CacheControl, "only-if-cached")
                    policy == CachePolicy.NetworkOnly -> header(HttpHeaders.CacheControl, "max-age=0")
                }
                request.body?.let { setBody(it.toContent()) }
            }
            if (policy == CachePolicy.CacheOnly && response.status.value == 504) throw ExecutorException.CacheMiss()
            return ExecutorResponse(response.status.value, response.headers, response.readRawBytes(), response.call.request.url.toString())
        }

        private fun RequestBody.toContent(): OutgoingContent {
            val type = ContentType.parse(contentType)
            val source = source
            return if (source is RequestBody.Source.Bytes) {
                ByteArrayContent(source.bytes, type)
            } else {
                object : OutgoingContent.WriteChannelContent() {
                    override val contentType = type
                    override val contentLength = length

                    override suspend fun writeTo(channel: ByteWriteChannel) {
                        open().copyTo(channel)
                    }
                }
            }
        }
    }

    @Test
    fun theAppsShapeReachesTheLate304AndPasses() {
        // Read A, network-only, goes out carrying version 1's ETag and is
        // held; read B replaces the entry with version 2; A's late 304 then
        // reaches OkHttp's Cache.update, whose edit through the snapshot A read
        // is refused once the entry changed, so version 2 stays stored.
        val case = ExecutorConformance.check { OkHttpCacheExecutor(client()) }.results.single { it.name == "late-304" }
        assertTrue(case.passed, case.toString())
        assertEquals(
            "outside a walk, kept version 2 through a late 304 for version 1; does not stage (not PageWalkStaging)",
            case.detail,
        )
        assertEquals(
            listOf(
                "/late-304/plain.json 200 null",
                // B, sent while A was held, carrying the same validator A did.
                "/late-304/plain.json 200 \"late-304-1\"",
                // A, the late 304.
                "/late-304/plain.json 304 \"late-304-1\"",
            ),
            exchanges.toList(),
        )
    }
}
