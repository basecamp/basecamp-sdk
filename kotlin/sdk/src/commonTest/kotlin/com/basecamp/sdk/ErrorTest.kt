package com.basecamp.sdk

import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ErrorTest {

    @Test
    fun authErrorHasCorrectExitCode() {
        val e = BasecampException.Auth()
        assertEquals(3, e.exitCode)
        assertEquals("auth_required", e.code)
        assertEquals(401, e.httpStatus)
        assertFalse(e.retryable)
    }

    @Test
    fun forbiddenErrorHasCorrectExitCode() {
        val e = BasecampException.Forbidden()
        assertEquals(4, e.exitCode)
        assertEquals("forbidden", e.code)
        assertEquals(403, e.httpStatus)
    }

    @Test
    fun notFoundErrorHasCorrectExitCode() {
        val e = BasecampException.NotFound("Todo 123 not found")
        assertEquals(2, e.exitCode)
        assertEquals("not_found", e.code)
        assertEquals(404, e.httpStatus)
    }

    @Test
    fun rateLimitErrorIsRetryable() {
        val e = BasecampException.RateLimit(retryAfterSeconds = 30)
        assertEquals(5, e.exitCode)
        assertTrue(e.retryable)
        assertEquals(429, e.httpStatus)
        assertEquals(30, e.retryAfterSeconds)
    }

    @Test
    fun networkErrorIsRetryable() {
        val cause = RuntimeException("Connection refused")
        val e = BasecampException.Network(cause = cause)
        assertEquals(6, e.exitCode)
        assertTrue(e.retryable)
        assertNull(e.httpStatus)
        assertEquals(cause, e.cause)
    }

    @Test
    fun apiErrorRetryableFor5xx() {
        val e500 = BasecampException.Api("Server error", 500)
        assertTrue(e500.retryable)
        assertEquals(7, e500.exitCode)

        val e503 = BasecampException.Api("Service unavailable", 503)
        assertTrue(e503.retryable)

        val e400 = BasecampException.Api("Bad request", 400, retryable = false)
        assertFalse(e400.retryable)
    }

    @Test
    fun validationErrorExitCode() {
        val e = BasecampException.Validation("Name is required")
        assertEquals(9, e.exitCode)
        assertEquals("validation", e.code)
    }

    @Test
    fun ambiguousErrorExitCode() {
        val e = BasecampException.Ambiguous("project", listOf("Project A", "Project B"))
        assertEquals(8, e.exitCode)
        assertEquals("ambiguous", e.code)
        assertEquals("Ambiguous project", e.message)
        assertEquals("Did you mean: Project A, Project B", e.hint)
    }

    @Test
    fun usageErrorExitCode() {
        val e = BasecampException.Usage("Invalid argument")
        assertEquals(1, e.exitCode)
        assertEquals("usage", e.code)
    }

    @Test
    fun fromHttpStatusMaps401ToAuth() {
        val e = BasecampException.fromHttpStatus(401, "Unauthorized")
        assertIs<BasecampException.Auth>(e)
    }

    @Test
    fun fromHttpStatusMaps403ToForbidden() {
        val e = BasecampException.fromHttpStatus(403, "Forbidden")
        assertIs<BasecampException.Forbidden>(e)
    }

    @Test
    fun fromHttpStatusMaps404ToNotFound() {
        val e = BasecampException.fromHttpStatus(404, "Not found")
        assertIs<BasecampException.NotFound>(e)
    }

    @Test
    fun fromHttpStatusMaps429ToRateLimit() {
        val e = BasecampException.fromHttpStatus(429, "Too many requests", retryAfterSeconds = 10)
        assertIs<BasecampException.RateLimit>(e)
        assertEquals(10, e.retryAfterSeconds)
    }

    @Test
    fun fromHttpStatusMaps422ToValidation() {
        val e = BasecampException.fromHttpStatus(422, "Invalid data")
        assertIs<BasecampException.Validation>(e)
    }

    @Test
    fun validationFieldErrorsDefaultsToNull() {
        val e = BasecampException.Validation("Name is required")
        assertNull(e.fieldErrors)
    }

    @Test
    fun validationCarriesFieldErrors() {
        val fieldErrors = mapOf("color" to listOf("is not a valid color"))
        val e = BasecampException.Validation("color: is not a valid color", fieldErrors = fieldErrors)
        assertEquals(fieldErrors, e.fieldErrors)
    }

    @Test
    fun fromHttpStatusPassesFieldErrorsToValidation() {
        val fieldErrors = mapOf("color" to listOf("is not a valid color"))
        val e = BasecampException.fromHttpStatus(422, "color: is not a valid color", fieldErrors = fieldErrors)
        assertIs<BasecampException.Validation>(e)
        assertEquals(fieldErrors, e.fieldErrors)
    }

    @Test
    fun flattenFieldErrorsSortsFieldsAndJoinsMessages() {
        val flat = BasecampException.flattenFieldErrors(
            mapOf(
                "name" to listOf("can't be blank", "is too short"),
                "color" to listOf("is not a valid color"),
            )
        )
        assertEquals("color: is not a valid color, name: can't be blank; is too short", flat)
    }

    @Test
    fun fromHttpStatusMaps500ToApi() {
        val e = BasecampException.fromHttpStatus(500, "Internal Server Error")
        assertIs<BasecampException.Api>(e)
        assertTrue(e.retryable)
    }

    // SPEC §6 step 5: an empty or unparsable body falls back to the fixed
    // code-bearing phrase — never the wire reason phrase, which does not exist
    // under HTTP/2 and is blank for an unregistered code like 599.
    @Test
    fun errorBodyFallbackIsFixedCodeBearingPhrase() {
        val e = exceptionFromErrorBody(
            status = 599, bodyText = null, requestId = null, retryAfter = null, json = Json,
        )
        assertIs<BasecampException.Api>(e)
        assertEquals("Request failed (HTTP 599)", e.message)
    }

    @Test
    fun errorBodyUnparsableFallsBackToFixedPhrase() {
        val e = exceptionFromErrorBody(
            status = 418, bodyText = "not json", requestId = null, retryAfter = null, json = Json,
        )
        assertEquals("Request failed (HTTP 418)", e.message)
    }

    @Test
    fun truncateMessageTruncatesLongMessages() {
        val longMessage = "x".repeat(1000)
        val truncated = BasecampException.truncateMessage(longMessage)
        assertEquals(500, truncated.length)
        assertTrue(truncated.endsWith("..."))
    }

    @Test
    fun truncateMessagePreservesShortMessages() {
        val short = "Short message"
        assertEquals(short, BasecampException.truncateMessage(short))
    }

    @Test
    fun theCompositesReasonIsNotItsCanonicalCode() {
        // SPEC §6's code table is a closed taxonomy, and none of the composite's
        // own verdicts is a member of it. `reason` carries the identity, `code`
        // the coarse classification derived from it — the shape DeviceFlow and
        // DiscoverySelection already use here. Putting the token in `code` would
        // hand every caller switching on `code` a value the taxonomy does not
        // contain, give `exitCode` a valid but wrong answer (see below), and
        // let a fixture asserting a canonical `errorCode` be satisfied by a
        // semantic one.
        // (reason, derived code, exit code). The exit code is spelled out
        // rather than asserted positive: the bug this guards had every one of
        // these falling through `exitCodeFor`'s `else` to EXIT_API — 7, the
        // exit code of a server error — so `exitCode > 0` would have passed
        // against it and proved nothing.
        val derivations = listOf(
            Triple(BasecampException.RECORDING_NO_TYPE, BasecampException.CODE_USAGE, 1),
            Triple(BasecampException.RECORDING_UNKNOWN_TYPE, BasecampException.CODE_USAGE, 1),
            Triple(BasecampException.RECORDING_BUCKET_MISMATCH, BasecampException.CODE_USAGE, 1),
            Triple(BasecampException.CAMPFIRE_DISCOVERY_INCOMPLETE, BasecampException.CODE_USAGE, 1),
            Triple(BasecampException.RECORDING_UNRESOLVED, BasecampException.CODE_NOT_FOUND, 2),
        )
        // Guards a row lost from THIS list to an editing slip. It cannot see a
        // sixth reason added in production — nothing enumerates the tokens at
        // runtime — which is why the fallback is pinned separately below.
        assertEquals(5, derivations.size, "the rows this test claims to cover")
        val canonical = setOf(
            BasecampException.CODE_USAGE, BasecampException.CODE_NOT_FOUND,
            BasecampException.CODE_AUTH, BasecampException.CODE_FORBIDDEN,
            BasecampException.CODE_RATE_LIMIT, BasecampException.CODE_VALIDATION,
            BasecampException.CODE_API, BasecampException.CODE_NETWORK,
            BasecampException.CODE_AMBIGUOUS, BasecampException.CODE_LIMIT_EXCEEDED,
        )
        for ((reason, expectedCode, expectedExit) in derivations) {
            val e = BasecampException.RecordingSummaryFailure(reason, "failed")
            assertEquals(reason, e.reason, "the identity stays in reason")
            assertEquals(expectedCode, e.code, "the derived code for $reason")
            assertTrue(e.code in canonical, "$reason derives a code inside SPEC §6's table")
            assertNotEquals(e.reason, e.code, "$reason must not BE its own code")
            assertEquals(expectedExit, e.exitCode, "the exit code for $reason")
            // Non-retryable, every one of them. For
            // `campfire_discovery_incomplete` this is half of what card 40
            // settled — the code says what the failure MEANS, `retryable` says
            // whether to try again, and the ports that had to change their code
            // to `usage` keep the non-retryable answer they already had.
            assertFalse(e.retryable, "no composite verdict is retryable ($reason)")
        }
        // A reason with no row still lands inside the taxonomy, and on `usage`
        // rather than reaching `exitCodeFor`'s `else`: a verdict added later
        // must not carry the exit code of a server fault.
        val unmapped = BasecampException.RecordingSummaryFailure("a_reason_added_later", "failed")
        assertEquals(BasecampException.CODE_USAGE, unmapped.code)
        assertEquals(1, unmapped.exitCode)
        // `reason != code` above is a real check rather than a theorem, and this
        // is the input that shows it. There is no name matching in the
        // derivation — `RecordingSummaryFailure("not_found", …)` reports
        // `usage`, not `not_found` — so exactly ONE reason coincides with its
        // own code, and it does so because `usage` IS the fallback the `else`
        // arm returns. Without a row where the two sides can meet, an
        // `assertNotEquals` between a value and a function of that value reads
        // as something the derivation guarantees, and a reader cannot tell a
        // guard from a tautology.
        val collides = BasecampException.RecordingSummaryFailure(BasecampException.CODE_USAGE, "failed")
        assertEquals(collides.reason, collides.code)
        // recording_unresolved and a read's own 404 share a coarse code on
        // purpose — both mean "not found" — and stay distinguishable by reason.
        val unresolved = BasecampException.RecordingSummaryFailure(
            BasecampException.RECORDING_UNRESOLVED,
            "found under no visible campfire",
        )
        assertEquals(BasecampException.NotFound().code, unresolved.code)
        assertEquals(BasecampException.RECORDING_UNRESOLVED, unresolved.reason)
    }

    @Test
    fun exhaustiveWhenMatching() {
        val errors: List<BasecampException> = listOf(
            BasecampException.Auth(),
            BasecampException.Forbidden(),
            BasecampException.NotFound(),
            BasecampException.RateLimit(),
            BasecampException.Network(),
            BasecampException.Api("error", 500),
            BasecampException.Ambiguous("project"),
            BasecampException.Validation("invalid"),
            BasecampException.LimitExceeded(),
            BasecampException.Usage("bad arg"),
            BasecampException.CacheMiss(),
            BasecampException.RecordingSummaryFailure(
                BasecampException.RECORDING_UNRESOLVED,
                "chat line found under no visible campfire",
            ),
            BasecampException.FilingFailure(BasecampException.FILING_UNSETTLED, "filing 4 is still processing"),
            BasecampException.DiscoverySelection("ambiguous_issuers", "ambiguous"),
            BasecampException.DeviceFlow(BasecampException.DEVICE_ACCESS_DENIED),
        )

        for (e in errors) {
            // This ensures all branches compile (exhaustive when)
            val code = when (e) {
                is BasecampException.Auth -> "auth"
                is BasecampException.Forbidden -> "forbidden"
                is BasecampException.NotFound -> "not_found"
                is BasecampException.RateLimit -> "rate_limit"
                is BasecampException.Network -> "network"
                is BasecampException.Api -> "api"
                is BasecampException.ContentVersionConflict -> "api"
                is BasecampException.Ambiguous -> "ambiguous"
                is BasecampException.Validation -> "validation"
                is BasecampException.LimitExceeded -> "limit_exceeded"
                is BasecampException.Usage -> "usage"
                is BasecampException.CacheMiss -> "cache_miss"
                is BasecampException.RecordingSummaryFailure -> "recording_summary"
                is BasecampException.FilingFailure -> "filing"
                is BasecampException.DiscoverySelection -> "discovery_selection"
                is BasecampException.DeviceFlow -> "device_flow"
            }
            assertTrue(code.isNotEmpty())
        }
    }
}
