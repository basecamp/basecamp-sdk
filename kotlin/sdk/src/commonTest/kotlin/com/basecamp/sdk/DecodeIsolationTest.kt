package com.basecamp.sdk

import com.basecamp.sdk.generated.eventFeed
import com.basecamp.sdk.generated.people
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.recordings
import com.basecamp.sdk.generated.reports
import com.basecamp.sdk.services.BaseService
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.SerializationException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * The response decoder is isolated from everything else the request primitives
 * do (#604).
 *
 * Each primitive in [BaseService] runs encode → URL build → auth → transport →
 * status check → decode inside one `try` whose terminal `catch` maps nothing.
 * That made a malformed 2xx body indistinguishable, to a caller catching
 * [BasecampException], from the auth strategy throwing or the socket dropping:
 * all three arrived raw. Only the decode call is wrapped now, so:
 *
 * - a body that does not decode is a SPEC §6 statusless, non-retryable
 *   `api_error` carrying the decoder's own exception as `cause`, and
 * - an auth-phase throw and a *request-body* encoding failure — which happens
 *   inside the same `try`, and throws the very same [SerializationException]
 *   type — still surface raw.
 *
 * The negative tests are what makes the isolation checkable. Wrapping the block
 * rather than the expression, or widening the mapped type past
 * [SerializationException], reintroduces the original conflation in a new shape
 * and is what they fail on.
 */
class DecodeIsolationTest {

    private val jsonHeaders = headersOf(HttpHeaders.ContentType, "application/json")

    private fun mockClient(handler: MockRequestHandler): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            engine = MockEngine(handler)
            enableRetry = false
        }

    // -- Positive: a malformed 2xx body is a statusless api_error --

    /**
     * `request`: the single-object primitive. `{}` decodes as a JSON object and
     * then fails on `Project`'s required members, so this is a decode failure
     * and nothing else — the transport returned 200.
     */
    @Test
    fun malformedBodyOnASingleGetIsAStatuslessApiError() = runTest {
        val client = mockClient { respond("{}", HttpStatusCode.OK, jsonHeaders) }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.get(1L)
        }

        assertNull(error.httpStatus, "the transport succeeded, so no status describes this")
        assertFalse(error.retryable, "re-requesting cannot repair a malformed body")
        assertIs<SerializationException>(
            error.cause,
            "the decoder's own exception must survive as the cause, got ${error.cause}",
        )
        assertTrue(
            error.message!!.contains("GetProject returned a body that does not decode"),
            "expected the operation to be named in the message, got: ${error.message}",
        )
        client.close()
    }

    /** `requestPaginated`: first page. */
    @Test
    fun malformedFirstPageIsAStatuslessApiError() = runTest {
        val client = mockClient { respond("[{}]", HttpStatusCode.OK, jsonHeaders) }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.list()
        }

        assertNull(error.httpStatus)
        assertFalse(error.retryable)
        assertIs<SerializationException>(error.cause)
        assertTrue(
            error.message!!.contains("ListProjects returned a body that does not decode"),
            "got: ${error.message}",
        )
        client.close()
    }

    /**
     * `requestPaginated`: the follow loop. A second page decoded outside the
     * wrap would leak raw, so the loop site needs its own isolation — the first
     * page here is well-formed.
     */
    @Test
    fun malformedSecondPageIsAStatuslessApiError() = runTest {
        var page = 0
        val client = mockClient {
            page += 1
            if (page == 1) {
                respond(
                    "[]",
                    HttpStatusCode.OK,
                    headersOf(
                        HttpHeaders.ContentType to listOf("application/json"),
                        HttpHeaders.Link to listOf(
                            "<http://localhost:3000/12345/projects.json?page=2>; rel=\"next\""
                        ),
                    ),
                )
            } else {
                respond("[{}]", HttpStatusCode.OK, jsonHeaders)
            }
        }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.list()
        }

        assertEquals(2, page, "the second page must actually have been fetched")
        assertNull(error.httpStatus)
        assertFalse(error.retryable)
        assertIs<SerializationException>(error.cause)
        client.close()
    }

    /**
     * A *numeric* refusal.
     *
     * `Person.id` decodes through `FlexibleLongSerializer`, and a fractional or
     * out-of-range unquoted literal is a decode failure there. Nearly every
     * response carries a Person, so this is an ordinary operation's ordinary
     * failure, not an exotic one, and before #604 it escaped the SDK entirely:
     * the path read the literal through `JsonPrimitive.long`, whose
     * [NumberFormatException] is not a type anything downstream recognizes.
     *
     * What this pins is that exactly ONE exception type crosses the mapping
     * boundary, because the composites and the conformance runner both read
     * `cause` to tell a decoder rejection from a real API failure, and a second
     * cause type is a second thing each of them would have to learn.
     *
     * It no longer pins a [NumberFormatException] beneath that type. The
     * serializer used to catch one and re-throw, so the numeric original really
     * was underneath; the number path now runs Go's own scan, which returns a
     * verdict rather than throwing one, so there is no numeric original to carry
     * and nothing that could leak. The guarantee moved from a catch to the shape
     * of the code, and the assertion that read the inner cause went with it —
     * asserting it still is there would only pin the old implementation.
     */
    @Test
    fun aNumericRefusalIsAStatuslessApiError() = runTest {
        for (badId in listOf("1.5", "99999999999999999999")) {
            val client = mockClient {
                respond(
                    """{"id": $badId, "name": "Ann"}""",
                    HttpStatusCode.OK,
                    jsonHeaders,
                )
            }

            val error = assertFailsWith<BasecampException.Api>(
                "an id of $badId must be refused as a malformed body",
            ) {
                client.forAccount("12345").people.get(1L)
            }

            assertNull(error.httpStatus)
            assertFalse(error.retryable)
            val cause = error.cause
            assertIs<SerializationException>(
                cause,
                "every decode failure must reach `cause` as one type, got $cause",
            )
            assertTrue(
                cause.message!!.contains(badId),
                "the refused value must be named: ${cause.message}",
            )
            client.close()
        }
    }

    /**
     * A value-returning operation that unexpectedly receives 204.
     *
     * The primitive used to short-circuit ANY 204 to `Unit as T`. Against the
     * un-fixed primitive this test does not merely fail — it reports "completed
     * successfully", because the unchecked cast raises nothing at the boundary:
     * the caller gets Unit wearing `Project`'s type, and the ClassCastException
     * arrives later at whatever site first uses it, or never. The empty body now
     * reaches the decoder, where it is what it looks like: a body that does not
     * decode.
     */
    @Test
    fun a204ForAValueReturningOperationIsAStatuslessApiError() = runTest {
        val client = mockClient { respond("", HttpStatusCode.NoContent, jsonHeaders) }

        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.get(1L)
        }

        assertNull(error.httpStatus, "204 is a success; the body is what failed")
        assertFalse(error.retryable)
        assertIs<SerializationException>(error.cause)
        client.close()
    }

    /** The other half of that: a void operation's 204 still decodes to Unit. */
    @Test
    fun a204ForAVoidOperationStillSucceeds() = runTest {
        val client = mockClient { respond("", HttpStatusCode.NoContent, jsonHeaders) }

        client.forAccount("12345").recordings.trash(42L)

        client.close()
    }

    /** `requestPaginatedWrapped`: a body that is not JSON at all. */
    @Test
    fun malformedWrappedBodyIsAStatuslessApiError() = runTest {
        assertMalformedWrapper(personProgressFailure("not json at all"))
    }

    // -- The wrapped-pagination envelope, member by member (#728) --
    //
    // `GetPersonProgress` is the SDK's only wrapped-pagination operation, and
    // its envelope used to fail two DIFFERENT ways, which is worth keeping
    // straight because the fix has two halves for that reason.
    //
    // The `person` decode was outside the boundary: generated code ran
    // `decodeFromJsonElement<Person>(wrapper["person"]!!)` after the primitive
    // had already returned, so nothing could have mapped it.
    //
    // The `events` decode was inside it — `parseItems` runs within
    // `decodeOrApiError` — and still surfaced raw, because the generated
    // accessor `["events"]!!.jsonArray` throws NullPointerException and
    // IllegalArgumentException, and the mapping catches neither, deliberately.
    // A boundary problem and an exception-type problem, and both are fixed
    // here: the wrapper decode moved inside, and the accessors were changed to
    // speak SerializationException.
    //
    // Absence is malformed, not empty, on BC3's authority: the envelope comes
    // from app/views/api/users/timelines/show.json.jbuilder, which is two
    // unconditional `json.` lines — `person` and `events` — with no `if` between
    // them. Every member below is therefore always on the wire.

    /** The control: both members present, so the envelope decodes. */
    @Test
    fun aWellFormedWrapperStillDecodes() = runTest {
        val client = mockClient {
            respond(
                """{"person":{"id":45678,"name":"Victor Cooper"},"events":[]}""",
                HttpStatusCode.OK,
                jsonHeaders,
            )
        }

        val result = client.forAccount("12345").reports.personProgress(7L)

        assertEquals(45678L, result.person.id)
        assertEquals(0, result.events.size)
        client.close()
    }

    /** An absent `events` was a NullPointerException out of `["events"]!!`. */
    @Test
    fun anAbsentItemsKeyIsAStatuslessApiError() = runTest {
        val error = personProgressFailure("""{"person":{"id":45678,"name":"Victor Cooper"}}""")

        assertMalformedWrapper(error)
        assertTrue(
            error.message!!.contains("'events'"),
            "the absent member must be named, got: ${error.message}",
        )
    }

    /** An absent `person` was a NullPointerException out of `["person"]!!`. */
    @Test
    fun anAbsentWrapperMemberIsAStatuslessApiError() = runTest {
        val error = personProgressFailure("""{"events":[]}""")

        assertMalformedWrapper(error)
        assertTrue(
            error.message!!.contains("'person'"),
            "the absent member must be named, got: ${error.message}",
        )
    }

    /** A wrong-typed `person` already raised a SerializationException — but outside the mapping. */
    @Test
    fun aWrongTypedWrapperMemberIsAStatuslessApiError() = runTest {
        assertMalformedWrapper(personProgressFailure("""{"events":[],"person":42}"""))
    }

    /** A non-array `events` was an IllegalArgumentException out of `.jsonArray`. */
    @Test
    fun aNonArrayItemsKeyIsAStatuslessApiError() = runTest {
        assertMalformedWrapper(
            personProgressFailure("""{"person":{"id":45678,"name":"Victor Cooper"},"events":{}}"""),
        )
    }

    /**
     * A scalar `events`, kept separate from the object above because Swift's
     * two cases are not the same failure — a scalar is not valid input to its
     * `JSONSerialization.data(withJSONObject:)`, and used to abort the process.
     * Kotlin has no such cliff; both are `.jsonArray` cast failures. The case is
     * here so the cross-SDK table in MIGRATING has a Kotlin cell it was actually
     * run for, rather than one reasoned about.
     */
    @Test
    fun aScalarItemsKeyIsAStatuslessApiError() = runTest {
        assertMalformedWrapper(
            personProgressFailure("""{"person":{"id":45678,"name":"Victor Cooper"},"events":42}"""),
        )
    }

    /** A top-level array — valid JSON, wrong shape — was an IllegalArgumentException out of `.jsonObject`. */
    @Test
    fun aNonObjectWrappedBodyIsAStatuslessApiError() = runTest {
        assertMalformedWrapper(personProgressFailure("""[{"id":1}]"""))
    }

    /**
     * The ordering `finishWrapped` exists to hold: the wrapper decode runs
     * BEFORE `onOperationEnd`, so a malformed wrapper is reported once, as a
     * failure.
     *
     * Without this, moving the hook call ahead of `decodeOrApiError` — the exact
     * regression the helper is written to prevent, and what the generated code
     * did before this change — would pass every other test in this file, because
     * they only read the thrown exception. Both halves are one test on purpose:
     * the claim is that the hook reports what actually happened, so the
     * well-formed body has to be shown reporting a SUCCESS through the same
     * path, or "always attaches an error" would satisfy the malformed half.
     */
    @Test
    fun aMalformedWrapperIsReportedToHooksOnceAsAFailure() = runTest {
        val ends = mutableListOf<OperationResult>()
        val spy = object : BasecampHooks {
            override fun onOperationEnd(info: OperationInfo, result: OperationResult) {
                ends.add(result)
            }
        }
        fun clientFor(body: String) = testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            engine = MockEngine { respond(body, HttpStatusCode.OK, jsonHeaders) }
            enableRetry = false
            hooks = spy
        }

        val bad = clientFor("""{"events":[]}""")
        assertFailsWith<BasecampException.Api> { bad.forAccount("12345").reports.personProgress(7L) }
        bad.close()

        assertEquals(1, ends.size, "a malformed wrapper must end the operation exactly once")
        assertIs<BasecampException.Api>(
            ends.single().error,
            "the end event must carry the mapped error, not report a success",
        )

        ends.clear()
        val good = clientFor("""{"person":{"id":45678,"name":"Victor Cooper"},"events":[]}""")
        good.forAccount("12345").reports.personProgress(7L)
        good.close()

        assertEquals(1, ends.size)
        assertNull(ends.single().error, "a well-formed wrapper must still report a success")
    }

    private suspend fun personProgressFailure(body: String): BasecampException.Api {
        val client = mockClient { respond(body, HttpStatusCode.OK, jsonHeaders) }
        val error = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").reports.personProgress(7L)
        }
        client.close()
        return error
    }

    private fun assertMalformedWrapper(error: BasecampException.Api) {
        assertNull(error.httpStatus, "the transport succeeded, so no status describes this")
        assertFalse(error.retryable, "re-requesting cannot repair a malformed body")
        assertIs<SerializationException>(
            error.cause,
            "the decoder's own exception must survive as the cause, got ${error.cause}",
        )
        assertNotNull(error.decodeFailure, "the structural marker separates this from any other api_error")
        assertTrue(
            error.message!!.contains("GetPersonProgress returned a body that does not decode"),
            "got: ${error.message}",
        )
    }

    // -- Negative: everything else in the block keeps its own identity --

    /**
     * An auth-phase throw is a credential-provider fault, not a malformed
     * response. It surfaces raw (the strategy's own exception), which is only
     * checkable *because* the decoder no longer shares its error shape.
     */
    @Test
    fun anAuthStrategyFailureIsNotAnApiError() = runTest {
        var requests = 0
        val client = testBasecampClient {
            auth(AuthStrategy { throw IllegalStateException("token vault unreachable") })
            baseUrl = "http://localhost:3000"
            engine = MockEngine {
                requests += 1
                respond("{}", HttpStatusCode.OK, jsonHeaders)
            }
            enableRetry = false
        }

        val error: Throwable? = runCatching {
            client.forAccount("12345").projects.get(1L)
        }.exceptionOrNull()

        assertNotNull(error, "the auth strategy's throw must reach the caller")
        assertFalse(
            error is BasecampException,
            "the auth strategy's own exception must not be relabelled as an SDK error, got $error",
        )
        assertIs<IllegalStateException>(error)
        assertEquals("token vault unreachable", error.message)
        assertEquals(0, requests, "auth failed, so no request was ever sent")
        client.close()
    }

    /**
     * The wrap-the-block mistake, pinned. Generated services serialize the
     * *request* body inside the `fn` lambda — `json.encodeToString(...)`, see
     * any generated mutation — which runs inside the same `try` as the decode
     * and throws the same [SerializationException] type. Wrapping the block
     * would report a request-encoding fault as a malformed *response*.
     */
    @Test
    fun aRequestBodyEncodingFailureIsNotAnApiError() = runTest {
        var requests = 0
        val client = mockClient {
            requests += 1
            respond("{}", HttpStatusCode.OK, jsonHeaders)
        }
        val service = EncodeFailingService(client.forAccount("12345"))

        val error: Throwable? = runCatching { service.call() }.exceptionOrNull()

        assertNotNull(error, "the encode failure must reach the caller")
        assertFalse(
            error is BasecampException,
            "an encode fault must not be reported as a malformed response, got $error",
        )
        assertIs<SerializationException>(error)
        assertEquals("request body could not be encoded", error.message)
        assertEquals(0, requests, "encoding failed, so no request was ever sent")
        client.close()
    }

    /**
     * A transport failure keeps its own classification (`network`, retryable),
     * which a decoder mapping that reached past its expression would flatten
     * into a statusless `api_error`.
     */
    @Test
    fun aTransportFailureIsNotAnApiError() = runTest {
        val client = mockClient { throw IllegalStateException("connection reset") }

        val error = assertFailsWith<BasecampException.Network> {
            client.forAccount("12345").projects.get(1L)
        }

        assertTrue(error.retryable, "a network fault is retryable; a malformed body is not")
        client.close()
    }

    /**
     * Stands in for the request-body encoding step the generated services run
     * inside `fn`. Nothing else can make `json.encodeToString` fail from
     * outside the SDK, and the point under test is *where* the mapping reaches,
     * not which value provoked it.
     */
    private class EncodeFailingService(client: AccountClient) : BaseService(client) {
        suspend fun call(): String = request(
            OperationInfo("Test", "EncodeFailure", "test", isMutation = true),
            { throw SerializationException("request body could not be encoded") },
        ) { body -> body }
    }

    // -- A refused body's excerpt never leaves the decoder (SPEC §9, §23) --

    private class EndRecorder : BasecampHooks {
        val errors = mutableListOf<Throwable?>()
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { errors += result.error }
    }

    private fun mintClient(body: String, hooks: BasecampHooks): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            baseUrl = "http://localhost:3000"
            engine = MockEngine { respond(body, HttpStatusCode.Created, jsonHeaders) }
            enableRetry = false
            this.hooks = hooks
        }

    private fun Throwable.renderedChain(): String =
        generateSequence(this) { it.cause }.joinToString("\n") { "${it::class.simpleName}: ${it.message}" }

    /**
     * A mint's body is a credential, and kotlinx's text can quote it two ways:
     * the excerpt it appends (`JSON input: …`), and the refused value itself
     * (an overflowing Int is `Failed to parse int for input '2147483648'`, so a
     * ticket that is all digits, echoed into expires_in, would be quoted). Each
     * must fail as a malformed body with a fixed message: no ticket, no signed
     * URL and no decoder text in the message, the cause chain or what
     * onOperationEnd receives.
     */
    @Test
    fun aMalformedMintCarriesNeitherTheTicketNorTheSignedUrl() = runTest {
        for ((ticket, expiresIn) in listOf("tkt-SECRET-4f1c9e" to "\"soon\"", "2147483648" to "2147483648")) {
            val body = """{"ticket":"$ticket","expires_in":$expiresIn,"url":"wss://cable.example/stream?ticket=$ticket"}"""
            val hooks = EndRecorder()
            val client = mintClient(body, hooks)

            val error = assertFailsWith<BasecampException.Api>("expires_in $expiresIn") {
                client.forAccount("12345").eventFeed.createStreamTicket()
            }

            assertNull(error.httpStatus)
            assertFalse(error.retryable)
            assertNotNull(error.decodeFailure, "still a decode failure")
            assertEquals(
                "CreateStreamTicket returned a body that does not decode: " +
                    "the body carries a credential, so the decoder's message is withheld",
                error.message,
            )
            for (rendered in listOf(error.renderedChain(), hooks.errors.single()!!.renderedChain())) {
                assertFalse(rendered.contains(ticket), "the ticket leaked: $rendered")
                assertFalse(rendered.contains("JSON input"), "the excerpt leaked: $rendered")
                assertFalse(rendered.contains("parse"), "decoder text leaked: $rendered")
            }
            client.close()
        }
    }

    /**
     * Any other operation keeps the decoder's reason, minus the excerpt: a
     * person's body carries people's words, not a credential.
     */
    @Test
    fun aMalformedOrdinaryBodyKeepsItsReasonWithoutTheExcerpt() = runTest {
        val client = mockClient {
            respond("""{"id":1,"name":"Ann Secret-Name","admin":"maybe"}""", HttpStatusCode.OK, jsonHeaders)
        }

        val error = assertFailsWith<BasecampException.Api> { client.forAccount("12345").people.get(1L) }

        assertTrue(error.message!!.contains("GetPerson returned a body that does not decode: "), error.message)
        assertTrue(error.message!!.length > "GetPerson returned a body that does not decode: ".length + 10, error.message)
        // The reason is the decoder's, not the credential operations' fixed text.
        assertFalse(error.renderedChain().contains("the body carries a credential"), error.renderedChain())
        assertTrue(error.renderedChain().contains("admin"), "the decoder's reason is gone: ${error.renderedChain()}")
        assertFalse(error.renderedChain().contains("Secret-Name"), "the excerpt leaked: ${error.renderedChain()}")
        assertFalse(error.renderedChain().contains("JSON input"), "the excerpt leaked: ${error.renderedChain()}")
        client.close()
    }

    /** The control: the same body with a valid expiry decodes. */
    @Test
    fun aWellFormedMintDecodes() = runTest {
        val body = """{"ticket":"tkt-ok","expires_in":30,"url":"wss://cable.example/stream?ticket=tkt-ok"}"""
        val client = mintClient(body, EndRecorder())

        val minted = client.forAccount("12345").eventFeed.createStreamTicket()

        assertEquals("tkt-ok", minted.ticket)
        assertEquals(30, minted.expiresIn)
        client.close()
    }
}
