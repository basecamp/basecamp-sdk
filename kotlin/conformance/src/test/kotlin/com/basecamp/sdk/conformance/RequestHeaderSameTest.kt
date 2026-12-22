package com.basecamp.sdk.conformance

import kotlin.test.Test
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class RequestHeaderSameTest {
    private val runs = listOf(listOf("\"a\""), listOf("\"b\""), listOf("\"b\""), emptyList(), listOf("\"c\"", "\"c\""))

    @Test
    fun equalValuesHoldWhenExpectedSame() {
        assertNull(checkRequestHeaderSame(runs, "Idempotency-Key", 1, 2, expected = true))
    }

    @Test
    fun equalValuesFailWhenExpectedDifferent() {
        val failure = checkRequestHeaderSame(runs, "Idempotency-Key", 1, 2, expected = false)
        assertNotNull(failure)
        assertTrue("both were" in failure, failure)
    }

    @Test
    fun differentValuesHoldWhenExpectedDifferent() {
        assertNull(checkRequestHeaderSame(runs, "Idempotency-Key", 0, 1, expected = false))
    }

    @Test
    fun differentValuesFailWhenExpectedSame() {
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", 0, 1, expected = true))
    }

    @Test
    fun aMissingHeaderFailsEitherWay() {
        // Two absent headers are not "the same value": absence proves nothing minted.
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", 3, 1, expected = false))
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", 1, 3, expected = true))
    }

    @Test
    fun aRepeatedHeaderFails() {
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", 4, 4, expected = true))
    }

    @Test
    fun negativeIndexesCountFromTheEnd() {
        assertNull(checkRequestHeaderSame(runs.take(3), "Idempotency-Key", -1, -2, expected = true))
    }

    @Test
    fun anIndexPastTheRunFails() {
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", 0, 9, expected = false))
    }

    @Test
    fun anOmittedIndexIsRequestZero() {
        // The schema makes `index` optional with a default of 0, as every other runner reads it.
        assertNull(checkRequestHeaderSame(runs, "Idempotency-Key", null, 1, expected = false))
        assertNotNull(checkRequestHeaderSame(runs, "Idempotency-Key", null, 1, expected = true))
    }
}
