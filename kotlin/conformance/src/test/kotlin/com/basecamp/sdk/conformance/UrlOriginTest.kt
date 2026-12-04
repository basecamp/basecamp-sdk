package com.basecamp.sdk.conformance

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/**
 * The urlOrigin "rejected" contract, including the page-read arm (SPEC §8
 * "Single-Page Reads", step 5): a sibling that returns the cross-origin next
 * link as its continuation makes exactly one request, so only the raised
 * check can tell it from one that refused the link.
 */
class UrlOriginTest {
    private val pageReadTags = listOf("pagination", "page-read", "security", "cross-origin")
    private val walkTags = listOf("security", "ssrf", "cross-origin", "pagination")

    @Test
    fun `a page read without an error fails`() {
        assertEquals(
            "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error",
            urlOriginFailure(pageReadTags, "rejected", 1, raised = false),
        )
    }

    @Test
    fun `a page read with an error passes`() {
        assertNull(urlOriginFailure(pageReadTags, "rejected", 1, raised = true))
    }

    @Test
    fun `a walk without an error still passes`() {
        assertNull(urlOriginFailure(walkTags, "rejected", 1, raised = false))
    }

    @Test
    fun `following the link fails either way`() {
        for (tags in listOf(walkTags, pageReadTags)) {
            assertEquals(
                "Expected cross-origin URL rejection (1 request), but 2 requests were made",
                urlOriginFailure(tags, "rejected", 2, raised = true),
            )
        }
    }
}
