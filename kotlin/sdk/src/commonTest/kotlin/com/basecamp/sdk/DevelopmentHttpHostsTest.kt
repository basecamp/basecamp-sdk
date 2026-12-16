package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import io.ktor.utils.io.*
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * Development HTTP hosts (SPEC.md §9 "Development Hosts"): listed hosts are
 * exempt from HTTPS only, by exact case-insensitive host match, and never from
 * a same-origin check.
 */
class DevelopmentHttpHostsTest {
    private val dev = "3.basecamp.10.0.1.1.nip.io"
    private val storage = "storage.3.basecamp.10.0.1.1.nip.io"
    private val devBase = "http://$dev:3001"

    private fun client(
        baseUrl: String,
        hosts: Set<String>,
        engine: MockEngine = MockEngine { respondOk("[]") },
    ) = testBasecampClient {
        accessToken("secret-token")
        this.baseUrl = baseUrl
        developmentHttpHosts = hosts
        this.engine = engine
        enableRetry = false
    }

    private fun refused(baseUrl: String, hosts: Set<String>) {
        assertFailsWith<IllegalArgumentException>("$baseUrl with $hosts") { client(baseUrl, hosts) }
    }

    @Test fun aListedHttpBaseConstructsAndItsRequestIsSentWithTheCredential() = runTest {
        val seen = mutableListOf<Pair<String, String?>>()
        val c = client(devBase, setOf(dev), MockEngine { req ->
            seen += req.url.toString() to req.headers[HttpHeaders.Authorization]
            respondOk("[]")
        })
        c.forAccount("12345").projects.list()
        assertEquals(1, seen.size)
        assertTrue(seen.single().first.startsWith("$devBase/12345/projects.json"), seen.toString())
        assertEquals("Bearer secret-token", seen.single().second)
        c.close()
    }

    @Test fun theDefaultIsEmptyAndAnUnlistedHttpHostIsStillRefused() {
        assertEquals(emptySet(), BasecampConfig().developmentHttpHosts)
        refused(devBase, emptySet())
        refused("http://evil.example.com", setOf(dev))
    }

    @Test fun listingOneHostDoesNotAdmitAnotherOrItsSubdomain() {
        refused("http://other.test:3001", setOf(dev))
        refused("http://$storage:3001", setOf(dev))
        // Nor the parent of a listed subdomain.
        refused(devBase, setOf(storage))
    }

    @Test fun matchIsCaseInsensitiveOnBothSides() {
        client("http://3.BaseCamp.10.0.1.1.nip.io:3001", setOf(dev)).close()
        client(devBase, setOf(dev.uppercase())).close()
    }

    @Test fun anyPortOnAListedHostIsAccepted() {
        for (base in listOf("http://$dev", "http://$dev:80", "http://$dev:3001", "http://$dev:65000")) {
            client(base, setOf(dev)).close()
        }
    }

    @Test fun anIpv4LiteralEntryIsAccepted() {
        client("http://192.168.1.5:3001", setOf("192.168.1.5")).close()
    }

    @Test fun malformedEntriesFailConstruction() {
        val bad = listOf(
            "", " ", "http://$dev", "https://$dev", "$dev:3001", "$dev/", "$dev/path", "*", "*.nip.io",
            "user@$dev", "user:pw@$dev", "$dev?x", "$dev#f", " $dev", "$dev\\evil", "[::1]",
        )
        for (entry in bad) {
            assertFailsWith<IllegalArgumentException>("entry \"$entry\"") {
                client("https://3.basecampapi.com", setOf(dev, entry))
            }
        }
    }

    @Test fun theHostComparedIsTheOneTheTransportParses() {
        val hosts = setOf(dev)
        assertTrue(permitsCleartext("$devBase/x", hosts))
        assertFalse(permitsCleartext("http://$dev@evil.test/x", hosts))
        assertFalse(permitsCleartext("http://$dev:3001@evil.test/x", hosts))
        assertFalse(permitsCleartext("http://evil.test/$dev", hosts))
        assertFalse(permitsCleartext("ws://$dev:3001/cable", hosts))
        assertFalse(permitsCleartext("$dev/x", hosts))
        refused("http://$dev@evil.test", hosts)
        // Localhost needs no listing, and the listing does not change it.
        assertTrue(permitsCleartext("http://localhost:3000/x", emptySet()))
        assertTrue(isLocalhost("http://localhost:3000/x"))
        assertFalse(isLocalhost("$devBase/x"))
    }

    @Test fun aSameOriginAbsoluteUrlOnTheListedBaseCarriesTheCredential() = runTest {
        var auth: String? = null
        val c = client(devBase, setOf(dev), MockEngine { req -> auth = req.headers[HttpHeaders.Authorization]; respondOk("[]") })
        c.forAccount("12345").httpClient.requestWithRetry(HttpMethod.Get, "$devBase/12345/projects.json")
        assertEquals("Bearer secret-token", auth)
        c.close()
    }

    @Test fun anAbsoluteUrlOnAnotherListedHostIsRefusedBeforeAnySend() = runTest {
        var hit = false
        val c = client(devBase, setOf(dev, storage), MockEngine { hit = true; respondOk("[]") })
        val account = c.forAccount("12345")
        for (url in listOf("http://$storage:3001/12345/projects.json", "http://$dev:3002/12345/projects.json")) {
            assertFailsWith<BasecampException.Usage>(url) { account.httpClient.requestWithRetry(HttpMethod.Get, url) }
        }
        assertFalse(hit)
        c.close()
    }

    @Test fun aPaginationLinkToAnotherListedHostIsNotFollowed() = runTest {
        val seen = mutableListOf<Pair<String, String?>>()
        val c = client(devBase, setOf(dev, storage), MockEngine { req ->
            seen += req.url.host to req.headers[HttpHeaders.Authorization]
            respond("[]", HttpStatusCode.OK, headersOf(
                HttpHeaders.ContentType to listOf("application/json"),
                "Link" to listOf("<http://$storage:3001/12345/projects.json?page=2>; rel=\"next\""),
            ))
        })
        runCatching { c.forAccount("12345").projects.list() }
        assertEquals(listOf(dev), seen.map { it.first })
        c.close()
    }

    @Test fun anHttpsBaseIsNotRedirectedOrPagedDownToAListedHttpHost() = runTest {
        // Redirect: the https -> http downgrade is refused before the hop is sent.
        val sent = mutableListOf<String>()
        val c = client("https://$dev", setOf(dev), MockEngine { req ->
            sent += req.url.toString()
            respond("", HttpStatusCode.Found, headersOf(HttpHeaders.Location, "http://$dev:3001/12345/projects/1.json"))
        })
        assertFailsWith<BasecampException.Api> { c.forAccount("12345").projects.get(1L) }
        assertEquals(1, sent.size, sent.toString())
        assertTrue(sent.single().startsWith("https://"), sent.single())
        c.close()

        // Link: an http next on an https base is cross-origin, so never followed.
        val paged = mutableListOf<String>()
        val p = client("https://$dev", setOf(dev), MockEngine { req ->
            paged += req.url.toString()
            respond("[]", HttpStatusCode.OK, headersOf(
                HttpHeaders.ContentType to listOf("application/json"),
                "Link" to listOf("<http://$dev/12345/projects.json?page=2>; rel=\"next\""),
            ))
        })
        assertFailsWith<BasecampException> { p.forAccount("12345").projects.list() }
        assertEquals(1, paged.size, paged.toString())
        p.close()
    }

    @Test fun downloadHop2ToAListedHttpStorageHostWorksWithoutTheCredential() = runTest {
        val hops = mutableListOf<Pair<String, String?>>()
        val c = client(devBase, setOf(dev, storage), MockEngine { req ->
            hops += req.url.toString() to req.headers[HttpHeaders.Authorization]
            if (hops.size == 1) {
                respond(ByteReadChannel(""), HttpStatusCode.Found,
                    headersOf(HttpHeaders.Location, "http://$storage:3001/blob/1?sig=x"))
            } else {
                respond(ByteReadChannel("bytes"), HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, "text/plain"))
            }
        })
        val result = c.forAccount("12345").downloadURL("$devBase/12345/attachments/abc/download/f.txt")
        assertEquals("bytes", result.body.decodeToString())
        assertEquals(2, hops.size)
        assertTrue(hops[0].first.startsWith(devBase), hops.toString())
        assertEquals("Bearer secret-token", hops[0].second)
        assertEquals("http://$storage:3001/blob/1?sig=x", hops[1].first)
        assertNull(hops[1].second)
        c.close()
    }

    // A plain-http signed URL is refused before hop 2 is sent unless it is on
    // localhost, or hop 1 was itself plain http and it is on a listed
    // development host: an https hop 1 never downgrades (parity with Rust).
    private suspend fun downloadHops(base: String, location: String): Pair<Throwable?, Int> {
        var hops = 0
        val c = client(base, setOf(dev, storage), MockEngine { _ ->
            hops++
            if (hops == 1) {
                respond(ByteReadChannel(""), HttpStatusCode.Found, headersOf(HttpHeaders.Location, location))
            } else {
                respond(ByteReadChannel("bytes"), HttpStatusCode.OK)
            }
        })
        val error = runCatching { c.forAccount("12345").downloadURL("$base/12345/attachments/abc/download/f.txt") }
            .exceptionOrNull()
        c.close()
        return error to hops
    }

    private suspend fun assertHop2Refused(base: String, location: String) {
        val (error, hops) = downloadHops(base, location)
        val usage = assertIs<BasecampException.Usage>(error, "$base -> $location")
        assertTrue(usage.message!!.contains("insecure origin"), usage.message)
        assertFalse(usage.message!!.contains("sig=") || usage.message!!.contains("/blob"), usage.message)
        assertEquals(1, hops, "hop 2 must not be sent")
    }

    private suspend fun assertHop2Sent(base: String, location: String) {
        val (error, hops) = downloadHops(base, location)
        assertNull(error, "$base -> $location")
        assertEquals(2, hops)
    }

    @Test fun downloadHop2RefusesHttpStorageAfterAnHttpsHop1() = runTest {
        assertHop2Refused("https://3.basecampapi.com", "http://storage.example.com/blob/1?sig=x")
    }

    @Test fun downloadHop2RefusesAListedHttpHostAfterAnHttpsHop1() = runTest {
        assertHop2Refused("https://3.basecampapi.com", "http://$storage:3001/blob/1?sig=x")
    }

    @Test fun downloadHop2RefusesAnUnlistedHttpHostAfterAPlainHttpHop1() = runTest {
        assertHop2Refused(devBase, "http://storage.example.com/blob/1?sig=x")
    }

    @Test fun downloadHop2AllowsLocalhostAfterAnHttpsHop1() = runTest {
        assertHop2Sent("https://3.basecampapi.com", "http://localhost:9/blob/1?sig=x")
    }

    @Test fun downloadHop2AllowsHttpsAfterAnHttpsHop1() = runTest {
        assertHop2Sent("https://3.basecampapi.com", "https://storage.example.com/blob/1?sig=x")
    }

    // The public check (BasecampConfig.developmentHttpHostRefusal) is the one
    // the constructor applies, so an app filtering its candidates with it can
    // never fail construction.

    @Test fun theCheckAcceptsBareHostsAndRefusesEachMalformedClass() {
        for (good in listOf(dev, dev.uppercase(), "192.168.1.5", "localhost", "dev.example.test")) {
            assertNull(BasecampConfig.developmentHttpHostRefusal(good), good)
        }
        for (bad in listOf(
            "", " ", "http://$dev", "$dev:3001", "$dev/path", "user@$dev", "*.nip.io", "$dev?x", "$dev#f", "[::1]",
            "$dev\\evil", "a b.test",
        )) {
            val refusal = BasecampConfig.developmentHttpHostRefusal(bad)
            assertNotNull(refusal, "entry \"$bad\"")
            assertEquals(bad, refusal.entry)
            assertTrue(refusal.reason.isNotBlank(), refusal.toString())
            assertEquals("\"$bad\": ${refusal.reason}", refusal.toString())
        }
        assertEquals(
            BasecampConfig.Refusal("*", "must be a bare host (no scheme, port, path, userinfo or wildcard)"),
            BasecampConfig.developmentHttpHostRefusal("*"),
        )
    }

    @Test fun theConstructorRefusesAnEntryExactlyWhenTheCheckDoes() {
        val table = listOf(
            dev, dev.uppercase(), "3.BaseCamp.10.0.1.1.nip.io", "192.168.1.5", "localhost", "dev.example.test",
            "", " ", "\t", " $dev", "$dev ", "http://$dev", "https://$dev", "$dev:3001", "$dev:", "$dev/", "$dev/path",
            "user@$dev", "user:pw@$dev", "*", "*.nip.io", "$dev?x", "$dev#f", "$dev%20", "[::1]", "::1", "$dev\\evil",
            "bücher.test", "xn--bcher-kva.test", "dev\u007f.test", "a..b", ".", "-",
        )
        for (entry in table) {
            val refusal = BasecampConfig.developmentHttpHostRefusal(entry)
            val failure = runCatching { BasecampConfig(developmentHttpHosts = setOf(entry)) }.exceptionOrNull()
            assertEquals(refusal != null, failure != null, "entry \"$entry\": check $refusal, constructor $failure")
            if (failure != null) {
                assertIs<IllegalArgumentException>(failure)
                assertEquals("developmentHttpHosts entry ${refusal!!.reason}: \"$entry\"", failure.message)
            }
        }
    }
}
