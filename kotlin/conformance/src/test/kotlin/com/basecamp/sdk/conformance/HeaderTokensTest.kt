package com.basecamp.sdk.conformance

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/**
 * The `{{httpdate+Ns}}` header token (SPEC §19, conformance/schema.json).
 *
 * A static fixture has no clock, so the positive half of SPEC §6's HTTP-date
 * branch was unpinnable until this token (#780). These cases pin the resolver's
 * arithmetic against a frozen instant so the fixture's one-sided timing floor
 * rests on a deterministic contract.
 */
class HeaderTokensTest {
    /** A quarter-second into 10:18:14 UTC, so floor and round-up differ. */
    private val nowMs = 1_623_233_894_250L
    private val foreignOrigin = "http://127.0.0.1:9"

    @Test
    fun `plain values pass through`() {
        for (value in listOf("", "2", "Wed, 09 Jun 2021 10:18:14 GMT", "application/json", "{not a token}")) {
            assertEquals(value, resolveHeaderValue(value, nowMs, foreignOrigin))
        }
    }

    @Test
    fun `httpdate resolves to the whole second past N`() {
        assertEquals("Wed, 09 Jun 2021 10:18:17 GMT", resolveHeaderValue("{{httpdate+2s}}", nowMs, foreignOrigin))
        assertEquals("Wed, 09 Jun 2021 10:18:15 GMT", resolveHeaderValue("{{httpdate+0s}}", nowMs, foreignOrigin))
        assertEquals("Wed, 09 Jun 2021 10:18:25 GMT", resolveHeaderValue("{{httpdate+10s}}", nowMs, foreignOrigin))
    }

    @Test
    fun `unknown tokens are errors not literals`() {
        for (value in listOf("{{httpdate}}", "{{httpdate+2}}", "{{httpdate-2s}}", "{{now}}", "{{}}", "{{httpdate+1000000000s}}")) {
            val error = assertFailsWith<IllegalArgumentException> { resolveHeaderValue(value, nowMs, foreignOrigin) }
            assertContains(error.message ?: "", value)
        }
    }

    /**
     * Served literally, a typo'd foreign origin in a Link resolves as a
     * same-origin path, and a foreignRequestCount case passes without ever
     * naming the foreign origin.
     */
    @Test
    fun `unknown tokens embedded in a value are errors`() {
        for (value in listOf(
            "<{{foreignOrign}}/projects.json?page=3>; rel=\"next\"",
            "<{{foreignOrigin}/projects.json?page=3>; rel=\"next\"",
            "{{httpdate+2s}",
            "{{foreignOrigin}}/a/{{now}}",
            "x {{httpdate+2s}}",
            "{{httpdate+2s}} x",
            "</projects.json?page=3>; rel=\"next\" {{}}",
        )) {
            val error = assertFailsWith<IllegalArgumentException> { resolveHeaderValue(value, nowMs, foreignOrigin) }
            assertContains(error.message ?: "", "unrecognised header token")
        }
    }

    @Test
    fun `foreignOrigin is substituted inside a value`() {
        assertEquals(
            "<http://127.0.0.1:9/projects.json?page=3>; rel=\"next\"",
            resolveHeaderValue("<{{foreignOrigin}}/projects.json?page=3>; rel=\"next\"", nowMs, foreignOrigin),
        )
    }

    @Test
    fun `foreignOrigin is substituted as a whole value`() {
        assertEquals("http://127.0.0.1:9", resolveHeaderValue("{{foreignOrigin}}", nowMs, foreignOrigin))
        assertEquals("http://127.0.0.1:9/a http://127.0.0.1:9/b", resolveHeaderValue("{{foreignOrigin}}/a {{foreignOrigin}}/b", nowMs, foreignOrigin))
    }

    @Test
    fun `the unknown-token error names both tokens`() {
        val error = assertFailsWith<IllegalArgumentException> { resolveHeaderValue("{{now}}", nowMs, foreignOrigin) }
        assertContains(error.message ?: "", "{{httpdate+Ns}} and {{foreignOrigin}}")
    }

    // Checked before dispatch: raised while serving, the resolver's error would
    // reach the SDK as a transport error and satisfy an errorRaised case.
    @Test
    fun `a case's unresolved header token is found before dispatch`() {
        val typo = """<{{foreignOrign}}/projects.json?page=2>; rel="next""""
        val found = unresolvedHeaderToken(listOf(mapOf("Link" to "</projects.json?page=2>; rel=\"next\""), mapOf("Link" to typo)))
        assertContains(found ?: "", "mockResponses[1].headers.Link")
        assertEquals(null, unresolvedHeaderToken(listOf(mapOf("Link" to "<{{foreignOrigin}}/a>"), mapOf("Retry-After" to "{{httpdate+2s}}"))))
    }
}
