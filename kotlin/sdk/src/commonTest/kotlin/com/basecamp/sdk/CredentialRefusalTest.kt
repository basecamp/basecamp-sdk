package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.*
import io.ktor.client.request.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * A credential Ktor refuses as a header value must not reach the error. Ktor's
 * IllegalHeaderValueException keeps the whole value and quotes it in its
 * message, and the auth phase surfaces what the strategy threw as it was, so a
 * token or a strategy's cookie read with a stray control character reached the
 * caller, its stack trace and cause chain, and the hooks. The SDK refuses it
 * as an auth error that names no value, keeps no cause and sends nothing
 * (SPEC §12, "The secrets are a closed set").
 */
class CredentialRefusalTest {
    private val secret = "SECRETVALUE"
    private val message = "auth strategy set a header that is not a valid header value"

    private class EndSpy : BasecampHooks {
        val errors = mutableListOf<Throwable?>()
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { errors += result.error }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { errors += result.error }
    }

    private fun renderings(e: Throwable?): String = buildString {
        var current = e
        var depth = 0
        while (current != null && depth < 8) {
            append(current.message).append('\n').append(current.toString()).append('\n')
            append(current.stackTraceToString()).append('\n')
            append((current as? BasecampException)?.hint ?: "").append('\n')
            current = current.cause
            depth++
        }
    }

    private fun assertRefused(e: Throwable, context: String) {
        val auth = e as? BasecampException.Auth ?: throw AssertionError("$context: expected an auth error, got $e")
        assertEquals(message, auth.message, context)
        assertNull(auth.httpStatus, "$context: nothing was sent, so there is no status to report")
        assertNull(auth.cause, "$context: the refusal keeps no cause")
        assertFalse(renderings(auth).contains(secret), "$context: the credential leaked")
    }

    private fun strategies(): List<Pair<String, BasecampClientBuilder.() -> Unit>> = listOf(
        "bearer LF" to { accessToken("x\n$secret") },
        "bearer NUL" to { accessToken("x\u0000$secret") },
        "bearer SOH" to { accessToken("x\u0001$secret") },
        "cookie CRLF" to { auth { request -> request.header(HttpHeaders.Cookie, "session=x\r\n$secret") } },
    )

    @Test
    fun aCredentialKtorRefusesIsRefusedWithoutItsValue() = runTest {
        for ((name, configure) in strategies()) {
            var sent = 0
            val spy = EndSpy()
            val client = testBasecampClient {
                configure()
                baseUrl = "http://localhost:3000"
                hooks = spy
                engine = MockEngine { sent++; respond("[]", HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json")) }
            }
            val account = client.forAccount("12345")

            assertRefused(assertFailsWith<Throwable>(name) { account.projects.list() }, name)
            spy.errors.forEach { assertFalse(renderings(it).contains(secret), "$name: a hook saw the credential") }
            assertRefused(
                assertFailsWith<Throwable>(name) { account.downloadURL("http://localhost:3000/12345/blobs/abc/download/f.pdf") },
                "$name: download",
            )
            assertEquals(0, sent, "$name: nothing was sent")
            client.close()
        }
    }

    // Only Ktor's refusal of a header value becomes the auth error: what a
    // strategy or its token provider throws on its own goes on as it was.
    @Test
    fun aProvidersOwnFailureIsNotTakenForARefusedHeader() = runTest {
        val client = testBasecampClient {
            accessToken { throw IllegalArgumentException("provider failed") }
            baseUrl = "http://localhost:3000"
            enableRetry = false
            engine = MockEngine { respond("[]", HttpStatusCode.OK) }
        }

        val e = assertFailsWith<Throwable> { client.forAccount("12345").projects.list() }
        assertFalse(e is BasecampException.Auth, "a provider's failure is not a refused header: $e")
        assertEquals("provider failed", e.message)
        client.close()
    }

    // A provider whose own request Ktor refused is not taken for a refused
    // credential either: only BearerAuth's header write is judged.
    @Test
    fun aProvidersOwnKtorRefusalIsNotTakenForARefusedHeader() = runTest {
        val client = testBasecampClient {
            accessToken { throw IllegalHeaderValueException("provider's own", 0) }
            baseUrl = "http://localhost:3000"
            enableRetry = false
            engine = MockEngine { respond("[]", HttpStatusCode.OK) }
        }

        val e = assertFailsWith<Throwable> { client.forAccount("12345").projects.list() }
        assertTrue(e is IllegalHeaderValueException, "the provider's own failure goes on as it was: $e")
        client.close()
    }
}
