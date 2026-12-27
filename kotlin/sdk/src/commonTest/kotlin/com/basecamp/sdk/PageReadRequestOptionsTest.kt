package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.reports
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.client.request.HttpRequestData
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.util.AttributeKey
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

/**
 * Page siblings take request options exactly as their walks do (SPEC.md §13
 * "Per-Call Request Options", §8 "Single-Page Reads"): the caller's headers,
 * values and cache policy reach the one request a page read sends, on the
 * first page and on a continuation, on the default stack and under an app
 * executor.
 */
class PageReadRequestOptionsTest {

    private val base = "https://3.basecampapi.com"
    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1","people":{"team":{"count":0,"sample":[]}}}"""
    private val wrapped = """{"person":{"id":45678,"name":"Victor Cooper"},"events":[]}"""
    private val jsonHeaders = headersOf(HttpHeaders.ContentType, "application/json")

    private val appKey = AttributeKey<String>("AppValue")
    private val options = RequestOptions.Default
        .with(appKey, "v")
        .with(CachePolicy.Key, CachePolicy.CacheOnly)
        .withHeader("X-Request-Tag", "tag")

    /** A default-stack client over an app-owned HttpClient whose plugin reads the app's value. */
    private fun stack(body: String, requests: MutableList<HttpRequestData>, pluginSaw: MutableList<String?>): BasecampClient {
        val key = appKey
        val http = HttpClient(MockEngine { request ->
            requests.add(request)
            respond(body, HttpStatusCode.OK, jsonHeaders)
        }) {
            install(createClientPlugin("AppValueProbe") {
                onRequest { request, _ -> pluginSaw.add(request.attributes.getOrNull(key)) }
            })
        }
        return testBasecampClient {
            accessToken("t")
            baseUrl = base
            httpClient = http
        }
    }

    private fun assertCarried(requests: List<HttpRequestData>, pluginSaw: List<String?>, count: Int) {
        assertEquals(count, requests.size)
        for (r in requests) {
            assertEquals("tag", r.headers["X-Request-Tag"])
            assertEquals("v", r.attributes[appKey])
            assertEquals("only-if-cached", r.headers[HttpHeaders.CacheControl])
        }
        assertEquals(List(count) { "v" }, pluginSaw)
    }

    @Test
    fun aPageSiblingsFirstPageAndContinuationCarryTheOptions() = runTest {
        val requests = mutableListOf<HttpRequestData>()
        val pluginSaw = mutableListOf<String?>()
        val projects = stack("[$project]", requests, pluginSaw).forAccount("12345").projects
        projects.listPage(requestOptions = options)
        projects.listPage(continuation = "$base/12345/projects.json?page=2", requestOptions = options)
        assertCarried(requests, pluginSaw, 2)
    }

    @Test
    fun aWrappedPageSiblingCarriesTheOptions() = runTest {
        val requests = mutableListOf<HttpRequestData>()
        val pluginSaw = mutableListOf<String?>()
        val reports = stack(wrapped, requests, pluginSaw).forAccount("12345").reports
        reports.personProgressPage(7L, requestOptions = options)
        reports.personProgressPage(7L, continuation = "$base/12345/reports/users/progress/7.json?page=2", requestOptions = options)
        assertCarried(requests, pluginSaw, 2)
    }

    @Test
    fun anOwnedHeaderOnAContinuationIsRefusedBeforeAnyRequest() = runTest {
        val requests = mutableListOf<HttpRequestData>()
        val projects = stack("[$project]", requests, mutableListOf()).forAccount("12345").projects
        assertFailsWith<BasecampException.Usage> {
            projects.listPage(
                continuation = "$base/12345/projects.json?page=2",
                requestOptions = RequestOptions.Default.withHeader("Authorization", "Bearer x"),
            )
        }
        assertEquals(0, requests.size)
    }

    /** An app executor that records each request and answers one page. */
    private class Recording(val body: String) : RequestExecutor {
        val requests = mutableListOf<ExecutorRequest>()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            requests.add(request)
            return ExecutorResponse(200, headersOf(HttpHeaders.ContentType, "application/json"), body.encodeToByteArray())
        }
    }

    @Test
    fun anAppExecutorSeesAPageReadsHeaderAndCachePolicy() = runTest {
        val ex = Recording("[$project]")
        val projects = testBasecampClient { executor = ex }.forAccount("12345").projects
        projects.listPage(requestOptions = options)
        projects.listPage(continuation = "$base/12345/projects.json?page=2", requestOptions = options)

        assertEquals(2, ex.requests.size)
        for (r in ex.requests) {
            assertEquals(CachePolicy.CacheOnly, r.requestOptions[CachePolicy.Key])
            assertEquals("v", r.requestOptions[appKey])
            assertEquals("tag", r.headers["X-Request-Tag"])
            assertEquals("only-if-cached", r.headers[HttpHeaders.CacheControl])
        }
    }

    @Test
    fun configureOnAPageReadUnderAnAppExecutorIsRefusedBeforeExecute() = runTest {
        val ex = Recording("[$project]")
        val projects = testBasecampClient { executor = ex }.forAccount("12345").projects
        val configured = RequestOptions.Default.withConfigure { }
        for (continuation in listOf(null, "$base/12345/projects.json?page=2")) {
            val e = assertFailsWith<BasecampException.Usage> {
                projects.listPage(continuation = continuation, requestOptions = configured)
            }
            assertTrue("configure" in e.message!!, e.message)
        }
        assertEquals(0, ex.requests.size)
    }
}
