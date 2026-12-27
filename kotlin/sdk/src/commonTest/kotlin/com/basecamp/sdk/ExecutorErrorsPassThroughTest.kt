package com.basecamp.sdk

import com.basecamp.sdk.generated.cards
import com.basecamp.sdk.generated.comments
import com.basecamp.sdk.generated.documents
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.recordings
import com.basecamp.sdk.generated.schedules
import com.basecamp.sdk.generated.services.UpdateDocumentBody
import com.basecamp.sdk.generated.services.UpdateTodoBody
import com.basecamp.sdk.generated.services.UpdateTodolistBody
import com.basecamp.sdk.generated.todolists
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.services.RecordingRef
import io.ktor.client.engine.mock.MockEngine
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.yield
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.headersOf
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue
import kotlin.time.Duration

/**
 * SPEC.md §13 "The executor's own errors are the app's": under an app executor
 * an exception the executor throws reaches the caller, onRequestEnd and
 * onOperationEnd as the same instance, through every public path, composites
 * included. A download's hop 1 keeps its fixed projection (SPEC §9, §14).
 *
 * [AppError] is copyable (a public message constructor), so a coroutine
 * boundary's stack-trace recovery, which the test JVM runs with assertions on,
 * would hand back a copy: [assertSame] fails on one.
 */
class ExecutorErrorsPassThroughTest {

    class AppError(message: String) : Exception(message)

    private val base = "https://3.basecampapi.com"
    private val json = headersOf(HttpHeaders.ContentType, "application/json")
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

    /** Records the errors every end hook is handed. */
    private class Ends : BasecampHooks {
        val requestErrors = mutableListOf<Throwable?>()
        val operationErrors = mutableListOf<Throwable?>()
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { requestErrors += result.error }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { operationErrors += result.error }
    }

    private class Scripted(val answer: (ExecutorRequest, Int) -> ExecutorResponse) : RequestExecutor {
        val requests = mutableListOf<ExecutorRequest>()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            requests += request
            return answer(request, requests.size)
        }
    }

    private fun client(executor: RequestExecutor, hooks: BasecampHooks = NoopHooks) = testBasecampClient {
        this.executor = executor
        this.hooks = hooks
    }

    private fun ok(body: String, extra: Map<String, String> = emptyMap()) = ExecutorResponse(
        200,
        headersOf(*(mapOf(HttpHeaders.ContentType to "application/json") + extra).map { (k, v) -> k to listOf(v) }.toTypedArray()),
        body.encodeToByteArray(),
    )

    @Test
    fun aServiceCallSurfacesTheExecutorsOwnInstanceAndTheHooksSeeIt() = runTest {
        val boom = AppError("offline")
        val ends = Ends()
        val ex = Scripted { _, _ -> throw boom }
        val thrown = assertFailsWith<AppError> { client(ex, ends).forAccount("12345").projects.list() }
        assertSame(boom, thrown, "the caller gets the instance the executor threw")
        assertNull(thrown.cause, "nothing is chained onto it")
        assertSame(boom, ends.requestErrors.single(), "onRequestEnd gets the same instance")
        assertSame(boom, ends.operationErrors.single(), "onOperationEnd gets the same instance")
        assertEquals(1, ex.requests.size)
    }

    @Test
    fun aCallWithRequestOptionsSurfacesTheSameInstance() = runTest {
        val boom = AppError("offline")
        val ex = Scripted { _, _ -> throw boom }
        val thrown = assertFailsWith<AppError> {
            client(ex).forAccount("12345").projects.get(1L, requestOptions = RequestOptions.Default.withHeader("X-Tag", "t"))
        }
        assertSame(boom, thrown)
    }

    @Test
    fun aWalksSecondPageSurfacesTheSameInstance() = runTest {
        val boom = AppError("offline on page 2")
        val ex = Scripted { _, n ->
            if (n == 1) ok("[$project]", mapOf("Link" to "<$base/12345/projects.json?page=2>; rel=\"next\"")) else throw boom
        }
        val thrown = assertFailsWith<AppError> { client(ex).forAccount("12345").projects.list() }
        assertSame(boom, thrown)
        assertEquals(2, ex.requests.size)
    }

    @Test
    fun observesNetworkPassEndsWithTheSameInstance() = runTest {
        val boom = AppError("offline")
        val ex = Scripted { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) ok("[$project]") else throw boom
        }
        val c = client(ex)
        val thrown = assertFailsWith<AppError> {
            c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.collect { }
        }
        assertSame(boom, thrown)
    }

    @Test
    fun observePagesNetworkPassEndsWithTheSameInstance() = runTest {
        val boom = AppError("offline")
        val ex = Scripted { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) ok("[$project]") else throw boom
        }
        val c = client(ex)
        val thrown = assertFailsWith<AppError> {
            c.observePages { continuation, o ->
                c.forAccount("12345").projects.listPage(continuation = continuation, requestOptions = o)
            }.collect { }
        }
        assertSame(boom, thrown)
    }

    @Test
    fun aCacheOnlyPassFailingWithTheAppsErrorStillFallsThroughToTheNetwork() = runTest {
        // observe's cache pass reads any failure as "no cached emission" (SPEC §13).
        val ex = Scripted { r, _ ->
            if (r.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly) throw AppError("no cache") else ok("[$project]")
        }
        val c = client(ex)
        var emissions = 0
        c.observe { o -> c.forAccount("12345").projects.list(requestOptions = o) }.collect { emissions++ }
        assertEquals(1, emissions)
    }

    /**
     * Every hand-written composite (SPEC §18): its catches take only the SDK's
     * own types (a 404, a decode failure), so the app's error passes each
     * unchanged, whichever constituent call raised it.
     */
    @Test
    fun everyCompositePassesTheAppsErrorThrough() = runTest {
        val composites: List<Pair<String, suspend (AccountClient) -> Any?>> = listOf(
            "todos.update" to { a -> a.todos.update(100, UpdateTodoBody(content = "x")) },
            "todolists.update" to { a -> a.todolists.update(2, UpdateTodolistBody(name = "x")) },
            "documents.update" to { a -> a.documents.update(42, UpdateDocumentBody(title = "x")) },
            "cards.update" to { a -> a.cards.update(7, title = "x") },
            "schedules.updateEntry" to { a -> a.schedules.updateEntry(9, summary = "x") },
            "comments.expandMentions" to { a -> a.comments.expandMentions("<div>hi</div>", listOf(1L)) },
            "comments.createWithMentions" to { a -> a.comments.createWithMentions(1, "<div>hi</div>", listOf(1L)) },
            "recordings.summarize (comment)" to { a -> a.recordings.summarize(RecordingRef(1, 5, recordingType = "Comment")) },
            "recordings.summarize (Campfire discovery)" to { a ->
                a.recordings.summarize(RecordingRef(1, 5, eventType = "chat.line.created"))
            },
        )
        for ((name, call) in composites) {
            val boom = AppError("offline in $name")
            val thrown = assertFailsWith<AppError>(name) { call(client(Scripted { _, _ -> throw boom }).forAccount("12345")) }
            assertSame(boom, thrown, name)
        }
    }

    /**
     * Two concurrent Campfire summaries in one bucket under an app executor:
     * each discovers through an index of its own (the executor may route each
     * call to another identity, SPEC Appendix F), so neither waits on the
     * other's load, and both get the executor's own instance.
     */
    @Test
    fun concurrentCampfireSummariesBothSurfaceTheExecutorsInstance() = runTest {
        val boom = AppError("offline during discovery")
        val started = CompletableDeferred<Unit>()
        val gate = CompletableDeferred<Unit>()
        var executes = 0
        val ex = RequestExecutor { _ ->
            executes++
            started.complete(Unit)
            gate.await()
            throw boom
        }
        val account = client(ex).forAccount("12345")
        // runCatching inside each: the test's own await would copy too.
        val loader = async { runCatching { account.recordings.summarize(RecordingRef(1, 5, eventType = "chat.line.created")) } }
        started.await()
        val waiter = async { runCatching { account.recordings.summarize(RecordingRef(1, 6, eventType = "chat.line.created")) } }
        repeat(10) { yield() }
        assertEquals(2, executes, "under an app executor the second summary does not wait on the first one's discovery load")
        gate.complete(Unit)
        assertSame(boom, loader.await().exceptionOrNull(), "the loading caller")
        assertSame(boom, waiter.await().exceptionOrNull(), "the waiting caller")
        assertEquals(2, executes)
    }

    @Test
    fun anEditsWriteFailingAfterItsReadPassesTheSameInstance() = runTest {
        val boom = AppError("offline on the write")
        val ex = Scripted { r, _ -> if (r.method == HttpMethod.Get) ok(todo) else throw boom }
        val thrown = assertFailsWith<AppError> {
            client(ex).forAccount("12345").todos.edit(100) { content = "x" }
        }
        assertSame(boom, thrown)
        assertEquals(listOf(HttpMethod.Get, HttpMethod.Put), ex.requests.map { it.method })
    }

    // -- The outcomes SPEC §13 defines still map --

    @Test
    fun theDefinedOutcomesStillMap() = runTest {
        val miss = ExecutorException.CacheMiss()
        val cm = assertFailsWith<BasecampException.CacheMiss> {
            client(Scripted { _, _ -> throw miss }).forAccount("12345").projects.list()
        }
        assertSame(miss, cm.cause)
        val timeout = ExecutorException.Timeout()
        val net = assertFailsWith<BasecampException.Network> {
            client(Scripted { _, _ -> throw timeout }).forAccount("12345").projects.list()
        }
        assertTrue(net.retryable)
        assertSame(timeout, net.cause)
    }

    @Test
    fun aDownloadHopOneAppErrorIsStillTheOpaqueNetworkError() = runTest {
        val ends = Ends()
        val thrown = assertFailsWith<BasecampException.Network> {
            client(Scripted { _, _ -> throw AppError("failed at ?sig=S1GNED") }, ends).forAccount("12345")
                .downloadURL("$base/12345/attachments/abc/download/report.pdf?sig=S1GNED")
        }
        assertEquals("Network error", thrown.message)
        assertNull(thrown.cause)
        assertSame(thrown, ends.requestErrors.single(), "onRequestEnd gets the projection the caller does")
    }

    @Test
    fun aWrappedDefaultExecutorStillSurfacesTheSdksNetworkErrorForATransportFailure() = runTest {
        // The default stack maps its own transport failures before it returns,
        // so a wrapper (a logger, say) sees, and passes on, the SDK's error.
        val inner = DefaultExecutor {
            accessToken("t")
            baseUrl = base
            enableRetry = false
            timeout = Duration.INFINITE
            engine = MockEngine { throw RuntimeException("connection reset") }
        }
        var seen: Throwable? = null
        val wrapper = RequestExecutor { r ->
            try {
                inner.execute(r)
            } catch (e: Exception) {
                seen = e
                throw e
            }
        }
        val thrown = assertFailsWith<BasecampException.Network> { client(wrapper).forAccount("12345").projects.list() }
        assertSame(seen, thrown, "the wrapper's verdict passes as itself")
        assertIs<RuntimeException>(thrown.cause)
        assertTrue(thrown.retryable)
        inner.close()
    }
}
