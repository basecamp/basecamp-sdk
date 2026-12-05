package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.http.HttpHeaders
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * onOperationStart and onOperationEnd fire exactly once per call, on the
 * default stack and on an app executor, whether the call succeeds, answers an
 * HTTP error, fails in transport, or is cancelled; and so do
 * onRequestStart and onRequestEnd for the call's one request.
 */
class OperationHookCountTest {

    private val project = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
        """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/1.json","app_url":"https://x/1"}"""

    private class Counting : BasecampHooks {
        var starts = 0
        var ends = 0
        var requestStarts = 0
        var requestEnds = 0
        override fun onOperationStart(info: OperationInfo) { starts++ }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { ends++ }
        override fun onRequestStart(info: RequestInfo) { requestStarts++ }
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { requestEnds++ }
    }

    private enum class Outcome { Success, HttpError, Transport, Cancelled }

    /** What one call answers with, before it reaches the response. */
    private suspend fun answer(outcome: Outcome, started: CompletableDeferred<Unit>, single: Boolean): Pair<Int, String> {
        started.complete(Unit)
        return when (outcome) {
            Outcome.Success -> 200 to (if (single) project else "[$project]")
            Outcome.HttpError -> 404 to """{"error":"not found"}"""
            Outcome.Transport -> throw IllegalStateException("connection reset")
            Outcome.Cancelled -> awaitCancellation()
        }
    }

    private fun defaultStack(hooks: BasecampHooks, outcome: Outcome, started: CompletableDeferred<Unit>, single: Boolean) =
        testBasecampClient {
            accessToken("t")
            enableRetry = false
            this.hooks = hooks
            engine = MockEngine { _ ->
                val (status, body) = answer(outcome, started, single)
                respond(body, HttpStatusCode.fromValue(status), headersOf(HttpHeaders.ContentType, "application/json"))
            }
        }

    private fun onExecutor(hooks: BasecampHooks, outcome: Outcome, started: CompletableDeferred<Unit>, single: Boolean) =
        testBasecampClient {
            this.hooks = hooks
            executor = RequestExecutor { _ ->
                val (status, body) = answer(outcome, started, single)
                ExecutorResponse(status, headersOf(HttpHeaders.ContentType, "application/json"), body.encodeToByteArray())
            }
        }

    private fun check(build: (BasecampHooks, Outcome, CompletableDeferred<Unit>, Boolean) -> BasecampClient) = runTest {
        for (single in listOf(true, false)) {
            for (outcome in Outcome.entries) {
                val hooks = Counting()
                val started = CompletableDeferred<Unit>()
                val client = build(hooks, outcome, started, single)
                val account = client.forAccount("12345")
                val job = launch {
                    try {
                        if (single) account.projects.get(1L) else account.projects.list()
                    } catch (_: BasecampException) {
                        // The HTTP error and the transport error end the call.
                    } catch (_: IllegalStateException) {
                        // An executor's own transport failure, should one pass through.
                    }
                }
                if (outcome == Outcome.Cancelled) {
                    started.await()
                    job.cancel()
                }
                job.join()
                client.close()
                val call = (if (single) "get" else "list") + " / $outcome"
                assertEquals(1, hooks.starts, "$call: onOperationStart")
                assertEquals(1, hooks.ends, "$call: onOperationEnd")
                assertEquals(1, hooks.requestStarts, "$call: onRequestStart")
                assertEquals(1, hooks.requestEnds, "$call: onRequestEnd")
            }
        }
    }

    @Test
    fun aCancelledDownloadEndsItsRequest() = runTest {
        for (onExecutor in listOf(false, true)) {
            val hooks = Counting()
            val started = CompletableDeferred<Unit>()
            val client = if (onExecutor) {
                onExecutor(hooks, Outcome.Cancelled, started, true)
            } else {
                defaultStack(hooks, Outcome.Cancelled, started, true)
            }
            val job = launch {
                client.forAccount("12345").downloadURL("https://3.basecampapi.com/12345/attachments/a/download/f.pdf")
            }
            started.await()
            job.cancel()
            job.join()
            client.close()
            assertEquals(1, hooks.requestStarts, "executor=$onExecutor: onRequestStart")
            assertEquals(1, hooks.requestEnds, "executor=$onExecutor: onRequestEnd")
        }
    }

    @Test
    fun onTheDefaultStackEachHookFiresOncePerCall() = check(::defaultStack)

    @Test
    fun onAnAppExecutorEachHookFiresOncePerCall() = check(::onExecutor)
}
