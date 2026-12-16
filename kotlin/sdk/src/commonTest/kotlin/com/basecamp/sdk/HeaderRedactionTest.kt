package com.basecamp.sdk

import io.ktor.http.Headers
import io.ktor.http.headersOf
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** SPEC.md §9, Sensitive Header Redaction: parity with Go, TypeScript and Ruby. */
class HeaderRedactionTest {

    private val token = "Bearer canary-7f3a9c"

    @Test
    fun redactsEachSensitiveHeaderInAnyCase() {
        val headers = headersOf(
            "authorization" to listOf(token),
            "COOKIE" to listOf("session=canary-cookie"),
            "Set-Cookie" to listOf("a=canary-1", "b=canary-2"),
            "x-Csrf-Token" to listOf("canary-csrf"),
            "Content-Type" to listOf("application/json"),
            "X-Request-Id" to listOf("abc", "def"),
        )

        val redacted = redactHeaders(headers)

        assertEquals(listOf("[REDACTED]"), redacted.getAll("Authorization"))
        assertEquals(listOf("[REDACTED]"), redacted.getAll("Cookie"))
        assertEquals(listOf("[REDACTED]", "[REDACTED]"), redacted.getAll("set-cookie"))
        assertEquals(listOf("[REDACTED]"), redacted.getAll("X-CSRF-Token"))
        assertEquals(listOf("application/json"), redacted.getAll("Content-Type"))
        assertEquals(listOf("abc", "def"), redacted.getAll("X-Request-Id"))
        assertEquals(headers.names(), redacted.names())
        assertFalse("canary" in redacted.toString())
        assertFalse("canary" in redacted.entries().toString())
    }

    @Test
    fun leavesTheInputHeadersUnchanged() {
        val headers = headersOf("Authorization", token)

        redactHeaders(headers)

        assertEquals(token, headers["Authorization"])
    }

    @Test
    fun copiesAValueTheTransportWouldRefuseWithoutJudgingIt() {
        // Not the helper's call to judge a value: it must not throw, and the
        // credential beside it must still come out redacted.
        val headers = headersOf(
            "Authorization" to listOf("Bearer canary\r\nX: y"),
            "X-Odd" to listOf("a\u0001b"),
        )

        val redacted = redactHeaders(headers)

        assertEquals("[REDACTED]", redacted["Authorization"])
        assertEquals("a\u0001b", redacted["X-Odd"])
    }

    @Test
    fun redactsAMapKeepingKeyCasingAndOrder() {
        val headers = linkedMapOf(
            "X-First" to "1",
            "AUTHORIZATION" to token,
            "cookie" to "session=canary-cookie",
            "Set-Cookie" to "a=canary-1",
            "X-CSRF-TOKEN" to "canary-csrf",
            "Accept" to "application/json",
        )

        val redacted = redactHeaders(headers)

        assertEquals(
            listOf(
                "X-First" to "1",
                "AUTHORIZATION" to "[REDACTED]",
                "cookie" to "[REDACTED]",
                "Set-Cookie" to "[REDACTED]",
                "X-CSRF-TOKEN" to "[REDACTED]",
                "Accept" to "application/json",
            ),
            redacted.toList(),
        )
        assertEquals(token, headers["AUTHORIZATION"])
    }

    @Test
    fun leavesHeadersWithNothingSensitiveAsTheyWere() {
        assertEquals(Headers.Empty.entries(), redactHeaders(Headers.Empty).entries())
        assertEquals(mapOf("Accept" to "*/*"), redactHeaders(mapOf("Accept" to "*/*")))
    }
}
