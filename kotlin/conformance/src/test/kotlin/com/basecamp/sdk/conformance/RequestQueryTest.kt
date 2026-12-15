package com.basecamp.sdk.conformance

import io.ktor.http.headersOf
import kotlinx.serialization.json.JsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * requestQueryAbsent and foreignRequestCount (SPEC §19, conformance/schema.json).
 * Every committed fixture that uses them is one a compliant SDK passes, so the
 * failing branches are pinned here or nowhere.
 */
class RequestQueryTest {
    private val queries = listOf("", "page=2", "status=active&page=")

    @Test
    fun `an absent parameter passes`() {
        assertNull(checkRequestQueryAbsent(queries, "page", 0))
        assertNull(checkRequestQueryAbsent(listOf("pages=1&xpage=2"), "page", 0))
    }

    @Test
    fun `a present parameter fails`() {
        assertNotNull(checkRequestQueryAbsent(queries, "page", 1))
    }

    @Test
    fun `an empty value is present`() {
        assertNotNull(checkRequestQueryAbsent(queries, "page", -1))
        assertNotNull(checkRequestQueryAbsent(listOf("page"), "page", 0))
    }

    @Test
    fun `a percent-encoded name is decoded`() {
        assertNotNull(checkRequestQueryAbsent(listOf("pa%67e=1"), "page", 0))
    }

    @Test
    fun `an index past the recorded requests fails`() {
        assertNotNull(checkRequestQueryAbsent(queries, "page", 3))
        assertNotNull(checkRequestQueryAbsent(queries, "page", -4))
        assertNotNull(checkRequestQueryAbsent(emptyList(), "page", 0))
    }

    @Test
    fun `exact foreign count`() {
        assertNull(checkForeignRequestCount(0, JsonPrimitive(0), 0.0))
        assertNotNull(checkForeignRequestCount(1, JsonPrimitive(0), 0.0))
        // expected wins over max when both are set
        assertNotNull(checkForeignRequestCount(1, JsonPrimitive(0), 5.0))
    }

    @Test
    fun `max foreign count`() {
        assertNull(checkForeignRequestCount(0, null, 1.0))
        assertNull(checkForeignRequestCount(1, null, 1.0))
        assertNotNull(checkForeignRequestCount(2, null, 1.0))
    }

    @Test
    fun `foreignRequestHeaderAbsent reads every foreign request case-insensitively`() {
        assertNull(checkForeignRequestHeaderAbsent(emptyList(), "Authorization"))
        val foreign = listOf(headersOf("Accept", "*/*"), headersOf("x-api-key", ""))
        assertNull(checkForeignRequestHeaderAbsent(foreign, "Authorization"))
        assertEquals(
            "Expected no request to the foreign origin to carry X-Api-Key, but foreign request 1 did",
            checkForeignRequestHeaderAbsent(foreign, "X-Api-Key"),
        )
    }

    @Test
    fun `a non-integer expected fails`() {
        assertNotNull(checkForeignRequestCount(0, JsonPrimitive("0"), 0.0))
        assertNotNull(checkForeignRequestCount(0, JsonPrimitive(0.5), 0.0))
    }

    @Test
    fun `the foreign origin is never the API origin`() {
        assertEquals("http://127.0.0.1:3001", foreignOriginFor("http://localhost:3000"))
        assertNotEquals(originOf("http://127.0.0.1:3001/x"), originOf(foreignOriginFor("http://127.0.0.1:3001/")))
    }
}
