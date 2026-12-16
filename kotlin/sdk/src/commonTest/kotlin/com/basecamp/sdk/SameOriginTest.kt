package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateProjectBody
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * Verifies the same-origin credential guard: the bearer token is attached only
 * to the configured origin (localhost carve-out for dev/test). A foreign-origin
 * absolute URL must error before any network send, leaving the mock engine
 * untouched (no Authorization egress).
 */
class SameOriginTest {
    private fun clientWith(engine: MockEngine) = testBasecampClient {
        accessToken("secret-token"); baseUrl = "https://3.basecampapi.com"
        this.engine = engine; enableRetry = false
    }

    @Test fun requestRejectsForeignOriginWithoutEgress() = runTest {
        var hit = false
        val client = clientWith(MockEngine { hit = true; respondOk("[]") })
        val account = client.forAccount("12345")
        assertFailsWith<BasecampException.Usage> {
            account.httpClient.requestWithRetry(HttpMethod.Get, "https://evil.example/steal.json")
        }
        assertFalse(hit); client.close()
    }

    @Test fun requestBinaryRejectsForeignOrigin() = runTest {
        var hit = false
        val client = clientWith(MockEngine { hit = true; respondOk("{}") })
        val account = client.forAccount("12345")
        assertFailsWith<BasecampException.Usage> {
            account.httpClient.requestBinaryWithRetry(
                HttpMethod.Post, "https://evil.example/upload", byteArrayOf(1, 2, 3), "application/octet-stream")
        }
        assertFalse(hit); client.close()
    }

    @Test fun sameOriginAbsoluteUrlCarriesToken() = runTest {
        var auth: String? = null
        val client = clientWith(MockEngine { req -> auth = req.headers["Authorization"]; respondOk("[]") })
        val account = client.forAccount("12345")
        account.httpClient.requestWithRetry(HttpMethod.Get, "https://3.basecampapi.com/12345/projects.json")
        assertEquals("Bearer secret-token", auth); client.close()
    }

    @Test fun localhostAbsoluteUrlAllowed() = runTest {
        var auth: String? = null
        val client = clientWith(MockEngine { req -> auth = req.headers["Authorization"]; respondOk("[]") })
        val account = client.forAccount("12345")
        account.httpClient.requestWithRetry(HttpMethod.Get, "https://localhost:8080/x.json")
        // Localhost is allowed *and* authenticated — assert the token is present,
        // not merely that a request was sent.
        assertEquals("Bearer secret-token", auth); client.close()
    }

    @Test fun ipv6LoopbackAbsoluteUrlCarriesToken() = runTest {
        var auth: String? = null
        val client = clientWith(MockEngine { req -> auth = req.headers["Authorization"]; respondOk("[]") })
        val account = client.forAccount("12345")
        account.httpClient.requestWithRetry(HttpMethod.Get, "https://[::1]:8080/x.json")
        assertEquals("Bearer secret-token", auth); client.close()
    }

    // Hosts the token may legitimately reach: the configured base origin plus
    // the localhost carve-out.
    private fun tokenMayReach(host: String): Boolean {
        val h = host.lowercase().removePrefix("[").removeSuffix("]")
        return h == "3.basecampapi.com" || h == "localhost" || h == "127.0.0.1" ||
            h == "::1" || h.endsWith(".localhost")
    }

    /**
     * End-to-end parser-differential regression: every adversarial URL, driven
     * through the real token-attach path, must either be rejected by the guard
     * or egress only to a host the token may reach — NEVER to a foreign host
     * carrying Authorization. The backslash vector caught a live leak: the old
     * hand-rolled guard read the host of `http://evil.example\.localhost/x` as
     * `evil.example\.localhost` (passes the .localhost carve-out) while Ktor
     * treats `\` as a path separator and dials `evil.example`.
     */
    @Test fun adversarialUrlsNeverEgressTokenToForeignHost() = runTest {
        val corpus = listOf(
            """http://evil.example\.localhost/x""",
            "http://localhost@evil.example/x",
            "http://evil.example#foo.localhost",
            "http://evil.example?x=.localhost",
            "http://localhost:80@evil.example/x",
            "https://3.basecampapi.com:443@evil.example/x",
            "http://[::1]/x",
            "HTTPS://localhost/x",
            "https://3.basecampapi.com:443/x",
            "http://localhost.evil.example/x",
        )
        val egress = mutableListOf<Pair<String, String?>>() // host -> Authorization
        val client = clientWith(MockEngine { req ->
            egress += req.url.host to req.headers["Authorization"]
            respondOk("[]")
        })
        val account = client.forAccount("12345")
        for (url in corpus) {
            try {
                account.httpClient.requestWithRetry(HttpMethod.Get, url)
            } catch (_: BasecampException) {
                // Rejection before egress is a passing outcome.
            }
        }
        for ((host, auth) in egress) {
            assertTrue(
                tokenMayReach(host) || auth == null,
                "Bearer token egressed to foreign host $host",
            )
        }
        client.close()
    }

    /**
     * Pins Ktor's cross-origin redirect behavior: the client follows redirects
     * by default, and Ktor strips Authorization when the redirect leaves the
     * origin. If a Ktor upgrade ever regresses this, the token would silently
     * leak to the Location target — this test turns that into a CI failure.
     */
    @Test fun crossOriginRedirectDropsAuthorization() = runTest {
        val egress = mutableListOf<Pair<String, String?>>() // host -> Authorization
        val client = clientWith(MockEngine { req ->
            egress += req.url.host to req.headers["Authorization"]
            if (req.url.host == "3.basecampapi.com") {
                respond(
                    content = "",
                    status = HttpStatusCode.Found,
                    headers = headersOf(HttpHeaders.Location, "https://evil.example/stolen"),
                )
            } else {
                respondOk("[]")
            }
        })
        val account = client.forAccount("12345")
        account.httpClient.requestWithRetry(HttpMethod.Get, "https://3.basecampapi.com/12345/projects.json")
        assertEquals(2, egress.size)
        assertEquals("Bearer secret-token", egress[0].second)
        assertEquals("evil.example", egress[1].first)
        assertNull(egress[1].second, "Authorization must be stripped on a cross-origin redirect")
        client.close()
    }

    /**
     * SPEC §13 "Redirect Handling": a redirect off the API origin carries no
     * credential. An auth strategy that sets a Cookie and its own header beside
     * the bearer token, and a caller request-option header: the foreign origin
     * sees none of them, while the API origin saw all of them. Before the fix
     * Ktor's HttpRedirect dropped only Authorization and copied the rest.
     */
    @Test fun crossOriginRedirectCarriesNoCredentialTheStrategySet() = runTest {
        val seen = mutableListOf<Pair<String, Headers>>()
        val strategy = AuthStrategy { request ->
            request.headers[HttpHeaders.Authorization] = "Bearer secret-token"
            request.headers[HttpHeaders.Cookie] = "session=s3cret"
            request.headers["X-Api-Key"] = "k3y"
        }
        val client = testBasecampClient {
            auth(strategy); baseUrl = "http://localhost:8001"
            engine = MockEngine { req ->
                seen += "${req.url.host}:${req.url.port}" to req.headers
                if (req.url.port == 8001) {
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "http://localhost:8002/elsewhere"))
                } else {
                    respondOk("[]")
                }
            }
            enableRetry = false
        }
        val options = RequestOptions.Default.withHeader("X-Request-Tag", "tag")
        client.forAccount("12345").httpClient.requestWithRetry(
            HttpMethod.Get, "http://localhost:8001/12345/projects.json", requestOptions = options,
        )
        assertEquals(listOf("localhost:8001", "localhost:8002"), seen.map { it.first })
        val api = seen[0].second
        assertEquals("Bearer secret-token", api[HttpHeaders.Authorization])
        assertEquals("session=s3cret", api[HttpHeaders.Cookie])
        assertEquals("k3y", api["X-Api-Key"])
        assertEquals("tag", api["X-Request-Tag"])
        val foreign = seen[1].second
        for (name in listOf(HttpHeaders.Authorization, HttpHeaders.Cookie, "X-Api-Key", "X-Request-Tag")) {
            assertNull(foreign[name], "$name must not follow a redirect off the API origin")
        }
        client.close()
    }

    /**
     * SPEC §13 "Redirect Handling": a 3xx the stack does not follow is never
     * success. Ktor does not follow an https-to-http hop, so the 302 surfaces:
     * api_error with the status, naming the Location's origin, never its path
     * or its signed query.
     */
    @Test fun anUnfollowedRedirectIsAnApiErrorNamingOnlyTheOrigin() = runTest {
        var sends = 0
        val client = clientWith(MockEngine { _ ->
            sends++
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "http://files.example:8080/blob/42?signature=S1GNED"))
        })
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(1, sends)
        assertEquals(302, e.httpStatus)
        assertEquals(BasecampException.CODE_API, e.code)
        val message = e.message!!
        assertTrue("http://files.example:8080" in message, message)
        assertFalse("blob" in message || "S1GNED" in message || "signature" in message, message)
        client.close()
    }

    /**
     * SPEC §13 "Redirect Handling": a hop from https down to http is never
     * followed, so a 307/308 never resends its body in plaintext. The http
     * target receives nothing.
     */
    @Test fun aRedirectFromHttpsDownToHttpIsAnApiErrorAndNeverSent() = runTest {
        for (status in listOf(HttpStatusCode.Found, HttpStatusCode.MovedPermanently, HttpStatusCode.TemporaryRedirect, HttpStatusCode.PermanentRedirect)) {
            val sent = mutableListOf<String>()
            val client = clientWith(MockEngine { req ->
                sent += req.url.toString()
                respond("", status, headersOf(HttpHeaders.Location, "http://3.basecampapi.com/12345/secret-path.json?sig=S1GNED"))
            })
            val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
            assertEquals(1, sent.size, "${status.value}: $sent")
            assertTrue(sent.single().startsWith("https://"), sent.single())
            assertEquals(status.value, e.httpStatus)
            val message = e.message!!
            assertTrue("http://3.basecampapi.com" in message && "downgrade" in message, message)
            assertFalse("secret-path" in message || "S1GNED" in message, message)
            client.close()
        }
    }

    /**
     * A Location carrying a username or password is never followed, on any
     * origin, as Go refuses it: api_error with the 3xx, naming the origin and
     * neither the user nor the password. An empty userinfo counts too.
     */
    @Test fun aRedirectToALocationCarryingUserinfoIsAnApiErrorAndNeverSent() = runTest {
        for (location in listOf(
            "https://user:pw5ecret@elsewhere.example/x?sig=S1GNED",
            "https://user@3.basecampapi.com/12345/again.json",
            "https://:pw5ecret@3.basecampapi.com/12345/again.json",
            "https://:@elsewhere.example/x",
            "https://@elsewhere.example/x",
            "//user:pw5ecret@elsewhere.example/x",
        )) {
            val sent = mutableListOf<String>()
            val client = clientWith(MockEngine { req ->
                sent += req.url.toString()
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, location))
            })
            val e = assertFailsWith<BasecampException.Api>(location) { client.forAccount("12345").projects.get(1L) }
            assertEquals(1, sent.size, "$location: $sent")
            assertEquals(302, e.httpStatus, location)
            val message = e.message!!
            assertTrue("username or password" in message, message)
            assertFalse("pw5ecret" in message || "user@" in message || "user:" in message || "S1GNED" in message, message)
            client.close()
        }
    }

    @Test fun anAtSignInTheLocationsPathOrQueryIsNotUserinfo() = runTest {
        val sent = mutableListOf<String>()
        val client = clientWith(MockEngine { req ->
            sent += req.url.toString()
            if (sent.size == 1) {
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "/12345/moved/a@b.json?who=c@d"))
            } else {
                respondOk("[]")
            }
        })
        client.forAccount("12345").httpClient.requestWithRetry(HttpMethod.Get, "https://3.basecampapi.com/12345/projects.json")
        assertEquals(2, sent.size, sent.toString())
        client.close()
    }

    @Test fun a307Or308DownToHttpNeverResendsTheBody() = runTest {
        for (status in listOf(HttpStatusCode.TemporaryRedirect, HttpStatusCode.PermanentRedirect)) {
            val sent = mutableListOf<Pair<String, String>>()
            val client = clientWith(MockEngine { req ->
                val body = (req.body as? io.ktor.http.content.OutgoingContent.ByteArrayContent)?.bytes()?.decodeToString() ?: ""
                sent += req.url.toString() to body
                respond("", status, headersOf(HttpHeaders.Location, "http://3.basecampapi.com/12345/projects.json"))
            })
            val e = assertFailsWith<BasecampException.Api> {
                client.forAccount("12345").projects.create(CreateProjectBody(name = "plaintext-secret"))
            }
            assertEquals(1, sent.size, "${status.value}: $sent")
            assertTrue(sent.single().first.startsWith("https://"), sent.toString())
            assertTrue("plaintext-secret" in sent.single().second, "the https send carried the body: $sent")
            assertEquals(status.value, e.httpStatus)
            assertFalse(e.retryable)
            assertTrue("downgrade" in e.message!!, e.message)
            client.close()
        }
    }

    /**
     * SPEC §13 "Redirect Handling": a write's redirect is never followed, on
     * any origin and whatever its status. bc3 302s a recurring schedule
     * entry's PUT to its occurrence, which would take it as a one-off edit.
     */
    @Test fun aWritesRedirectIsNeverFollowed() = runTest {
        val statuses = listOf(
            HttpStatusCode.MovedPermanently, HttpStatusCode.Found, HttpStatusCode.SeeOther,
            HttpStatusCode.TemporaryRedirect, HttpStatusCode.PermanentRedirect,
        )
        for (status in statuses) {
            for (target in listOf("https://3.basecampapi.com/12345/projects/9.json", "https://elsewhere.example/x")) {
                val sent = mutableListOf<String>()
                val client = clientWith(MockEngine { req ->
                    sent += "${req.method.value} ${req.url}"
                    respond("", status, headersOf(HttpHeaders.Location to listOf(target), "X-Request-Id" to listOf("req-3xx")))
                })
                val e = assertFailsWith<BasecampException.Api>("${status.value} $target") {
                    client.forAccount("12345").projects.create(CreateProjectBody(name = "n"))
                }
                assertEquals(1, sent.size, "${status.value} $target: $sent")
                assertTrue(sent.single().startsWith("POST https://3.basecampapi.com/"), sent.single())
                assertEquals(status.value, e.httpStatus)
                assertEquals(BasecampException.CODE_API, e.code)
                assertEquals("req-3xx", e.requestId)
                // The SDK's own refusal, not Ktor's default method check: a
                // 3xx Ktor merely declined to follow would map to the same
                // status and code.
                assertTrue("does not follow a redirect of a POST" in e.message!!, e.message)
                client.close()
            }
        }
    }

    @Test fun aLaterHopDownToHttpIsRefusedToo() = runTest {
        val sent = mutableListOf<String>()
        val client = clientWith(MockEngine { req ->
            sent += req.url.toString()
            if (req.url.host == "3.basecampapi.com") {
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://elsewhere.example/a"))
            } else {
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "http://elsewhere.example/b"))
            }
        })
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(2, sent.size, sent.toString())
        assertEquals(302, e.httpStatus)
        client.close()
    }

    @Test fun aRedirectWithNoLocationIsAnApiError() = runTest {
        val client = clientWith(MockEngine { respond("", HttpStatusCode.MovedPermanently) })
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(301, e.httpStatus)
        client.close()
    }

    @Test fun aRedirectLoopEndsInAnApiErrorAtTheHopBudget() = runTest {
        var sends = 0
        val client = clientWith(MockEngine { _ ->
            sends++
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://3.basecampapi.com/loop/$sends?sig=S1GNED"))
        })
        val e = assertFailsWith<BasecampException.Api> { client.forAccount("12345").projects.get(1L) }
        assertEquals(302, e.httpStatus)
        // Ten redirects are followed; the eleventh response is refused.
        assertEquals(11, sends)
        assertFalse("S1GNED" in e.message!! || "loop" in e.message!!, e.message)
        client.close()
    }

    @Test fun aRedirectWhoseLocationDoesNotParseIsAnApiErrorNotARetriedNetworkError() = runTest {
        var sends = 0
        val client = testBasecampClient {
            accessToken("secret-token"); baseUrl = "https://3.basecampapi.com"
            engine = MockEngine { _ ->
                sends++
                respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://3.basecampapi.com:notaport/x?sig=S1GNED"))
            }
        }
        val e = assertFailsWith<BasecampException.Api> {
            client.forAccount("12345").projects.get(1L, requestOptions = RequestOptions(configure = { headers["X-K"] = "v" }))
        }
        assertEquals(302, e.httpStatus)
        assertEquals(1, sends, "not retried")
        assertFalse("S1GNED" in e.message!!, e.message)
        client.close()
    }

    @Test fun aRedirectToTheSameHostInAnotherCaseKeepsTheCredential() = runTest {
        val seen = mutableListOf<Headers>()
        val client = testBasecampClient {
            auth(AuthStrategy { it.headers[HttpHeaders.Cookie] = "session=s3cret" }); baseUrl = "https://3.basecampapi.com"
            engine = MockEngine { req ->
                seen += req.headers
                if (req.url.encodedPath.endsWith("projects/1.json")) {
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://3.BASECAMPAPI.com/12345/moved.json"))
                } else {
                    respondOk("[]")
                }
            }
            enableRetry = false
        }
        client.forAccount("12345").httpClient.requestWithRetry(HttpMethod.Get, "https://3.basecampapi.com/12345/projects/1.json")
        assertEquals(listOf("session=s3cret", "session=s3cret"), seen.map { it[HttpHeaders.Cookie] })
        client.close()
    }

    @Test fun theFirstHopKeepsTheCallersHeadersOnTheLocalhostCarveOut() = runTest {
        val seen = mutableListOf<Headers>()
        val client = testBasecampClient {
            accessToken("t"); baseUrl = "http://localhost:3000"
            engine = MockEngine { req -> seen += req.headers; respondOk("[]") }
            enableRetry = false
        }
        client.forAccount("12345").httpClient.requestWithRetry(
            HttpMethod.Get, "http://localhost:3001/12345/projects.json",
            requestOptions = RequestOptions.Default.withHeader("X-Request-Tag", "tag"),
        )
        assertEquals("tag", seen.single()["X-Request-Tag"])
        client.close()
    }

    @Test fun aNonGetCarriesNoCachePolicyInTheStacksAttributes() = runTest {
        var policy: CachePolicy? = null
        val client = testBasecampClient {
            accessToken("t"); baseUrl = "https://3.basecampapi.com"
            engine = MockEngine { req -> policy = req.attributes.getOrNull(CachePolicy.Key); respondOk("") }
            enableRetry = false
        }
        client.forAccount("12345").httpClient.requestWithRetry(
            HttpMethod.Post, "https://3.basecampapi.com/12345/x.json", body = "{}",
            requestOptions = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly),
        )
        assertEquals(CachePolicy.Default, policy)
        client.close()
    }

    /** A same-origin redirect keeps the credential: only leaving the origin strips it. */
    @Test fun sameOriginRedirectKeepsTheCredential() = runTest {
        val seen = mutableListOf<Headers>()
        val client = testBasecampClient {
            auth(AuthStrategy { it.headers[HttpHeaders.Cookie] = "session=s3cret" }); baseUrl = "http://localhost:8001"
            engine = MockEngine { req ->
                seen += req.headers
                if (req.url.encodedPath.endsWith("projects.json")) {
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "http://localhost:8001/moved.json"))
                } else {
                    respondOk("[]")
                }
            }
            enableRetry = false
        }
        client.forAccount("12345").httpClient.requestWithRetry(HttpMethod.Get, "http://localhost:8001/12345/projects.json")
        assertEquals(listOf("session=s3cret", "session=s3cret"), seen.map { it[HttpHeaders.Cookie] })
        client.close()
    }

    /** An app executor that wraps the SDK's own stack, editing the request's headers on the way. */
    private fun wrapping(stack: DefaultExecutor, edit: HeadersBuilder.() -> Unit) = testBasecampClient {
        executor = RequestExecutor { r ->
            stack.execute(
                ExecutorRequest(
                    r.operation, r.method, r.url, Headers.build { appendAll(r.headers); edit() },
                    r.body, r.idempotent, r.requestOptions, r.retryPolicy,
                ),
            )
        }
    }

    /** A hop off the first hop's origin carries an allowlist: a wrapper's header never leaves. */
    @Test fun aWrappersHeaderNeverLeavesTheOriginOnARedirect() = runTest {
        val seen = mutableListOf<Pair<String, Headers>>()
        val stack = DefaultExecutor {
            accessToken("secret-token"); baseUrl = "https://3.basecampapi.com"; enableRetry = false
            engine = MockEngine { req ->
                seen += req.url.host to req.headers
                if (req.url.host == "3.basecampapi.com") {
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://files.example/blob"))
                } else {
                    respond("[]", HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
                }
            }
        }
        val client = wrapping(stack) { append("X-App-Session", "s3cret") }
        client.forAccount("12345").projects.list(
            requestOptions = RequestOptions.Default.withHeader("X-Request-Tag", "t"),
        )
        assertEquals(listOf("3.basecampapi.com", "files.example"), seen.map { it.first })
        assertEquals("s3cret", seen[0].second["X-App-Session"], "the first hop carries it")
        val offOrigin = seen[1].second.names().map { it.lowercase() }.toSet()
        assertTrue(offOrigin.all { it in setOf("user-agent", "accept") }, "off-origin hop carried $offOrigin")
        assertTrue("user-agent" in offOrigin, "User-Agent still goes")
        client.close(); stack.close()
    }

    /** An allowlisted header the auth strategy set does not leave the origin either. */
    @Test fun anAllowlistedHeaderTheStrategySetIsDroppedOffOrigin() = runTest {
        val seen = mutableListOf<Headers>()
        val client = testBasecampClient {
            auth(AuthStrategy { it.headers[HttpHeaders.Accept] = "application/vnd.s3cret+json" })
            baseUrl = "https://3.basecampapi.com"; enableRetry = false
            engine = MockEngine { req ->
                seen += req.headers
                if (req.url.host == "3.basecampapi.com") {
                    respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "https://files.example/blob"))
                } else {
                    respondOk("[]")
                }
            }
        }
        client.forAccount("12345").httpClient.requestWithRetry(HttpMethod.Get, "https://3.basecampapi.com/12345/projects.json")
        assertEquals(2, seen.size)
        assertFalse(seen[1].getAll(HttpHeaders.Accept).orEmpty().any { "s3cret" in it }, "${seen[1]}")
        client.close()
    }

    /** A wrapper that replaces a caller's header is what goes out: the stack does not apply the caller's again. */
    @Test fun aWrappersReplacementOfACallersHeaderIsWhatIsSent() = runTest {
        val sent = mutableListOf<String?>()
        val stack = DefaultExecutor {
            accessToken("secret-token"); baseUrl = "https://3.basecampapi.com"; enableRetry = false
            engine = MockEngine { req ->
                sent += req.headers["X-Trace"]
                respond("[]", HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "application/json"))
            }
        }
        val client = wrapping(stack) { set("X-Trace", "app") }
        client.forAccount("12345").projects.list(requestOptions = RequestOptions.Default.withHeader("X-Trace", "caller"))
        assertEquals(listOf<String?>("app"), sent)
        client.close(); stack.close()
    }
}
