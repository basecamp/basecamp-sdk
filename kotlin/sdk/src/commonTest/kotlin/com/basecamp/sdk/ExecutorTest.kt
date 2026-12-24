package com.basecamp.sdk

import com.basecamp.sdk.generated.attachments
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.reports
import com.basecamp.sdk.generated.services.CreateProjectBody
import com.basecamp.sdk.generated.services.ReplaceTodoBody
import com.basecamp.sdk.generated.services.UpdateTodoBody
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.services.BaseService
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.respondOk
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.HttpStatusCode
import io.ktor.http.Url
import io.ktor.http.headersOf
import io.ktor.util.AttributeKey
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.delay
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonElement
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** SPEC.md §13 "Request Executor": the app-executor path. */
class ExecutorTest {

    private val base = "https://3.basecampapi.com"

    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1","people":{"team":{"count":0,"sample":[]}}}"""

    private val todo = """{"id":100,"content":"Buy milk","completed":false,"status":"active",""" +
        """"title":"Buy milk","type":"Todo","visible_to_clients":false,"inherits_status":true,""" +
        """"created_at":"2025-01-01T00:00:00Z","updated_at":"2025-01-01T00:00:00Z",""" +
        """"url":"https://3.basecampapi.com/1/buckets/1/todos/100.json",""" +
        """"app_url":"https://3.basecamp.com/1/buckets/1/todos/100",""" +
        """"creator":{"id":1,"name":"Test","created_at":"2025-01-01T00:00:00Z","updated_at":"2025-01-01T00:00:00Z"},""" +
        """"bucket":{"id":1,"name":"Project","type":"Project"},""" +
        """"parent":{"id":2,"title":"Todolist","type":"Todolist",""" +
        """"url":"https://3.basecampapi.com/1/buckets/1/todolists/2.json",""" +
        """"app_url":"https://3.basecamp.com/1/buckets/1/todolists/2"},"description_attachments":[]}"""

    private val json = headersOf(HttpHeaders.ContentType, "application/json")

    /** A scripted executor: records every request and answers from [answer]. */
    private class Recording(val answer: suspend (ExecutorRequest, Int) -> ExecutorResponse) : RequestExecutor {
        val requests = mutableListOf<ExecutorRequest>()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            requests.add(request)
            return answer(request, requests.size)
        }
    }

    private fun client(
        executor: RequestExecutor,
        block: BasecampClientBuilder.() -> Unit = {},
    ): BasecampClient = testBasecampClient {
        this.executor = executor
        block()
    }

    private fun status(code: Int, body: String = "") = ExecutorResponse(code, json, body.encodeToByteArray())

    // -- What the executor is handed --

    @Test
    fun buildsTheRequestWithoutAuthAndNeedsNoToken() = runTest {
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val projects = client(ex).forAccount("12345").projects.list()

        assertEquals(1, projects.size)
        assertEquals(1, ex.requests.size)
        val r = ex.requests.single()
        assertEquals(HttpMethod.Get, r.method)
        assertEquals("$base/12345/projects.json", r.url)
        assertEquals("ListProjects", r.operation.operation)
        assertTrue(r.idempotent)
        assertNull(r.body)
        assertEquals(setOf("user-agent", "accept"), r.headers.names().map { it.lowercase() }.toSet())
    }

    @Test
    fun callerHeadersAndOptionsReachTheExecutor() = runTest {
        val key = AttributeKey<String>("AppTag")
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "t1").with(key, "v")
        client(ex).forAccount("12345").projects.list(requestOptions = options)

        val r = ex.requests.single()
        assertEquals("t1", r.headers["X-Request-Tag"])
        assertEquals("v", r.requestOptions[key])
    }

    @Test
    fun cachePolicyRidesTheOptionsAndTheHeader() = runTest {
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val account = client(ex).forAccount("12345")
        account.projects.list(requestOptions = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly))
        account.projects.list(requestOptions = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.NetworkOnly))
        account.projects.list()

        assertEquals("only-if-cached", ex.requests[0].headers[HttpHeaders.CacheControl])
        assertEquals(CachePolicy.CacheOnly, ex.requests[0].requestOptions[CachePolicy.Key])
        assertEquals("no-cache", ex.requests[1].headers[HttpHeaders.CacheControl])
        assertNull(ex.requests[2].headers[HttpHeaders.CacheControl])
    }

    // -- One execute per call: no retry, no auth refresh --

    @Test
    fun a503GetExecutesOnce() = runTest {
        val ex = Recording { _, _ -> status(503) }
        val e = assertFailsWith<BasecampException> { client(ex).forAccount("12345").projects.list() }
        assertEquals(503, e.httpStatus)
        assertEquals(1, ex.requests.size)
    }

    @Test
    fun a401WithARefreshableTokenExecutesOnceAndNeverAsksForAToken() = runTest {
        var tokenCalls = 0
        val ex = Recording { _, _ -> status(401) }
        val c = client(ex) { accessToken { tokenCalls++; "t" } }
        assertFailsWith<BasecampException.Auth> { c.forAccount("12345").projects.list() }
        assertEquals(1, ex.requests.size)
        assertEquals(0, tokenCalls)
        assertNull(ex.requests.single().headers[HttpHeaders.Authorization])
    }

    @Test
    fun aThrownAppErrorExecutesOnceAndPassesThroughUnwrapped() = runTest {
        // SPEC §13: the executor's own failure is the app's, the same instance.
        val boom = IllegalStateException("connection reset")
        val ex = Recording { _, _ -> throw boom }
        val e = assertFailsWith<IllegalStateException> { client(ex).forAccount("12345").projects.list() }
        assertSame(boom, e)
        assertEquals(1, ex.requests.size)
    }

    @Test
    fun aPutExecutesOnce() = runTest {
        val ex = Recording { _, _ -> status(503) }
        assertFailsWith<BasecampException> {
            client(ex).forAccount("12345").todos.replace(100, ReplaceTodoBody(content = "x"))
        }
        assertEquals(1, ex.requests.size)
        val r = ex.requests.single()
        assertEquals(HttpMethod.Put, r.method)
        assertTrue(r.idempotent)
        assertEquals("application/json", r.body?.contentType)
    }

    @Test
    fun aPostIsMarkedNotIdempotent() = runTest {
        val ex = Recording { _, _ -> status(201, project) }
        client(ex).forAccount("12345").projects.create(CreateProjectBody(name = "P"))
        assertFalse(ex.requests.single().idempotent)
    }

    // -- Hooks --

    @Test
    fun hooksFireOncePerExecuteWithAttemptOneAndNeverRetry() = runTest {
        val starts = mutableListOf<Int>()
        var ends = 0
        var retries = 0
        val hooks = object : BasecampHooks {
            override fun onRequestStart(info: RequestInfo) { starts.add(info.attempt) }
            override fun onRequestEnd(info: RequestInfo, result: RequestResult) { ends++ }
            override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) { retries++ }
        }
        val ex = Recording { _, _ -> status(503) }
        assertFailsWith<BasecampException> {
            client(ex) { this.hooks = hooks }.forAccount("12345").projects.list()
        }
        assertEquals(listOf(1), starts)
        assertEquals(1, ends)
        assertEquals(0, retries)
    }

    /** Hooks that keep every [RequestResult] onRequestEnd reports. */
    private class Ends : BasecampHooks {
        val results = mutableListOf<RequestResult>()
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { results.add(result) }
    }

    @Test
    fun aGetAnsweredWithARevalidatedResponseEndsFromCache() = runTest {
        val ends = Ends()
        val ex = Recording { r, _ ->
            if (r.method == HttpMethod.Get) {
                ExecutorResponse(200, json, "[$project]".encodeToByteArray(), notModified = true)
            } else {
                ExecutorResponse(201, json, project.encodeToByteArray(), notModified = true)
            }
        }
        val account = client(ex) { hooks = ends }.forAccount("12345")
        account.projects.list()
        account.projects.create(CreateProjectBody(name = "P"))
        // Read on a GET only: the POST's flag is ignored.
        assertEquals(listOf(true, false), ends.results.map { it.fromCache })
    }

    @Test
    fun aGetWithoutTheFlagEndsFresh() = runTest {
        val ends = Ends()
        val ex = Recording { _, _ -> status(200, "[$project]") }
        client(ex) { hooks = ends }.forAccount("12345").projects.list()
        assertEquals(listOf(false), ends.results.map { it.fromCache })
    }

    @Test
    fun theFlagIsIgnoredOffA2xxAndAReturned304StaysAnApiError() = runTest {
        for (code in listOf(304, 404, 500)) {
            val ends = Ends()
            val ex = Recording { _, _ -> ExecutorResponse(code, json, ByteArray(0), notModified = true) }
            val e = assertFailsWith<BasecampException>("$code") {
                client(ex) { hooks = ends }.forAccount("12345").projects.list()
            }
            if (code != 404) assertEquals(BasecampException.CODE_API, e.code, "$code")
            assertEquals(listOf(false), ends.results.map { it.fromCache }, "$code")
        }
    }

    @Test
    fun theFourArgumentConstructorLeavesTheFlagFalse() {
        assertFalse(ExecutorResponse(200, json, ByteArray(0), null).notModified)
        assertFalse(ExecutorResponse(200).notModified)
    }

    @Test
    fun anAppExecutorClientBuildsNoNetworkEngine() = runTest {
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val c = client(ex)
        c.forAccount("12345").projects.list()
        assertTrue(c.httpClient.httpClient.engine is com.basecamp.sdk.http.MaterializerEngine)
        assertFalse(c.downloadClientBuilt)
    }

    // -- Refusals --

    @Test
    fun configureIsRefusedBeforeExecute() = runTest {
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val e = assertFailsWith<BasecampException.Usage> {
            client(ex).forAccount("12345").projects.list(requestOptions = RequestOptions.Default.withConfigure { })
        }
        assertTrue(e.message!!.contains("configure"))
        assertEquals(0, ex.requests.size)
        // On a keyed create too: nothing went out, so the refusal carries no key.
        val created = assertFailsWith<BasecampException.Usage> {
            client(ex).forAccount("12345").todos.create(
                2,
                com.basecamp.sdk.generated.services.CreateTodoBody(content = "x"),
                requestOptions = RequestOptions.Default.withConfigure { },
            )
        }
        assertEquals(0, ex.requests.size)
        assertNull(created.idempotencyKey, "nothing went out, so no key")
    }

    @Test
    fun anExecutorWithAnHttpClientIsRefused() {
        assertFailsWith<BasecampException.Usage> {
            client(Recording { _, _ -> status(200) }) { httpClient = HttpClient(MockEngine { respondOk() }) }
        }
    }

    @Test
    fun anExecutorWithAnEngineIsRefused() {
        assertFailsWith<BasecampException.Usage> {
            client(Recording { _, _ -> status(200) }) { engine = MockEngine { respondOk() } }
        }
    }

    @Test
    fun anExecutorWithTheCacheIsRefused() {
        assertFailsWith<BasecampException.Usage> {
            @Suppress("DEPRECATION")
            client(Recording { _, _ -> status(200) }) { enableCache = true }
        }
    }

    @Test
    fun aDefaultExecutorRefusesAnExecutorInside() {
        assertFailsWith<BasecampException.Usage> {
            DefaultExecutor { executor = Recording { _, _ -> status(200) } }
        }
    }

    // -- Error mapping --

    @Test
    fun anExecutorCacheMissIsCacheMiss() = runTest {
        val miss = ExecutorException.CacheMiss()
        val ex = Recording { _, _ -> throw miss }
        val e = assertFailsWith<BasecampException.CacheMiss> { client(ex).forAccount("12345").projects.list() }
        assertEquals(BasecampException.CODE_CACHE_MISS, e.code)
        assertFalse(e.retryable)
        assertSame(miss, e.cause)
        assertEquals(1, ex.requests.size)
    }

    @Test
    fun a504AnsweringOnlyIfCachedIsCacheMiss() = runTest {
        val ex = Recording { _, _ -> status(504) }
        val e = assertFailsWith<BasecampException.CacheMiss> {
            client(ex).forAccount("12345").projects.list(
                requestOptions = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly),
            )
        }
        assertEquals(504, e.httpStatus)
        assertFalse(e.retryable)
        assertEquals(1, ex.requests.size)
    }

    @Test
    fun a504WithoutOnlyIfCachedIsNotCacheMiss() = runTest {
        val ex = Recording { _, _ -> status(504) }
        val e = assertFailsWith<BasecampException> { client(ex).forAccount("12345").projects.list() }
        assertFalse(e is BasecampException.CacheMiss)
    }

    @Test
    fun anExecutorTimeoutIsARetryableNetworkError() = runTest {
        val timeout = ExecutorException.Timeout()
        val ex = Recording { _, _ -> throw timeout }
        val e = assertFailsWith<BasecampException.Network> { client(ex).forAccount("12345").projects.list() }
        assertTrue(e.retryable)
        assertSame(timeout, e.cause)
    }

    @Test
    fun cancellationPropagatesUnwrapped() = runTest {
        val ex = Recording { _, _ -> throw CancellationException("caller went away") }
        val e = assertFailsWith<CancellationException> { client(ex).forAccount("12345").projects.list() }
        assertEquals("caller went away", e.message)
    }

    // -- Composites carry the options to every constituent request --

    @Test
    fun todosUpdateCarriesOptionsToItsOnePut() = runTest {
        val ex = Recording { _, _ -> status(200, todo) }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "t")
        client(ex).forAccount("12345").todos.update(100, UpdateTodoBody(content = "y"), options)

        assertEquals(listOf(HttpMethod.Put), ex.requests.map { it.method })
        assertEquals(listOf("ReplaceTodo"), ex.requests.map { it.operation.operation })
        assertEquals("t", ex.requests.single().headers["X-Request-Tag"])
        assertSame(options, ex.requests.single().requestOptions)
    }

    @Test
    fun todosEditCarriesOptionsToTheGetAndThePut() = runTest {
        val ex = Recording { _, _ -> status(200, todo) }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "t")
        client(ex).forAccount("12345").todos.edit(100, options) { content = "z" }

        assertEquals(listOf(HttpMethod.Get, HttpMethod.Put), ex.requests.map { it.method })
        assertEquals(listOf("GetTodo", "ReplaceTodo"), ex.requests.map { it.operation.operation })
        assertTrue(ex.requests.all { it.headers["X-Request-Tag"] == "t" })
        // The edit's read revalidates (SPEC §18 rule 7); the write carries the caller's options as given.
        assertEquals(CachePolicy.NetworkOnly, ex.requests[0].requestOptions[CachePolicy.Key])
        assertEquals("no-cache", ex.requests[0].headers[HttpHeaders.CacheControl])
        assertSame(options, ex.requests[1].requestOptions)
    }

    @Test
    fun anEditReadReachesTheOriginThroughAnAppCacheWhateverTheCallersPolicy() = runTest {
        // An app cache that serves a GET from its store unless the request says no-cache.
        val stale = todo.replace("""{"id":100,""", """{"id":100,"description":"<p>stale</p>",""")
        val fresh = todo.replace("""{"id":100,""", """{"id":100,"description":"<p>fresh</p>",""")
        var originGets = 0
        val ex = Recording { r, _ ->
            when {
                r.method == HttpMethod.Get && r.headers[HttpHeaders.CacheControl] != "no-cache" -> status(200, stale)
                r.method == HttpMethod.Get -> { originGets++; status(200, fresh) }
                else -> status(200, fresh)
            }
        }
        val options = RequestOptions.Default
            .with(CachePolicy.Key, CachePolicy.CacheOnly)
            .withHeader("Cache-Control", "max-age=600")
        client(ex).forAccount("12345").todos.edit(100, options) { description = "$description!" }

        assertEquals(1, originGets)
        val put = ex.requests[1]
        val sent = (put.body!!.source as RequestBody.Source.Bytes).bytes.decodeToString()
        assertTrue(sent.contains("<p>fresh</p>!"), sent)
        assertFalse(sent.contains("stale"), sent)
        // The write is sent, never refused as a miss: a non-GET carries the
        // default policy, the caller's headers otherwise as given.
        assertEquals(CachePolicy.Default, put.requestOptions[CachePolicy.Key])
        assertEquals("max-age=600", put.headers[HttpHeaders.CacheControl])
        assertEquals(CachePolicy.NetworkOnly, ex.requests[0].requestOptions[CachePolicy.Key])
    }

    @Test
    fun aNonGetNeverCarriesACachePolicyToTheExecutor() = runTest {
        val ex = Recording { _, _ -> status(204, "") }
        val options = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly).withHeader("X-Request-Tag", "t")
        client(ex).forAccount("12345").todos.complete(100, requestOptions = options)
        val sent = ex.requests.single()
        assertEquals(HttpMethod.Post, sent.method)
        assertEquals(CachePolicy.Default, sent.requestOptions[CachePolicy.Key])
        assertEquals("t", sent.requestOptions.headers["X-Request-Tag"])
        assertNull(sent.headers[HttpHeaders.CacheControl])
    }

    @Test
    fun uploadProgressIsDeclaredNotAssumed() {
        assertFalse(client(Recording { _, _ -> status(200, "") }).supportsUploadProgress)
        val declares = object : RequestExecutor {
            override val supportsUploadProgress = true
            override suspend fun execute(request: ExecutorRequest) = ExecutorResponse(200)
        }
        assertTrue(client(declares).supportsUploadProgress)
        assertTrue(testBasecampClient { accessToken("t"); engine = MockEngine { respond("") } }.supportsUploadProgress)
        val sdkStack = DefaultExecutor { accessToken("t"); engine = MockEngine { respond("") } }
        assertTrue(sdkStack.supportsUploadProgress)
        sdkStack.close()
    }

    // SPEC §13: what the app's auth strategy throws inside a wrapped default
    // executor reaches the caller as the same instance, as from a client with
    // no executor; one shaped like an outcome reads as that outcome.
    @Test
    fun aWrappedDefaultExecutorsAuthErrorIsTheStrategysOwn() = runTest {
        val thrown = IllegalStateException("keychain locked")
        val failing = AuthStrategy { throw thrown }
        val sdkStack = DefaultExecutor { auth(failing); engine = MockEngine { respond("") } }
        val wrapper = object : RequestExecutor {
            override suspend fun execute(request: ExecutorRequest) = sdkStack.execute(request)
        }
        val wrapped = assertFailsWith<IllegalStateException> { client(wrapper).forAccount("12345").projects.get(1L) }
        assertSame(thrown, wrapped)
        val executorless = testBasecampClient { auth(failing); engine = MockEngine { respond("") } }
        assertSame(thrown, assertFailsWith<IllegalStateException> { executorless.forAccount("12345").projects.get(1L) })
        executorless.close()
        sdkStack.close()

        val timing = DefaultExecutor { auth { throw ExecutorException.Timeout() }; engine = MockEngine { respond("") } }
        val timingWrapper = object : RequestExecutor {
            override suspend fun execute(request: ExecutorRequest) = timing.execute(request)
        }
        val timedOut = assertFailsWith<BasecampException.Network> { client(timingWrapper).forAccount("12345").projects.get(1L) }
        assertTrue(timedOut.retryable)
        timing.close()
    }

    @Test
    fun theOperationsRetryPolicyReachesTheExecutor() = runTest {
        val ex = Recording { _, _ -> status(200, "[$project]") }
        val account = client(ex).forAccount("12345")
        account.projects.list()
        val get = ex.requests.single().retryPolicy
        assertEquals(3, get.maxAttempts)
        assertEquals(setOf(429, 503), get.retryOn)
        assertEquals(1000L, get.baseDelayMs)
        assertEquals(RetryPolicy.Backoff.Exponential, get.backoff)

        ex.requests.clear()
        val sgid = """{"attachable_sgid":"s"}"""
        val ex2 = Recording { _, _ -> status(200, sgid) }
        client(ex2).forAccount("12345").attachments.create("x".encodeToByteArray(), "text/plain", "a.txt")
        val upload = ex2.requests.single().retryPolicy
        // CreateAttachment is not idempotent: one attempt, with its own declared values.
        assertEquals(1, upload.maxAttempts)
        assertEquals(2000L, upload.baseDelayMs)
        assertEquals(setOf(429, 503), upload.retryOn)
    }

    // -- Walks: every page goes through the executor with the options --

    private class Walker(account: AccountClient) : BaseService(account) {
        fun walk(options: RequestOptions) = requestPaginatedAsFlow(
            OperationInfo("Todos", "ListTodos", "todo", false),
            options,
            { httpGet("/buckets/1/todolists/2/todos.json") },
        ) { body -> json.decodeFromString<List<JsonElement>>(body) }
    }

    private fun page(r: ExecutorRequest, body: String, next: String?) = ExecutorResponse(
        200,
        Headers.build {
            appendAll(json)
            if (next != null) append("Link", "<$next>; rel=\"next\"")
        },
        body.encodeToByteArray(),
        r.url,
    )

    @Test
    fun aFlowWalkCarriesOptionsToEveryPage() = runTest {
        val ex = Recording { r, n ->
            page(r, "[$todo]", if (n < 3) "$base/12345/buckets/1/todolists/2/todos.json?page=" + (n + 1) else null)
        }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "t")
        val items = Walker(client(ex).forAccount("12345")).walk(options).toList()

        assertEquals(3, items.size)
        assertEquals(3, ex.requests.size)
        assertTrue(ex.requests.all { it.requestOptions === options && it.headers["X-Request-Tag"] == "t" })
        assertTrue(ex.requests.all { it.operation.operation == "ListTodos" })
    }

    @Test
    fun aListWalkExecutesOncePerPage() = runTest {
        val ex = Recording { r, n -> page(r, "[$project]", if (n < 2) "$base/12345/projects.json?page=2" else null) }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "t")
        val projects = client(ex).forAccount("12345").projects.list(requestOptions = options)
        assertEquals(2, projects.size)
        assertEquals(2, ex.requests.size)
        // A full list is a page walk (SPEC §13 "Page walks"): each page carries
        // the caller's options plus its own PageWalk, one walk id, pages 1 and 2.
        assertTrue(ex.requests.all { it.requestOptions.headers == options.headers && it.headers["X-Request-Tag"] == "t" })
        val walks = ex.requests.map { it.requestOptions[PageWalk.Key]!! }
        assertEquals(listOf(1, 2), walks.map { it.page })
        assertEquals(1, walks.map { it.id }.distinct().size)
    }

    // -- Streaming bodies --

    @Test
    fun aStreamingBodyIsHandedToTheExecutorAsGiven() = runTest {
        val ex = Recording { _, _ -> status(200, """{"attachable_sgid":"s"}""") }
        val body = RequestBody.stream("image/png", length = 3) { ByteReadChannel(byteArrayOf(1, 2, 3)) }
        client(ex).forAccount("12345").attachments.create(body, "a.png")

        val r = ex.requests.single()
        assertSame(body, r.body)
        assertEquals(HttpMethod.Post, r.method)
        assertEquals("image/png", r.headers[HttpHeaders.ContentType])
        assertTrue(r.url.contains("name=a.png"))
        assertFalse(r.idempotent)
    }

    // -- Downloads: hop 1 through the executor --

    @Test
    fun downloadHopOneGoesThroughTheExecutor() = runTest {
        val ex = Recording { _, _ ->
            ExecutorResponse(200, headersOf(HttpHeaders.ContentType, "application/pdf"), "file-content".encodeToByteArray())
        }
        val result = client(ex).forAccount("12345")
            .downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
        assertEquals(1, ex.requests.size)
        assertEquals("/12345/attachments/abc/download/report.pdf", Url(ex.requests.single().url).encodedPath)
        assertNull(ex.requests.single().headers[HttpHeaders.Authorization])
        assertEquals("report.pdf", result.filename)
    }

    @Test
    fun aDownloadAnsweredAtHopOneBuildsNoBareClient() = runTest {
        val ex = Recording { _, _ ->
            ExecutorResponse(200, headersOf(HttpHeaders.ContentType, "application/pdf"), "file-content".encodeToByteArray())
        }
        val c = client(ex)
        c.forAccount("12345").downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
        assertFalse(c.downloadClientBuilt, "hop 1 answered 200: no hop 2, so no bare client")
    }

    @Test
    fun downloadHopOneCarriesTheDownloadRetrySet() = runTest {
        val ex = Recording { _, _ ->
            ExecutorResponse(200, headersOf(HttpHeaders.ContentType, "application/pdf"), "f".encodeToByteArray())
        }
        client(ex).forAccount("12345").downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
        val policy = ex.requests.single().retryPolicy
        assertEquals(setOf(429, 502, 503, 504), policy.retryOn, "SPEC §14 DOWNLOAD_RETRY_ON, never 500")
        assertEquals(RetryPolicy.Backoff.Exponential, policy.backoff)
        assertTrue(policy.maxAttempts >= 1)

        val ex2 = Recording { _, _ ->
            ExecutorResponse(200, headersOf(HttpHeaders.ContentType, "application/pdf"), "f".encodeToByteArray())
        }
        client(ex2) { enableRetry = false }.forAccount("12345")
            .downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
        assertEquals(1, ex2.requests.single().retryPolicy.maxAttempts)
    }

    private fun chainText(t: Throwable?): String =
        generateSequence(t) { it.cause }.joinToString(" | ") { "${it::class.simpleName}: ${it.message}" }

    @Test
    fun downloadHopOneFailuresCarryNothingTheExecutorSaid() = runTest {
        val signed = "https://3.basecampapi.com/12345/attachments/abc/download/report.pdf?sig=S1GNED"
        val throwers: List<Pair<String, suspend () -> Nothing>> = listOf(
            "ExecutorException.Timeout" to { throw ExecutorException.Timeout("timed out on $signed", Exception(signed)) },
            "BasecampException" to { throw BasecampException.Network("Network error: $signed", cause = Exception(signed)) },
            "ExecutorException.CacheMiss" to { throw ExecutorException.CacheMiss("not cached: $signed", Exception(signed)) },
            "an escaped withTimeout" to { withTimeout(1) { delay(10_000) }; error("unreachable") },
            "a CancellationException" to { throw CancellationException("cancelled at $signed") },
            "the app's own exception" to { throw IllegalStateException("failed at $signed", Exception(signed)) },
        )
        for ((name, thrower) in throwers) {
            val ex = Recording { _, _ -> thrower() }
            val thrown = try {
                client(ex).forAccount("12345").downloadURL(signed)
                null
            } catch (e: Throwable) {
                e
            }
            assertTrue(thrown != null, name)
            assertFalse("S1GNED" in chainText(thrown), "$name: ${chainText(thrown)}")
            if (thrown !is CancellationException) assertNull(thrown.cause, "$name: ${chainText(thrown)}")
        }
    }

    /** Counts the four hooks a call fires. */
    private class Counting : BasecampHooks {
        val counts = IntArray(4)
        var requestError: Throwable? = null
        override fun onOperationStart(info: OperationInfo) { counts[0]++ }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { counts[1]++ }
        override fun onRequestStart(info: RequestInfo) { counts[2]++ }
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { counts[3]++; requestError = result.error }
    }

    // -- A final status, 200 to 599 (SPEC §13) --

    @Test
    fun anExecutorStatusOutside200To599IsAUsageErrorNamingIt() = runTest {
        val download = "https://3.basecampapi.com/12345/attachments/abc/download/report.pdf"
        for (code in listOf(100, 103, 199, 600, 0, -1)) {
            for (call in listOf("get", "list", "download")) {
                val hooks = Counting()
                val ex = Recording { _, _ -> status(code, if (call == "list") "[$project]" else project) }
                val account = client(ex) { this.hooks = hooks }.forAccount("12345")
                val e = assertFailsWith<BasecampException.Usage>("$call answered $code") {
                    when (call) {
                        "get" -> account.projects.get(1L)
                        "list" -> account.projects.list()
                        else -> account.downloadURL(download)
                    }
                }
                assertTrue("$code" in e.message!!, "$call answered $code: ${e.message}")
                assertEquals(listOf(1, 1, 1, 1), hooks.counts.toList(), "$call answered $code: every hook fires once")
                assertSame<Throwable?>(e, hooks.requestError, "$call answered $code: onRequestEnd carries the refusal")
            }
        }
        for (code in listOf(200, 599)) {
            val ex = Recording { _, _ -> status(code, project) }
            val outcome = runCatching { client(ex).forAccount("12345").projects.get(1L) }
            assertFalse(outcome.exceptionOrNull() is BasecampException.Usage, "$code is a final status: ${outcome.exceptionOrNull()}")
        }
    }

    @Test
    fun aCallersWithTimeoutOrNullAroundAStalledDownloadReturnsNull() = runTest {
        val ex = Recording { _, _ -> delay(10_000); status(200) }
        val result = withTimeoutOrNull(100) {
            client(ex).forAccount("12345").downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
        }
        assertNull(result)
        val thrown = assertFailsWith<TimeoutCancellationException> {
            withTimeout(100) {
                client(ex).forAccount("12345").downloadURL("https://3.basecampapi.com/12345/attachments/abc/download/report.pdf")
            }
        }
        assertTrue("100" in thrown.message.orEmpty(), "the caller's own timeout: ${thrown.message}")
    }

    @Test
    fun anEditReadValidatesTheCallersHeadersBeforeStrippingCacheControl() = runTest {
        val ex = Recording { _, _ -> status(200, todo) }
        val options = RequestOptions.Default.withHeader("Cache-Control", "no-store\r\nX-Injected: 1")
        assertFailsWith<BasecampException.Usage> {
            client(ex).forAccount("12345").todos.edit(100, options) { content = "y" }
        }
        assertEquals(0, ex.requests.size, "refused before the GET, not after it at the PUT")
    }

    @Test
    fun aNextLinkOnTheOriginTheExecutorRedirectedToIsRefused() = runTest {
        val ex = Recording { _, n ->
            ExecutorResponse(
                200,
                Headers.build {
                    appendAll(json)
                    append("Link", "<https://elsewhere.example/12345/buckets/1/todolists/2/todos.json?page=" + (n + 1) + ">; rel=\"next\"")
                },
                "[$todo]".encodeToByteArray(),
                "https://elsewhere.example/12345/buckets/1/todolists/2/todos.json",
            )
        }
        val items = mutableListOf<JsonElement>()
        val e = assertFailsWith<BasecampException.Api> {
            Walker(client(ex).forAccount("12345")).walk(RequestOptions.Default).collect { items.add(it) }
        }
        assertTrue("different origin" in e.message!!, e.message)
        assertTrue("https://elsewhere.example" in e.message!! && "page=" !in e.message!!, e.message)
        assertEquals(1, items.size, "the first page's items were emitted before the refusal")
        assertEquals(1, ex.requests.size, "the next link on the redirected origin is never followed")
    }

    /**
     * A walk whose first page the executor says came from [finalUrl], with a
     * next link to [link]; the second page ends it. What was sent, and what
     * the walk threw.
     */
    private suspend fun walkFrom(
        finalUrl: String,
        link: String,
        block: BasecampClientBuilder.() -> Unit = {},
    ): Pair<Recording, Throwable?> {
        val ex = Recording { r, n ->
            ExecutorResponse(
                200,
                Headers.build {
                    appendAll(json)
                    if (n == 1) append("Link", "<$link>; rel=\"next\"")
                },
                "[$todo]".encodeToByteArray(),
                if (n == 1) finalUrl else r.url,
            )
        }
        val thrown = try {
            Walker(client(ex, block).forAccount("12345")).walk(RequestOptions.Default).toList()
            null
        } catch (e: BasecampException) {
            e
        }
        return ex to thrown
    }

    /** The same first page on the default stack (its page URL is its request URL): what the walk threw, and the sends. */
    private suspend fun defaultStackWalk(link: String): Pair<Throwable?, Int> {
        var sends = 0
        val c = testBasecampClient {
            accessToken("t")
            baseUrl = base
            enableRetry = false
            engine = MockEngine { _ ->
                sends++
                val headers = Headers.build {
                    appendAll(json)
                    if (sends == 1) append("Link", "<$link>; rel=\"next\"")
                }
                respond("[$todo]", HttpStatusCode.OK, headers)
            }
        }
        val thrown = try {
            Walker(c.forAccount("12345")).walk(RequestOptions.Default).toList()
            null
        } catch (e: BasecampException) {
            e
        }
        c.close()
        return thrown to sends
    }

    @Test
    fun aRelativeNextLinkResolvesAgainstTheExecutorsUrlByRfc3986() = runTest {
        val page = "$base/12345/buckets/1/todolists/9/todos.json"
        for ((link, expected) in listOf(
            "todos.json?page=2" to "$page?page=2",
            "?page=2" to "$page?page=2",
            "/12345/buckets/1/todolists/9/todos.json?page=2" to "$page?page=2",
            "../8/todos.json?page=2" to "$base/12345/buckets/1/todolists/8/todos.json?page=2",
        )) {
            val (ex, thrown) = walkFrom(page, link)
            assertNull(thrown, "$link: $thrown")
            assertEquals(2, ex.requests.size, link)
            assertEquals(expected, ex.requests[1].url, link)
        }
    }

    @Test
    fun anAbsoluteNextLinkBackToTheApiOriginAfterARedirectIsFollowed() = runTest {
        val next = "$base/12345/buckets/1/todolists/9/todos.json?page=2"
        val (ex, thrown) = walkFrom("https://elsewhere.example/12345/buckets/1/todolists/9/todos.json", next)
        assertNull(thrown, "$thrown")
        assertEquals(next, ex.requests[1].url)
    }

    @Test
    fun aForeignNextLinkIsRefusedWithTheDefaultStacksError() = runTest {
        for (link in listOf(
            "//evil.example/12345/buckets/1/todolists/2/todos.json?page=2",
            "HTTPS://evil.example/12345/buckets/1/todolists/2/todos.json?page=2",
            "http://3.basecampapi.com/12345/buckets/1/todolists/2/todos.json?page=2",
            "https://3.basecampapi.com:8443/12345/buckets/1/todolists/2/todos.json?page=2",
        )) {
            val (ex, thrown) = walkFrom("$base/12345/buckets/1/todolists/2/todos.json", link)
            val (stackThrown, stackSends) = defaultStackWalk(link)
            assertTrue(thrown is BasecampException.Api, "$link: $thrown")
            assertEquals(1, ex.requests.size, "$link was never sent")
            assertEquals(1, stackSends, "$link was never sent by the default stack")
            assertTrue(stackThrown is BasecampException.Api, "$link: $stackThrown")
            assertEquals(stackThrown.message, thrown.message, link)
            assertEquals(stackThrown.httpStatus, thrown.httpStatus, link)
            assertTrue("different origin" in thrown.message!! && "page=" !in thrown.message!!, thrown.message)
        }
    }

    @Test
    fun aDowngradedLocalhostNextLinkIsRefused() = runTest {
        val (ex, thrown) = walkFrom(
            "https://localhost:3000/12345/buckets/1/todolists/2/todos.json",
            "http://localhost:3000/12345/buckets/1/todolists/2/todos.json?page=2",
        ) { baseUrl = "https://localhost:3000" }
        assertTrue(thrown is BasecampException.Api, "$thrown")
        assertEquals(1, ex.requests.size, "the http next link is never followed")
    }

    // -- Observe over a fake caching executor --

    /** A fake app cache: answers a CacheOnly read from [cached], or misses. */
    private fun caching(cached: String?, network: suspend () -> ExecutorResponse) = Recording { r, _ ->
        if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) {
            check(r.headers[HttpHeaders.CacheControl] == "only-if-cached")
            if (cached == null) throw ExecutorException.CacheMiss() else status(200, cached)
        } else {
            network()
        }
    }

    @Test
    fun observeEmitsCacheThenNetworkOnAHit() = runTest {
        val ex = caching("[$project]") { status(200, "[$project,$project]") }
        val c = client(ex)
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()

        assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), seen.map { it.source })
        assertEquals(listOf(1, 2), seen.map { it.value.size })
        assertEquals(2, ex.requests.size)
        assertEquals(CachePolicy.NetworkOnly, ex.requests[1].requestOptions[CachePolicy.Key])
        assertEquals("no-cache", ex.requests[1].headers[HttpHeaders.CacheControl])
    }

    @Test
    fun theNetworkPassFillsAnExecutorCacheForTheNextObserve() = runTest {
        // A cache that stores only what a networkOnly read brings back, and
        // answers cacheOnly from storage; a default read stores nothing.
        val store = mutableMapOf<String, String>()
        val ex = Recording { r, _ ->
            when (r.requestOptions[CachePolicy.Key]) {
                CachePolicy.CacheOnly -> store[r.url]?.let { status(200, it) }
                    ?: throw ExecutorException.CacheMiss("nothing stored")
                CachePolicy.NetworkOnly -> "[$project]".also { store[r.url] = it }.let { status(200, it) }
                else -> status(200, "[$project]")
            }
        }
        val c = client(ex)
        val read: suspend (RequestOptions) -> List<*> = { o -> c.forAccount("12345").projects.list(requestOptions = o) }

        assertEquals(listOf(ObservedSource.Network), c.observe(read = read).toList().map { it.source })
        assertEquals(
            listOf(ObservedSource.Cache, ObservedSource.Network),
            c.observe(read = read).toList().map { it.source },
        )
    }

    @Test
    fun observeEmitsOnlyTheNetworkOnAMiss() = runTest {
        val ex = caching(null) { status(200, "[$project]") }
        val c = client(ex)
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(ObservedSource.Network), seen.map { it.source })
        assertEquals(2, ex.requests.size)
    }

    @Test
    fun observeKeepsTheCachedEmissionWhenTheNetworkFails() = runTest {
        val boom = IllegalStateException("offline")
        val ex = caching("[$project]") { throw boom }
        val c = client(ex)
        val seen = mutableListOf<Observed<*>>()
        val e = assertFailsWith<IllegalStateException> {
            c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.collect { seen.add(it) }
        }
        assertSame(boom, e)
        assertEquals(listOf(ObservedSource.Cache), seen.map { it.source })
    }

    @Test
    fun observePropagatesCancellation() = runTest {
        val ex = caching("[$project]") { throw CancellationException("stop") }
        val c = client(ex)
        assertFailsWith<CancellationException> {
            c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        }
    }

    @Test
    fun observeWithoutAnExecutorMakesOnlyTheNetworkPass() = runTest {
        var calls = 0
        val c = testBasecampClient {
            accessToken("t")
            engine = MockEngine { calls++; respond("[$project]", HttpStatusCode.OK, json) }
        }
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(ObservedSource.Network), seen.map { it.source })
        assertEquals(1, calls)
    }

    /** Answers a cache-only read from the cache, and every other GET with [network] at request n. */
    private fun revalidating(network: (Int) -> ExecutorResponse) = Recording { r, n ->
        if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) status(200, "[$project]") else network(n)
    }

    private fun revalidated(body: String) = ExecutorResponse(200, json, body.encodeToByteArray(), notModified = true)

    @Test
    fun observeMarksTheNetworkEmissionNotModifiedWhenTheExecutorRevalidated() = runTest {
        val c = client(revalidating { revalidated("[$project]") })
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), seen.map { it.source })
        assertEquals(listOf(false, true), seen.map { it.notModified })
    }

    @Test
    fun observeLeavesNotModifiedFalseForAFreshAnswer() = runTest {
        val c = client(revalidating { status(200, "[$project]") })
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(false, false), seen.map { it.notModified })
    }

    @Test
    fun oneFreshGetAmongRevalidatedOnesLeavesNotModifiedFalse() = runTest {
        // Requests 1 and 2 are the cache pass; 3 and 4 the network pass.
        for (fresh in listOf(3, 4)) {
            val c = client(revalidating { n -> if (n == fresh) status(200, "[$project]") else revalidated("[$project]") })
            val account = c.forAccount("12345")
            val seen = c.observe { o ->
                account.projects.list(requestOptions = o)
                account.projects.list(requestOptions = o)
            }.toList()
            assertEquals(false, seen.last().notModified, "fresh at $fresh")
        }
        val c = client(revalidating { revalidated("[$project]") })
        val account = c.forAccount("12345")
        val seen = c.observe { o ->
            account.projects.list(requestOptions = o)
            account.projects.list(requestOptions = o)
        }.toList()
        assertTrue(seen.last().notModified)
    }

    @Test
    fun aClientTheExecutorUsesInsideExecuteDoesNotCountTowardTheOuterPass() = runTest {
        // The executor's own lookup through another executor-backed client is
        // a fresh GET; what the pass counts is the flagged response it returns.
        val inner = client(Recording { _, _ -> status(200, "[$project]") })
        val c = client(
            Recording { r, _ ->
                if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) {
                    status(200, "[$project]")
                } else {
                    inner.forAccount("12345").projects.list()
                    revalidated("[$project]")
                }
            },
        )
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(false, true), seen.map { it.notModified })
    }

    @Test
    fun aGetTheReadTimesOutAndFallsBackFromMakesTheNetworkEmissionNotNotModified() = runTest {
        // The read's own withTimeoutOrNull cancels the second GET and falls
        // back: that value is not the cached one, whatever the first GET said.
        val c = client(
            Recording { r, _ ->
                when {
                    r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly -> status(200, "[$project]")
                    "/99999/" in r.url -> awaitCancellation()
                    else -> revalidated("[$project]")
                }
            },
        )
        val seen = c.observe { o ->
            val first = c.forAccount("12345").projects.list(requestOptions = o)
            val second = withTimeoutOrNull(1_000) { c.forAccount("99999").projects.list(requestOptions = o) }
            first.size to (second?.size ?: -1)
        }.toList()
        assertEquals(1 to -1, seen.last().value)
        assertEquals(listOf(false, false), seen.map { it.notModified })
    }

    @Test
    fun aNetworkPassThatSendsNothingIsNotNotModified() = runTest {
        val c = client(revalidating { revalidated("[$project]") })
        val seen = c.observe { 42 }.toList()
        assertEquals(ObservedSource.Network, seen.last().source)
        assertFalse(seen.last().notModified)
    }

    @Test
    fun theDefaultStackWithNoStoreNeverMarksNotModified() = runTest {
        val c = testBasecampClient {
            accessToken("t")
            engine = MockEngine { respond("[$project]", HttpStatusCode.OK, json) }
        }
        val seen = c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.toList()
        assertEquals(listOf(false), seen.map { it.notModified })
    }

    // -- Walk origin: resolve against the final URL, check the API origin (SPEC §8) --

    /** A walk to port Go's walkCases: its name, its page body, and the call. */
    private class WalkCase(val name: String, val body: String, val walk: suspend (AccountClient) -> Unit)

    private val walkCases = listOf(
        WalkCase("projects.list", "[$project]") { it.projects.list() },
        WalkCase("reports.personProgress", """{"person":{"id":1,"name":"x"},"events":[]}""") { it.reports.personProgress(1L) },
    )

    /** An executor answering request n with finals[n] as its final URL and links[n] as its next link. */
    private fun pages(body: String, finals: List<String>, links: List<String>) = Recording { r, n ->
        ExecutorResponse(
            200,
            Headers.build {
                appendAll(json)
                links.getOrNull(n - 1)?.let { append("Link", "<$it>; rel=\"next\"") }
            },
            body.encodeToByteArray(),
            finals.getOrNull(n - 1) ?: r.url,
        )
    }

    /** What the default stack throws for a first page whose next link is [target]. */
    private suspend fun defaultStackRefusal(wc: WalkCase, target: String): Throwable? {
        val c = testBasecampClient {
            accessToken("t")
            baseUrl = base
            enableRetry = false
            engine = MockEngine { respond(wc.body, HttpStatusCode.OK, Headers.build { appendAll(json); append("Link", "<$target>; rel=\"next\"") }) }
        }
        return try {
            wc.walk(c.forAccount("12345")); null
        } catch (e: BasecampException) {
            e
        } finally {
            c.close()
        }
    }

    @Test
    fun walksResolveAgainstTheFinalUrlAndCheckTheApiOrigin() = runTest {
        for (wc in walkCases) {
            // A relative link resolves against each page's final URL.
            run {
                val ex = pages(
                    wc.body,
                    listOf("$base/12345/moved/first.json", "$base/12345/elsewhere/second.json"),
                    listOf("next.json?page=2", "after.json?page=3"),
                )
                wc.walk(client(ex).forAccount("12345"))
                assertEquals(3, ex.requests.size, wc.name)
                assertEquals("$base/12345/moved/next.json?page=2", ex.requests[1].url, wc.name)
                assertEquals("$base/12345/elsewhere/after.json?page=3", ex.requests[2].url, wc.name)
            }
            // An absolute link back to the API origin from a foreign final URL, with no redirect history, is followed.
            run {
                val ex = pages(wc.body, listOf("https://mirror.example.com/12345/first.json"), listOf("$base/12345/projects.json?page=2"))
                wc.walk(client(ex).forAccount("12345"))
                assertEquals(2, ex.requests.size, wc.name)
                assertEquals("$base/12345/projects.json?page=2", ex.requests[1].url, wc.name)
            }
            // A link on the final URL's foreign origin is refused as the default stack refuses it.
            for (link in listOf("next.json?page=2", "https://mirror.example.com/12345/next.json?page=2")) {
                val ex = pages(wc.body, listOf("https://mirror.example.com/12345/first.json"), listOf(link))
                val thrown = try {
                    wc.walk(client(ex).forAccount("12345")); null
                } catch (e: BasecampException) {
                    e
                }
                val want = defaultStackRefusal(wc, "https://mirror.example.com/12345/next.json?page=2")
                assertTrue(want is BasecampException.Api, "${wc.name}: default stack gave $want")
                assertTrue(thrown is BasecampException.Api, "${wc.name} $link: $thrown")
                assertEquals(want.message, thrown.message, "${wc.name} $link")
                assertEquals(want.httpStatus, thrown.httpStatus, "${wc.name} $link")
                assertEquals(1, ex.requests.size, "${wc.name} $link was never sent")
            }
        }
    }

    // -- observePages (SPEC §13 "Reactive Reads") --

    private val page2 = "$base/12345/projects.json?page=2"

    private fun firstPage(next: String?) = ExecutorResponse(
        200,
        Headers.build { appendAll(json); if (next != null) append("Link", "<$next>; rel=\"next\"") },
        "[$project]".encodeToByteArray(),
    )

    private fun BasecampClient.observeProjectPages() =
        observePages { continuation, o -> forAccount("12345").projects.listPage(continuation = continuation, requestOptions = o) }

    @Test
    fun observePagesEmitsTheCachedPrefixThenTheWholeNetworkWalk() = runTest {
        val ex = Recording { r, _ ->
            val cacheOnly = r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly
            when {
                r.url == page2 && cacheOnly -> throw ExecutorException.CacheMiss()
                r.url == page2 -> status(200, "[$project,$project]")
                else -> firstPage(page2)
            }
        }
        val seen = client(ex).observeProjectPages().toList()

        assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), seen.map { it.source })
        assertEquals(1, seen[0].pages.size)
        assertFalse(seen[0].complete)
        assertEquals(page2, seen[0].pages[0].next)
        assertEquals(listOf(1, 2), seen[1].pages.map { it.items.size })
        assertTrue(seen[1].complete)
        // An untagged first page is emitted alone, page 2 never read from
        // the cache (SPEC §13 "Page walks"): nothing proves it is the same read.
        assertEquals(
            listOf(CachePolicy.CacheOnly, CachePolicy.NetworkOnly, CachePolicy.NetworkOnly),
            ex.requests.map { it.requestOptions[CachePolicy.Key] },
        )
        assertEquals(listOf(null, null, page2).map { it ?: "$base/12345/projects.json" }, ex.requests.map { it.url })
    }

    /** [page] as a cache-only answer of one stored walk, "w": page 1 tagged w/1, page 2 w/2. */
    private fun ExecutorRequest.tagged(page: ExecutorResponse): ExecutorResponse =
        ExecutorResponse(page.status, page.headers, page.body, walkTag = if (url == page2) "w/2" else "w/1")

    @Test
    fun observePagesMarksAFullyCachedListComplete() = runTest {
        // Both pages tagged as one walk's, so the cache pass may join them.
        val ex = Recording { r, _ ->
            val page = if (r.url == page2) status(200, "[$project]") else firstPage(page2)
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) r.tagged(page) else page
        }
        val seen = client(ex).observeProjectPages().toList()
        assertEquals(listOf(true, true), seen.map { it.complete })
        assertEquals(listOf(2, 2), seen.map { it.pages.size })
    }

    @Test
    fun observePagesEmitsOnlyTheNetworkWhenTheFirstPageMisses() = runTest {
        val ex = Recording { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) throw ExecutorException.CacheMiss() else firstPage(null)
        }
        val seen = client(ex).observeProjectPages().toList()
        assertEquals(listOf(ObservedSource.Network), seen.map { it.source })
        assertEquals(2, ex.requests.size)
    }

    @Test
    fun observePagesWithoutAStoreOrExecutorMakesOnlyTheNetworkPass() = runTest {
        var calls = 0
        val c = testBasecampClient {
            accessToken("t")
            baseUrl = base
            engine = MockEngine { request ->
                calls++
                assertEquals("no-cache", request.headers[HttpHeaders.CacheControl])
                val headers = Headers.build { appendAll(json); if (calls == 1) append("Link", "<$page2>; rel=\"next\"") }
                respond("[$project]", HttpStatusCode.OK, headers)
            }
        }
        val seen = c.observeProjectPages().toList()
        assertEquals(listOf(ObservedSource.Network), seen.map { it.source })
        assertEquals(2, seen[0].pages.size)
        assertTrue(seen[0].complete)
        assertEquals(2, calls)
    }

    /** A two-page list, page 1 linking to page 2, on the default stack under [cap]. */
    private suspend fun networkWalkUnderCap(cap: Int): Pair<ObservedPages<*>, Int> {
        var calls = 0
        val c = testBasecampClient {
            accessToken("t")
            baseUrl = base
            maxPages = cap
            engine = MockEngine {
                calls++
                val headers = Headers.build { appendAll(json); if (calls == 1) append("Link", "<$page2>; rel=\"next\"") }
                respond("[$project]", HttpStatusCode.OK, headers)
            }
        }
        return c.observeProjectPages().toList().single() to calls
    }

    @Test
    fun observePagesNetworkEmissionIsIncompleteWhenTheMaxPagesCapLeavesANextPage() = runTest {
        // Complete means the list was read to its end (§8 truncation): a caller
        // reconciling deletions on it must not drop what page 2 holds.
        val (seen, calls) = networkWalkUnderCap(1)
        assertEquals(1, calls)
        assertEquals(page2, seen.pages.single().next)
        assertFalse(seen.complete)
    }

    @Test
    fun observePagesNetworkEmissionIsCompleteWhenTheWalkReachesTheLastPage() = runTest {
        for (cap in listOf(2, 3)) {
            val (seen, calls) = networkWalkUnderCap(cap)
            assertEquals(2, calls, "cap=$cap")
            assertEquals(listOf(page2, null), seen.pages.map { it.next }, "cap=$cap")
            assertTrue(seen.complete, "cap=$cap")
        }
    }

    @Test
    fun observePagesKeepsTheCachedEmissionWhenTheNetworkFails() = runTest {
        val boom = IllegalStateException("offline")
        val ex = Recording { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) firstPage(null) else throw boom
        }
        val seen = mutableListOf<ObservedPages<*>>()
        val e = assertFailsWith<IllegalStateException> { client(ex).observeProjectPages().collect { seen.add(it) } }
        assertSame(boom, e)
        assertEquals(listOf(ObservedSource.Cache), seen.map { it.source })
    }

    @Test
    fun observePagesMarksTheNetworkWalkNotModifiedWhenEveryPageRevalidated() = runTest {
        val ex = Recording { r, _ ->
            val cacheOnly = r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly
            val page = if (r.url == page2) status(200, "[$project]") else firstPage(page2)
            // Tagged, so the cache emission holds both pages: a network walk
            // unchanged from a shorter cache emission is not notModified.
            if (cacheOnly) r.tagged(page) else ExecutorResponse(page.status, page.headers, page.body, notModified = true)
        }
        val seen = client(ex).observeProjectPages().toList()
        assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), seen.map { it.source })
        assertEquals(listOf(2, 2), seen.map { it.pages.size })
        assertEquals(listOf(false, true), seen.map { it.notModified })
    }

    @Test
    fun observePagesLeavesNotModifiedFalseWhenAnyPageIsFresh() = runTest {
        for (freshUrl in listOf("$base/12345/projects.json", page2)) {
            val ex = Recording { r, _ ->
                val cacheOnly = r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly
                val page = if (r.url == page2) status(200, "[$project]") else firstPage(page2)
                when {
                    cacheOnly -> r.tagged(page)
                    r.url == freshUrl -> page
                    else -> ExecutorResponse(page.status, page.headers, page.body, notModified = true)
                }
            }
            val seen = client(ex).observeProjectPages().toList()
            assertEquals(listOf(false, false), seen.map { it.notModified }, "fresh: $freshUrl")
        }
    }

    @Test
    fun cancellingObservePagesCancelsTheReadInFlight() = runTest {
        val started = CompletableDeferred<Unit>()
        var cancelled = false
        val ex = Recording { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) throw ExecutorException.CacheMiss()
            started.complete(Unit)
            try {
                awaitCancellation()
            } catch (e: CancellationException) {
                cancelled = true
                throw e
            }
        }
        val job = launch { client(ex).observeProjectPages().collect { } }
        started.await()
        job.cancelAndJoin()
        assertTrue(cancelled, "the executor's read was cancelled")
        assertTrue(job.isCancelled)
    }
}
