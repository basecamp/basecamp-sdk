package com.basecamp.sdk.conformance

import kotlin.test.Test
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/** requestQueryParam's failing branches, which no committed fixture can reach. */
class QueryParamTest {
    @Test
    fun `a string compares the first value`() {
        assertNull(queryParamFailure("q", listOf("hello"), "hello"))
        assertNotNull(queryParamFailure("q", listOf("hello"), "bye"))
        assertNull(queryParamFailure("ids[]", listOf("1", "2"), "1"))
    }

    @Test
    fun `a list compares every value in order`() {
        assertNull(queryParamFailure("ids[]", listOf("1", "2"), listOf("1", "2")))
        assertNotNull(queryParamFailure("ids[]", listOf("1", "2"), listOf("2", "1")))
        assertNotNull(queryParamFailure("ids[]", listOf("1", "2"), listOf("1")))
    }

    @Test
    fun `a present but empty parameter is present`() {
        assertNull(queryParamFailure("blank", listOf(""), ""))
    }

    @Test
    fun `a missing parameter fails`() {
        assertNotNull(queryParamFailure("absent", emptyList(), ""))
        assertNotNull(queryParamFailure("absent", emptyList(), emptyList<String>()))
    }
}
