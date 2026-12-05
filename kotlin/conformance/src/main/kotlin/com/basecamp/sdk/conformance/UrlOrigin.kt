package com.basecamp.sdk.conformance

/**
 * Validates one `urlOrigin` assertion, returning `null` when it holds and a
 * failure message otherwise.
 *
 * "rejected" has always meant the cross-origin next link was not followed: at
 * most one request. A page read (a case tagged "page-read") must also RAISE
 * when the next link is off the request's origin (SPEC §8 "Single-Page
 * Reads", step 5), because a sibling that hands the foreign link back as its
 * continuation also makes exactly one request — the count alone cannot tell
 * it from a correct one. So a page-read case additionally requires that the
 * operation raised (any error). Walk cases keep the count-only contract.
 *
 * Split out of the runner so the failing branch is unit-testable: every
 * committed page-read fixture is one the SDK does refuse, so a handler that
 * skipped the check would stay green.
 *
 * Both messages are pinned verbatim across the seven runners.
 */
fun urlOriginFailure(tags: List<String>, expected: String?, requestCount: Int, raised: Boolean): String? {
    if (expected != "rejected") return null
    if (requestCount > 1) {
        return "Expected cross-origin URL rejection (1 request), but $requestCount requests were made"
    }
    if ("page-read" in tags && !raised) {
        return "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error"
    }
    return null
}
