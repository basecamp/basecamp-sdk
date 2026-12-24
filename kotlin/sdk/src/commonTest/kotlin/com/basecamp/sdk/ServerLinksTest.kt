package com.basecamp.sdk

import com.basecamp.sdk.generated.bookmarks
import com.basecamp.sdk.generated.bubbleUps
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateBubbleUpBody
import com.basecamp.sdk.generated.services.UpdateSubscriptionBody
import com.basecamp.sdk.generated.subscriptions
import com.basecamp.sdk.generated.subtasks
import com.basecamp.sdk.generated.todos
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Instant

/**
 * SPEC.md §24 Server-Provided Links: the validator on its own, the generated
 * `…ByLink` siblings (one per kind) end to end through the mock transport, the
 * typed accessors on models, and the five id-addressed operations added with them.
 */
class ServerLinksTest {

    private val json = Json { ignoreUnknownKeys = true }
    private val api = "https://3.basecampapi.com"

    private fun validate(link: String, suffix: String = "my/bookmarks/*", base: String = api, account: String = "999") =
        validateLink(link, "Bookmark", suffix, base, account)

    private fun assertRefused(link: String, suffix: String = "my/bookmarks/*", base: String = api, account: String = "999") {
        val e = assertFailsWith<BasecampException.Usage>("expected $link to be refused") { validate(link, suffix, base, account) }
        assertEquals("usage", e.code)
    }

    // ---- validateLink ------------------------------------------------------

    @Test
    fun acceptsAnAbsoluteLinkOnTheBaseOriginAsGiven() {
        val link = "$api/999/my/bookmarks/BAh7--0a1b.json"
        assertEquals(link, validate(link))
    }

    @Test
    fun refusesARelativeLink() {
        assertRefused("/999/my/bookmarks/BAh7--0a1b.json")
        assertRefused("999/my/bookmarks/BAh7--0a1b.json")
        assertRefused("")
    }

    @Test
    fun refusesAnotherOrigin() {
        assertRefused("https://evil.example.com/999/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com.evil.example/999/my/bookmarks/x.json")
        assertRefused("https://4.basecampapi.com/999/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com:8443/999/my/bookmarks/x.json")
    }

    @Test
    fun refusesAnHttpDowngrade() {
        assertRefused("http://3.basecampapi.com/999/my/bookmarks/x.json")
    }

    @Test
    fun acceptsAnExplicitDefaultPortAndAnyHostCase() {
        // Same origin by RFC 6454: the default port is no port, hosts are case-insensitive.
        validate("https://3.basecampapi.com:443/999/my/bookmarks/x.json")
        validate("https://3.BasecampAPI.com/999/my/bookmarks/x.json")
    }

    @Test
    fun refusesAnotherAccount() {
        assertRefused("$api/1234/my/bookmarks/x.json")
        assertRefused("$api/9999/my/bookmarks/x.json")
        assertRefused("$api/my/bookmarks/x.json")
        assertRefused(api)
        assertRefused("$api/")
    }

    @Test
    fun refusesADotSegmentThatWouldReachAnotherAccount() {
        assertRefused("$api/999/../1234/my/bookmarks/x.json")
        assertRefused("$api/999/%2E%2E/1234/my/bookmarks/x.json")
    }

    @Test
    fun refusesAWrongSuffix() {
        // An unread link handed to a bookmark operation.
        assertRefused("$api/999/my/unreads/x.json")
        // A todo completion link handed to a subtask completion operation.
        assertRefused("$api/999/todos/1/completion.json", "subtasks/*/completion")
        assertRefused("$api/999/my/bookmarks/x/extra.json")
        assertRefused("$api/999/bubble_up.json/x", "bubble_up")
    }

    @Test
    fun starMatchesExactlyOneNonEmptySegment() {
        validate("$api/999/todos/456/completion.json", "todos/*/completion")
        assertRefused("$api/999/todos/completion.json", "todos/*/completion")
        assertRefused("$api/999/todos//completion.json", "todos/*/completion")
        assertRefused("$api/999/todos/4/5/completion.json", "todos/*/completion")
        assertRefused("$api/999/my/bookmarks/", "my/bookmarks/*")
    }

    @Test
    fun jsonIsOptionalOnTheLastSegmentOnly() {
        validate("$api/999/buckets/5/recordings/42/subscription", "subscription")
        validate("$api/999/buckets/5/recordings/42/subscription.json", "subscription")
        validate("$api/999/todos/456/completion", "todos/*/completion")
        assertRefused("$api/999/todos.json/456/completion.json", "todos/*/completion")
        assertRefused("$api/999/my.json/bookmarks/x", "my/bookmarks/*")
        assertRefused("$api/999/buckets/5/recordings/42/subscription.xml", "subscription")
    }

    @Test
    fun refusesUserinfoAQueryOrAFragment() {
        assertRefused("https://user@3.basecampapi.com/999/my/bookmarks/x.json")
        assertRefused("https://user:pw@3.basecampapi.com/999/my/bookmarks/x.json")
        assertRefused("https://@3.basecampapi.com/999/my/bookmarks/x.json")
        assertRefused("$api/999/my/bookmarks/x.json?a=1")
        assertRefused("$api/999/my/bookmarks/x.json?")
        assertRefused("$api/999/my/bookmarks/x.json#frag")
        assertRefused("$api/999/my/bookmarks/x.json#")
    }

    @Test
    fun refusesWhitespaceAndControlCharacters() {
        assertRefused("$api/999/my/bookmarks/x.json ")
        assertRefused(" $api/999/my/bookmarks/x.json")
        assertRefused("$api/999/my/bookmarks/x.json\n")
        assertRefused("$api/999/my/book marks/x.json")
        assertRefused("$api/999/my/bookmarks/x\t.json")
    }

    @Test
    fun acceptsAnEncodedSlashInsideAWildcardSegmentByteForByte() {
        // bc3's readable sgid is standard Base64; Rails writes its "/" as %2F.
        val unread = "$api/999/my/unreads/AB%2Fcd%2Bef--12.json"
        assertEquals(unread, validateLink(unread, "Unread", "my/unreads/*", api, "999"))
        val bookmark = "$api/999/my/bookmarks/AB%2fcd--12"
        assertEquals(bookmark, validate(bookmark))
        assertEquals("$api/999/my/bookmarks/AB%2Fcd--1.json", validate("$api/999/my/bookmarks/AB%2Fcd--1.json"))
    }

    @Test
    fun refusesAnEncodedSlashInAMidSuffixWildcard() {
        // Only a `*` that is the suffix's LAST segment (an sgid) may hold %2F.
        assertRefused("$api/999/todos/1%2F2/completion.json", "todos/*/completion")
        assertRefused("$api/999/subtasks/1%2f2/completion", "subtasks/*/completion")
    }

    @Test
    fun refusesAnEmptyOrDotPartBetweenEncodedSlashes() {
        for (sgid in listOf("..%2F..%2F1234%2Fx", "AB%2F%2Fcd", "%2FAB", "AB%2F", "AB%2F.%2Fcd", "AB%2F%2e%2E%2Fcd", "AB%2F.%2e")) {
            assertRefused("$api/999/my/bookmarks/$sgid.json")
            assertRefused("$api/999/my/bookmarks/$sgid")
        }
    }

    @Test
    fun theLastSegmentLosesAtMostOneJsonAndTheStemMustBeReal() {
        assertRefused("$api/999/my/bookmarks/.json.json")
        assertRefused("$api/999/buckets/5/recordings/42/subscription.json.json", "subscription")
        assertEquals("$api/999/my/bookmarks/x.json.json", validate("$api/999/my/bookmarks/x.json.json"))
    }

    @Test
    fun refusesAnEncodedSlashOutsideAWildcardSegment() {
        // The account segment.
        assertRefused("$api/999%2F1/my/bookmarks/x")
        assertRefused("$api/999%2f1/my/bookmarks/x")
        // A segment before the suffix.
        assertRefused("$api/999/buckets/5%2F6/recordings/42/subscription", "subscription")
        assertRefused("$api/999/my%2Fx/bookmarks/x.json")
        // A literal suffix segment.
        assertRefused("$api/999/todos/1/completion%2F.json", "todos/*/completion")
        assertRefused("$api/999/todos%2F/1/completion.json", "todos/*/completion")
        assertRefused("$api/999/buckets/5/recordings/42/subscription%2Fx", "subscription")
    }

    @Test
    fun refusesWhatParsersDisagreeOnBeforeParsing() {
        for (bad in listOf(" ", "\t", "\r", "\n", "\u0000", "\u001f", "\u007f")) {
            assertRefused("$bad$api/999/my/bookmarks/x.json")
            assertRefused("$api/999/my/bookmarks/x.json$bad")
            assertRefused("$api/999/my/bookmarks/x$bad.json")
        }
        // Non-ASCII, anywhere.
        assertRefused("$api/999/my/bookmarks/caf\u00e9.json")
        assertRefused("https://3.basecampapi\u3002com/999/my/bookmarks/x.json")
        // A backslash before the path.
        assertRefused("$api\\1234/999/my/bookmarks/x.json")
        assertRefused("$api:443\\/999/my/bookmarks/x.json")
        // A `%` not followed by two hex digits.
        assertRefused("$api/999/my/bookmarks/a%zzb.json")
        assertRefused("$api/999/my/bookmarks/a%4.json")
        assertRefused("$api/999/my/bookmarks/a%.json")
    }

    @Test
    fun refusesAWrittenPortThatIsNotPlainDecimalOrIsZero() {
        // Ktor reads ":0" as the default port, so it would pass the origin check.
        assertRefused("https://3.basecampapi.com:0/999/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com:+443/999/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com:/999/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com:44x/999/my/bookmarks/x.json")
        // On the app host too, which step 2 would otherwise rewrite.
        assertRefused("https://3.basecamp.com:0/999/my/bookmarks/x.json")
        assertRefused("https://3.basecamp.com:+443/999/my/bookmarks/x.json")
        // A plain decimal default port is the same origin.
        assertEquals("$api/999/my/bookmarks/x.json", validate("https://3.basecampapi.com:443/999/my/bookmarks/x.json"))
    }

    @Test
    fun theRequestGoesToTheConfiguredOriginWithThePathAsWritten() {
        assertEquals("$api/999/my/bookmarks/AB%2Fx.json", validate("HTTPS://3.BasecampAPI.COM/999/my/bookmarks/AB%2Fx.json"))
        assertEquals("$api/999/my/bookmarks/x", validate("https://3.basecampapi.com:443/999/my/bookmarks/x"))
        val local = "http://localhost:3000"
        assertEquals("$local/999/my/bookmarks/x", validate("HTTP://LOCALHOST:3000/999/my/bookmarks/x", base = local))
    }

    @Test
    fun aRefusalNeverCarriesUserinfoAQueryOrAFragment() = runTest {
        val h = harness()
        val secret = "s3cr3t"
        val links = listOf(
            "https://user:$secret@3.basecampapi.com/999/my/bookmarks/x.json",
            "$api/999/my/bookmarks/x.json?token=$secret",
            "$api/999/my/bookmarks/x.json#$secret",
            "https://$secret@evil.example/999/my/bookmarks/x.json",
            "https://u:$secret\\@3.basecampapi.com/999/my/bookmarks/x.json",
            " https://u:$secret@3.basecampapi.com/999/my/bookmarks/x.json?t=$secret",
        )
        for (link in links) {
            val e = assertFailsWith<BasecampException.Usage>(link) { h.account.bookmarks.deleteBookmarkByLink(BookmarkLink(link)) }
            assertEquals("usage", e.code)
            var cause: Throwable? = e
            while (cause != null) {
                assertTrue(secret !in cause.toString() && secret !in (cause.message ?: ""), "secret leaked for $link: $cause")
                cause = cause.cause
            }
        }
        assertEquals(emptyList(), h.seen)
        h.client.close()
    }

    @Test
    fun refusesAnEncodedBackslashInAnySegment() {
        assertRefused("$api/999/my/bookmarks/AB%5Ccd")
        assertRefused("$api/999/my/bookmarks/AB%5ccd.json")
        assertRefused("$api/999/my%5C/bookmarks/x.json")
    }

    @Test
    fun anEncodedSlashReachesTheEngineUndecodedAndNotReencoded() = runTest {
        val h = harness(HttpStatusCode.OK to "")
        h.account.myNotifications.markReadableReadByLink(UnreadLink("$api/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"))
        assertEquals(listOf("/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"), h.seen.map { it.path })
        h.client.close()
    }

    @Test
    fun refusesEmptyDotAndBackslashSegmentsAsWritten() {
        assertRefused("$api/999/my/bookmarks/x.json/")
        assertRefused("$api/999//my/bookmarks/x.json")
        assertRefused("$api//999/my/bookmarks/x.json")
        for (dot in listOf(".", "..", "%2e", "%2E", "%2e%2e", ".%2E", "%2E.")) {
            assertRefused("$api/999/$dot/my/bookmarks/x.json")
        }
        // A literal backslash, which some parsers read as a separator.
        assertRefused("$api/999/my/bookmarks/a\\b.json")
        assertRefused("$api/999\\..\\1234/my/bookmarks/x.json")
        assertRefused("https://3.basecampapi.com\\@evil.example/999/my/bookmarks/x.json")
        // Other escapes are fine, and judged as written.
        assertEquals("$api/999/my/bookmarks/a%2Db.json", validate("$api/999/my/bookmarks/a%2Db.json"))
    }

    @Test
    fun theAccountSegmentNeverMatchesTheSuffix() {
        // "999" is the only segment; the suffix "*" must find one AFTER it.
        assertRefused("$api/999", "*")
        validate("$api/999/x.json", "*")
    }

    @Test
    fun aLastSegmentOfJsonAloneMatchesNothing() {
        assertRefused("$api/999/my/bookmarks/.json")
        // In a middle `*` too (conformance: "a wildcard segment that is only the extension is refused").
        assertRefused("$api/999/todos/.json/completion.json", "todos/*/completion")
    }

    @Test
    fun theAppHostIsRewrittenToTheApiOrigin() {
        assertEquals(
            "$api/999/buckets/5/recordings/42/subscription",
            validate("https://3.basecamp.com/999/buckets/5/recordings/42/subscription", "subscription"),
        )
        assertEquals(
            "$api/999/my/bookmarks/BAh7--0a1b",
            validate("https://3.basecamp.com:443/999/my/bookmarks/BAh7--0a1b"),
        )
        for (host in listOf("app.basecamp.com", "api.basecamp.com")) {
            assertEquals("$api/999/my/bookmarks/BAh7--0a1b", validate("https://$host/999/my/bookmarks/BAh7--0a1b"))
        }
        // The rewrite does not bypass the other checks.
        assertRefused("https://3.basecamp.com/1234/my/bookmarks/x")
        assertRefused("https://3.basecamp.com/999/my/unreads/x")
    }

    @Test
    fun onlyTheOriginsTheBaseUrlImpliesAreTaken() {
        assertRefused("https://app.basecamp.com:8443/999/my/bookmarks/x")
        assertRefused("https://app.basecamp.com./999/my/bookmarks/x")
        assertRefused("https://evil.basecamp.com/999/my/bookmarks/x")
        assertRefused("http://3.basecamp.com/999/my/bookmarks/x")
        assertRefused("https://4.basecamp.com/999/my/bookmarks/x")
        assertRefused("https://basecamp.com/999/my/bookmarks/x")
    }

    @Test
    fun aLocalhostBaseHasNoAppOriginAndNoLooseOrigin() {
        val base = "http://localhost:3000"
        assertEquals("$base/999/stars.json", validate("$base/999/stars.json", "stars", base))
        // accountUrl() lets any localhost URL through; links do not.
        assertRefused("http://localhost:4000/999/stars.json", "stars", base)
        assertRefused("http://127.0.0.1:3000/999/stars.json", "stars", base)
        assertRefused("https://3.basecamp.com/999/stars.json", "stars", base)
    }

    // ---- link siblings, end to end ----------------------------------------

    private class Recorder : BasecampHooks {
        val started = mutableListOf<OperationInfo>()
        val ended = mutableListOf<Pair<OperationInfo, OperationResult>>()
        val requests = mutableListOf<RequestInfo>()
        override fun onOperationStart(info: OperationInfo) { started += info }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { ended += info to result }
        override fun onRequestStart(info: RequestInfo) { requests += info }
    }

    private data class Seen(val method: HttpMethod, val url: String, val body: String, val auth: String?, val path: String)

    private class Harness(val responses: List<Pair<HttpStatusCode, String>>) {
        val seen = mutableListOf<Seen>()
        val hooks = Recorder()
        val client = testBasecampClient {
            accessToken("test-token")
            hooks = this@Harness.hooks
            engine = MockEngine { request ->
                seen += Seen(request.method, request.url.toString(), request.body.toByteArray().decodeToString(), request.headers["Authorization"], request.url.encodedPath)
                val (status, content) = responses[minOf(seen.size - 1, responses.size - 1)]
                respond(content, status, headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()))
            }
        }
        val account = client.forAccount("999")
    }

    private fun harness(vararg responses: Pair<HttpStatusCode, String>) =
        Harness(responses.toList().ifEmpty { listOf(HttpStatusCode.NoContent to "") })

    private fun assertOneOperation(h: Harness, operation: String, service: String) {
        assertEquals(listOf(operation), h.hooks.started.map { it.operation })
        assertEquals(service, h.hooks.started.single().service)
        assertEquals(listOf(operation), h.hooks.ended.map { it.first.operation })
        assertNull(h.hooks.ended.single().second.error)
    }

    @Test
    fun bookmarkGetSendsGetToTheLinkVerbatimAndDecodes() = runTest {
        val h = harness(HttpStatusCode.OK to """{"bookmarked": true}""")
        val link = "$api/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json"
        val status = h.account.bookmarks.getBookmarkByLink(BookmarkLink(link))
        assertEquals(true, status.bookmarked)
        assertEquals(listOf(Seen(HttpMethod.Get, link, "", "Bearer test-token", "/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json")), h.seen)
        assertOneOperation(h, "GetBookmark", "Bookmarks")
        assertEquals("bookmark", h.hooks.started.single().resourceType)
        assertEquals(false, h.hooks.started.single().isMutation)
        h.client.close()
    }

    @Test
    fun bookmarkPutAndDeleteGoToTheSameLink() = runTest {
        val h = harness()
        val link = BookmarkLink("$api/999/my/bookmarks/BAh7--0a1b2c")
        h.account.bookmarks.bookmarkReadableByLink(link)
        h.account.bookmarks.deleteBookmarkByLink(link)
        assertEquals(listOf(HttpMethod.Put, HttpMethod.Delete), h.seen.map { it.method })
        assertEquals(listOf(link.url, link.url), h.seen.map { it.url })
        assertEquals(listOf("BookmarkReadable", "DeleteBookmark"), h.hooks.started.map { it.operation })
        h.client.close()
    }

    @Test
    fun unreadPostAndDeleteMarkUnreadAndRead() = runTest {
        val h = harness(HttpStatusCode.OK to "")
        val link = UnreadLink("$api/999/my/unreads/BAh7--9f8e.json")
        h.account.myNotifications.markReadableUnreadByLink(link)
        h.account.myNotifications.markReadableReadByLink(link)
        assertEquals(listOf(HttpMethod.Post, HttpMethod.Delete), h.seen.map { it.method })
        assertEquals(listOf(link.url, link.url), h.seen.map { it.url })
        assertEquals(listOf("MarkReadableUnread", "MarkReadableRead"), h.hooks.started.map { it.operation })
        h.client.close()
    }

    @Test
    fun bubbleUpGetDecodesTheStatus() = runTest {
        val h = harness(HttpStatusCode.OK to """{"bubbled": true, "bubble_up_at": null}""")
        val link = BubbleUpLink("$api/999/buckets/5/recordings/42/bubble_up.json")
        val status = h.account.bubbleUps.getBubbleUpByLink(link)
        assertTrue(status.bubbled)
        assertNull(status.bubbleUpAt)
        assertEquals(listOf(HttpMethod.Get), h.seen.map { it.method })
        assertEquals(listOf(link.url), h.seen.map { it.url })
        assertOneOperation(h, "GetBubbleUp", "BubbleUps")
        h.client.close()
    }

    @Test
    fun bubbleUpPostsTheOperationBody() = runTest {
        val h = harness()
        val link = BubbleUpLink("$api/999/my/readings/77/bubble_up.json")
        h.account.bubbleUps.createBubbleUpByLink(link, CreateBubbleUpBody(at = "tomorrow"))
        h.account.bubbleUps.deleteBubbleUpByLink(link)
        assertEquals(HttpMethod.Post, h.seen[0].method)
        assertEquals(link.url, h.seen[0].url)
        assertEquals(mapOf("at" to JsonPrimitive("tomorrow")), json.parseToJsonElement(h.seen[0].body).jsonObject.toMap())
        assertEquals(HttpMethod.Delete, h.seen[1].method)
        assertEquals(listOf("CreateBubbleUp", "DeleteBubbleUp"), h.hooks.started.map { it.operation })
        h.client.close()
    }

    @Test
    fun starPostAndDeleteStarAndUnstar() = runTest {
        val h = harness()
        val link = Project(id = 5, status = ProjectStatus.ACTIVE, createdAt = Instant.parse("2026-01-01T00:00:00Z"), updatedAt = Instant.parse("2026-01-01T00:00:00Z"), name = "P", url = "u", appUrl = "a", people = ProjectPeople(ProjectTeam(count = 0, sample = emptyList())), starUrl = "$api/999/buckets/5/stars.json").starLink!!
        h.account.projects.starBucketByLink(link)
        h.account.projects.unstarBucketByLink(link)
        assertEquals(listOf(HttpMethod.Post, HttpMethod.Delete), h.seen.map { it.method })
        assertEquals(listOf(link.url, link.url), h.seen.map { it.url })
        assertEquals(listOf("StarBucket", "UnstarBucket"), h.hooks.started.map { it.operation })
        h.client.close()
    }

    @Test
    fun subscriptionCoversAllFourMethodsAndDecodes() = runTest {
        val sub = """{"subscribed": true, "count": 1, "url": "$api/999/buckets/5/recordings/42/subscription.json", "subscribers": []}"""
        val h = harness(HttpStatusCode.OK to sub)
        val link = SubscriptionLink("$api/999/buckets/5/recordings/42/subscription")
        val got = h.account.subscriptions.getByLink(link)
        assertEquals(link.url + ".json", got.subscriptionLink.url)
        h.account.subscriptions.subscribeByLink(link)
        h.account.subscriptions.updateByLink(link, UpdateSubscriptionBody(subscriptions = listOf(1L)))
        h.account.subscriptions.unsubscribeByLink(link)
        assertEquals(listOf(HttpMethod.Get, HttpMethod.Post, HttpMethod.Put, HttpMethod.Delete), h.seen.map { it.method })
        assertTrue(h.seen.all { it.url == link.url })
        assertEquals(mapOf("subscriptions" to kotlinx.serialization.json.JsonArray(listOf(JsonPrimitive(1L)))), json.parseToJsonElement(h.seen[2].body).jsonObject.toMap())
        assertEquals(listOf("GetSubscription", "Subscribe", "UpdateSubscription", "Unsubscribe"), h.hooks.started.map { it.operation })
        h.client.close()
    }

    @Test
    fun todoAndSubtaskCompletionAreDistinctKinds() = runTest {
        val h = harness()
        h.account.todos.completeByLink(TodoCompletionLink("$api/999/todos/456/completion.json"))
        h.account.todos.uncompleteByLink(TodoCompletionLink("$api/999/todos/456/completion.json"))
        h.account.subtasks.completeByLink(SubtaskCompletionLink("$api/999/subtasks/9/completion.json"))
        h.account.subtasks.uncompleteByLink(SubtaskCompletionLink("$api/999/subtasks/9/completion.json"))
        assertEquals(listOf("CompleteTodo", "UncompleteTodo", "CompleteSubtask", "UncompleteSubtask"), h.hooks.started.map { it.operation })
        // A to-do's completion link under the subtask kind is refused by its path.
        assertFailsWith<BasecampException.Usage> {
            h.account.subtasks.completeByLink(SubtaskCompletionLink("$api/999/todos/456/completion.json"))
        }
        assertEquals(4, h.seen.size)
        h.client.close()
    }

    @Test
    fun anIdempotentPostRetriesA503OnTheSameLinkKeyedByTheOperation() = runTest {
        // CompleteTodo is a POST; only its metadata entry (looked up by the
        // operation id) makes it retryable, so a second attempt proves the
        // sibling keys retry by "CompleteTodo".
        val h = harness(HttpStatusCode.ServiceUnavailable to """{"error":"busy"}""", HttpStatusCode.NoContent to "")
        val link = "$api/999/todos/456/completion.json"
        h.account.todos.completeByLink(TodoCompletionLink(link))
        assertEquals(listOf(link, link), h.seen.map { it.url })
        assertEquals(listOf(HttpMethod.Post, HttpMethod.Post), h.seen.map { it.method })
        assertEquals(2, h.hooks.requests.size)
        assertOneOperation(h, "CompleteTodo", "Todos")
        h.client.close()
    }

    @Test
    fun anErrorResponseMapsLikeTheOperationAndEndsTheHook() = runTest {
        val h = harness(HttpStatusCode.NotFound to """{"error":"Not found"}""")
        val e = assertFailsWith<BasecampException.NotFound> {
            h.account.todos.completeByLink(TodoCompletionLink("$api/999/todos/456/completion.json"))
        }
        assertEquals(404, e.httpStatus)
        assertEquals(1, h.hooks.ended.size)
        assertEquals(e, h.hooks.ended.single().second.error)
        // Exactly what the id method's hooks see for the same response.
        val byId = harness(HttpStatusCode.NotFound to """{"error":"Not found"}""")
        assertFailsWith<BasecampException.NotFound> { byId.account.todos.complete(456L) }
        // The sibling has no id to report, so resourceId is null; all else matches.
        assertEquals(byId.hooks.ended.map { it.first.copy(resourceId = null) }, h.hooks.ended.map { it.first })
        byId.client.close()
        h.client.close()
    }

    @Test
    fun aRefusedLinkSendsNothingAndFiresNoHook() = runTest {
        val h = harness()
        val refused = listOf(
            suspend { h.account.bookmarks.deleteBookmarkByLink(BookmarkLink("https://evil.example.com/999/my/bookmarks/x.json")) },
            suspend { h.account.bookmarks.deleteBookmarkByLink(BookmarkLink("$api/1234/my/bookmarks/x.json")) },
            suspend { h.account.myNotifications.markReadableReadByLink(UnreadLink("$api/999/my/bookmarks/x.json")) },
            suspend { h.account.bookmarks.getBookmarkByLink(BookmarkLink("/999/my/bookmarks/x.json")); Unit },
            suspend { h.account.projects.starBucketByLink(StarLink("http://3.basecampapi.com/999/buckets/5/stars.json")) },
        )
        for (call in refused) {
            val e = assertFailsWith<BasecampException.Usage> { call() }
            assertEquals("usage", e.code)
        }
        assertEquals(emptyList(), h.seen)
        assertEquals(emptyList(), h.hooks.started)
        assertEquals(emptyList(), h.hooks.ended)
        assertEquals(emptyList(), h.hooks.requests)
        h.client.close()
    }

    @Test
    fun anAppHostLinkIsSentToTheApiHost() = runTest {
        val h = harness()
        h.account.subscriptions.unsubscribeByLink(SubscriptionLink("https://3.basecamp.com/999/buckets/5/recordings/42/subscription"))
        assertEquals("$api/999/buckets/5/recordings/42/subscription", h.seen.single().url)
        assertEquals("Bearer test-token", h.seen.single().auth)
        h.client.close()
    }

    // ---- the request executor (SPEC.md §13) -------------------------------

    /** A fake app executor: records every request it is handed and answers [status]. */
    private class FakeExecutor(val status: Int = 204, val body: String = "") : RequestExecutor {
        val requests = mutableListOf<ExecutorRequest>()
        override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
            requests += request
            return ExecutorResponse(status, headersOf(HttpHeaders.ContentType, "application/json"), body.encodeToByteArray())
        }
    }

    private fun executorClient(executor: RequestExecutor) = testBasecampClient { this.executor = executor }

    @Test
    fun aLinkSiblingsRequestOptionsReachTheExecutor() = runTest {
        val tag = io.ktor.util.AttributeKey<String>("AppTag")
        val ex = FakeExecutor(200, """{"bookmarked": true}""")
        val client = executorClient(ex)
        val link = "$api/999/my/bookmarks/BAh7--0a1b.json"
        val options = RequestOptions.Default
            .with(CachePolicy.Key, CachePolicy.CacheOnly)
            .with(tag, "v")
            .withHeader("X-Request-Tag", "t1")
        assertEquals(true, client.forAccount("999").bookmarks.getBookmarkByLink(BookmarkLink(link), options).bookmarked)

        val r = ex.requests.single()
        assertEquals(HttpMethod.Get, r.method)
        assertEquals(link, r.url)
        assertEquals("GetBookmark", r.operation.operation)
        assertEquals("v", r.requestOptions[tag])
        assertEquals(CachePolicy.CacheOnly, r.requestOptions[CachePolicy.Key])
        assertEquals("only-if-cached", r.headers[HttpHeaders.CacheControl])
        assertEquals("t1", r.headers["X-Request-Tag"])
        assertNull(r.headers[HttpHeaders.Authorization])
        client.close()
    }

    @Test
    fun aLinkSiblingReachesTheExecutorExactlyAsItsIdMethodDoes() = runTest {
        // A POST: the GET-only cache rule drops the caller's policy, and the
        // operation's own retry policy (CompleteTodo is idempotent) rides along.
        val options = RequestOptions.Default.with(CachePolicy.Key, CachePolicy.CacheOnly).withHeader("X-Request-Tag", "t")
        val byId = FakeExecutor()
        val byLink = FakeExecutor()
        val idClient = executorClient(byId)
        val linkClient = executorClient(byLink)
        idClient.forAccount("999").todos.complete(456L, options)
        linkClient.forAccount("999").todos.completeByLink(TodoCompletionLink("$api/999/todos/456/completion.json"), options)

        val a = byId.requests.single()
        val b = byLink.requests.single()
        assertEquals(a.method, b.method)
        assertEquals(a.url, b.url)
        assertEquals(a.headers.entries().map { it.key to it.value }.toSet(), b.headers.entries().map { it.key to it.value }.toSet())
        assertEquals(a.idempotent, b.idempotent)
        assertTrue(b.idempotent)
        assertEquals(a.retryPolicy.toString(), b.retryPolicy.toString())
        assertEquals(3, b.retryPolicy.maxAttempts)
        assertEquals(a.operation.copy(resourceId = null), b.operation)
        assertEquals(CachePolicy.Default, b.requestOptions[CachePolicy.Key])
        assertNull(b.headers[HttpHeaders.CacheControl])
        assertEquals("t", b.requestOptions.headers["X-Request-Tag"])
        idClient.close()
        linkClient.close()
    }

    @Test
    fun aRefusedLinkCallsTheExecutorZeroTimes() = runTest {
        val ex = FakeExecutor()
        val client = executorClient(ex)
        val account = client.forAccount("999")
        // Options an app executor would itself refuse (configure): the link's
        // refusal comes first, so the error names the link, not the options.
        val refusedOptions = RequestOptions.Default.withConfigure { }
        val calls = listOf(
            suspend { account.bookmarks.deleteBookmarkByLink(BookmarkLink("https://evil.example.com/999/my/bookmarks/x.json")) },
            suspend { account.bookmarks.getBookmarkByLink(BookmarkLink("$api/1234/my/bookmarks/x.json")); Unit },
            suspend { account.myNotifications.markReadableReadByLink(UnreadLink("$api/999/my/bookmarks/x.json")) },
            suspend { account.todos.completeByLink(TodoCompletionLink("$api/999/todos/1/completion.json?x=1")) },
            suspend { account.bookmarks.deleteBookmarkByLink(BookmarkLink("https://evil.example.com/999/my/bookmarks/x.json"), refusedOptions) },
        )
        for (call in calls) {
            val e = assertFailsWith<BasecampException.Usage> { call() }
            assertTrue(e.message!!.startsWith("Refusing ") && " link: " in e.message!!, e.message)
        }
        assertEquals(0, ex.requests.size)
        client.close()
    }

    @Test
    fun anEncodedSlashReachesTheExecutorsUrlByteForByte() = runTest {
        // links.json's sgid case: Rails writes the Base64 "/" as %2F.
        val ex = FakeExecutor(200)
        val client = executorClient(ex)
        val link = "$api/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
        client.forAccount("999").myNotifications.markReadableReadByLink(UnreadLink(link))
        assertEquals(link, ex.requests.single().url)
        client.close()
    }

    @Test
    fun anAppExecutorWrappingTheDefaultExecutorSendsAnEncodedSlashUnchanged() = runTest {
        val seen = mutableListOf<String>()
        val stack = DefaultExecutor {
            accessToken("t"); baseUrl = api
            engine = MockEngine { request ->
                seen += request.url.encodedPath
                respond("", HttpStatusCode.OK)
            }
        }
        val client = executorClient(RequestExecutor { stack.execute(it) })
        client.forAccount("999").myNotifications.markReadableReadByLink(
            UnreadLink("$api/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"),
        )
        assertEquals(listOf("/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"), seen)
        client.close(); stack.close()
    }

    // ---- models -------------------------------------------------------------

    @Test
    fun modelsExposeTypedLinksBesideTheirStrings() {
        val n = json.decodeFromString<Notification>(
            """{"id": 1, "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
               "section": "inbox", "unread_count": 0, "readable_sgid": "s", "readable_identifier": "r", "title": "T", "type": "Message", "icon_type": "message", "bucket_name": "B", "app_url": "https://3.basecamp.com/1", "subscribed": true, "creator": {"id": 1, "name": "P"},
               "unread_url": "$api/999/my/unreads/s.json", "bookmark_url": "$api/999/my/bookmarks/s.json",
               "bubble_up_url": "$api/999/my/readings/1/bubble_up.json", "subscription_url": null}"""
        )
        assertEquals(UnreadLink("$api/999/my/unreads/s.json"), n.unreadLink)
        assertEquals("$api/999/my/unreads/s.json", n.unreadUrl)
        assertEquals(BookmarkLink("$api/999/my/bookmarks/s.json"), n.bookmarkLink)
        assertEquals(BubbleUpLink("$api/999/my/readings/1/bubble_up.json"), n.bubbleUpLink)
        assertNull(n.subscriptionLink)
        // The accessor is not serialized: the model round-trips to its wire keys only.
        val back = Json.encodeToJsonElement(Notification.serializer(), n).jsonObject
        assertTrue(back.keys.none { it.endsWith("Link") || it.endsWith("_link") }, "unexpected keys: ${back.keys}")
    }

    @Test
    fun aLinkValueIsItsStringAndSerializesAsOne() {
        val link = TodoCompletionLink("$api/999/todos/1/completion.json")
        assertEquals(link.url, link.toString())
        assertEquals("\"${link.url}\"", Json.encodeToString(TodoCompletionLink.serializer(), link))
        assertEquals(link, Json.decodeFromString(TodoCompletionLink.serializer(), "\"${link.url}\""))
    }

    // ---- the five id-addressed operations added with §24 --------------------

    @Test
    fun idAddressedReadableAndStarOperationsHitTheirRoutes() = runTest {
        val h = harness()
        h.account.bookmarks.bookmarkReadable("BAh7--0a/b")
        h.account.myNotifications.markReadableUnread("BAh7--9f")
        h.account.myNotifications.markReadableRead("BAh7--9f")
        h.account.projects.starBucket(5L)
        h.account.projects.unstarBucket(5L)
        assertEquals(
            listOf(
                HttpMethod.Put to "$api/999/my/bookmarks/BAh7--0a%2Fb.json",
                HttpMethod.Post to "$api/999/my/unreads/BAh7--9f.json",
                HttpMethod.Delete to "$api/999/my/unreads/BAh7--9f.json",
                HttpMethod.Post to "$api/999/buckets/5/stars.json",
                HttpMethod.Delete to "$api/999/buckets/5/stars.json",
            ),
            h.seen.map { it.method to it.url },
        )
        assertEquals(
            listOf("BookmarkReadable", "MarkReadableUnread", "MarkReadableRead", "StarBucket", "UnstarBucket"),
            h.hooks.started.map { it.operation },
        )
        h.client.close()
    }

    @Test
    fun idAddressedReadableAndStarOperationsMapErrors() = runTest {
        val h = harness(HttpStatusCode.Forbidden to """{"error":"no"}""", HttpStatusCode.NotFound to """{"error":"gone"}""")
        assertFailsWith<BasecampException.Forbidden> { h.account.projects.starBucket(5L) }
        assertFailsWith<BasecampException.NotFound> { h.account.projects.unstarBucket(5L) }
        assertFailsWith<BasecampException.NotFound> { h.account.bookmarks.bookmarkReadable("s") }
        assertFailsWith<BasecampException.NotFound> { h.account.myNotifications.markReadableUnread("s") }
        assertFailsWith<BasecampException.NotFound> { h.account.myNotifications.markReadableRead("s") }
        h.client.close()
    }
}
