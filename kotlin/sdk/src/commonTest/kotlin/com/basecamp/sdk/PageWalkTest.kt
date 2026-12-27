package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.generated.services.CreateProjectBody
import io.ktor.client.engine.mock.respond
import io.ktor.http.Headers
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpMethod
import io.ktor.http.headersOf
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC.md §13 "Page walks": observePages' cache pass never joins two reads. */
class PageWalkTest {

    private val base = "https://3.basecampapi.com"
    private val json = headersOf(HttpHeaders.ContentType, "application/json")

    private fun pageUrl(k: Int) = if (k == 1) "$base/12345/projects.json" else "$base/12345/projects.json?page=$k"

    /**
     * A paginated projects list whose every page names its [generation]
     * ("A1", "A2"…), [pages] long. A page in [failing] answers 503; one in
     * [hold] waits for cancellation. Each page has an ETag of its generation,
     * and a GET carrying it is answered 304.
     */
    private inner class ListOrigin {
        var generation = "A"
        var pages = 2
        var failing = setOf<Int>()
        var hold = setOf<Int>()
        val started = CompletableDeferred<Unit>()

        suspend fun send(request: ExecutorRequest): ExecutorResponse {
            val k = request.url.substringAfter("?page=", "1").toInt()
            if (k in hold) {
                started.complete(Unit)
                awaitCancellation()
            }
            if (k in failing) return ExecutorResponse(503, json, "{}".encodeToByteArray())
            val etag = "\"$generation-$k\""
            val headers = Headers.build {
                appendAll(json)
                append("ETag", etag)
                if (k < pages) append("Link", "<${pageUrl(k + 1)}>; rel=\"next\"")
            }
            if (request.headers["If-None-Match"] == etag) return ExecutorResponse(304, headers)
            val body = """[{"id":$k,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
                """"updated_at":"2025-01-01T00:00:00Z","name":"$generation$k","url":"https://x/$k.json","app_url":"https://x/$k","people":{"team":{"count":0,"sample":[]}}}]"""
            return ExecutorResponse(200, headers, body.encodeToByteArray())
        }
    }

    private fun client(executor: RequestExecutor, maxPages: Int = 10) = testBasecampClient {
        this.executor = executor
        this.maxPages = maxPages
    }

    private fun BasecampClient.observeProjects() =
        observePages { continuation, o -> forAccount("12345").projects.listPage(continuation = continuation, requestOptions = o) }

    /** Each emission's page names, joined. */
    private fun names(seen: ObservedPages<com.basecamp.sdk.generated.models.Project>) =
        seen.pages.flatMap { page -> page.items.map { it.name } }

    /** Every emission of one observePages, and what ended it (null when it completed). */
    private suspend fun BasecampClient.observeAll(): Pair<List<ObservedPages<com.basecamp.sdk.generated.models.Project>>, Throwable?> {
        val seen = mutableListOf<ObservedPages<com.basecamp.sdk.generated.models.Project>>()
        val error = try {
            observeProjects().collect { seen.add(it) }
            null
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            e
        }
        return seen to error
    }

    /**
     * Walk A stores a two-page list; walk B fails at page 2 (503). The next
     * cache emission is what [store] makes of that.
     */
    private suspend fun tornList(store: RequestExecutor, origin: ListOrigin): ObservedPages<com.basecamp.sdk.generated.models.Project> {
        val c = client(store)
        val (first, firstError) = c.observeAll()
        assertNull(firstError)
        assertEquals(listOf("A1", "A2"), names(first.last()))
        origin.generation = "B"
        origin.failing = setOf(2)
        val (_, failed) = c.observeAll()
        assertTrue(failed is BasecampException.Api && failed.httpStatus == 503, "walk B failed at page 2: $failed")
        origin.failing = emptySet()
        return c.observeProjects().first().also { assertEquals(ObservedSource.Cache, it.source) }
    }

    // -- (a), (b): a failed walk never leaves a torn join --

    @Test
    fun aCacheEmissionNeverJoinsANewFirstPageToAnOldSecondPage() = runTest {
        // An executor that stores by URL and keeps no tags: the store holds
        // B1 beside A2 after walk B failed. Joined, they would repeat or drop
        // rows and A2's missing next would call the join complete.
        val origin = ListOrigin()
        val cached = tornList(TaggingStore(tags = false, send = origin::send), origin)
        assertNotEquals(listOf("B1", "A2"), names(cached))
        assertEquals(listOf("B1"), names(cached), "an untagged store's cache emission holds the first page alone")
        assertFalse(cached.complete)
    }

    @Test
    fun aTaggingStoreShowsTheNewestReadUpToThePageItDidNotRewrite() = runTest {
        val origin = ListOrigin()
        val cached = tornList(TaggingStore(send = origin::send), origin)
        assertEquals(listOf("B1"), names(cached))
        assertFalse(cached.complete, "B1 links to a page B never stored: not complete")
    }

    @Test
    fun aStagingStoreShowsTheLastFinishedWalkWhole() = runTest {
        val origin = ListOrigin()
        val store = StagingStore(send = origin::send)
        val cached = tornList(store, origin)
        assertEquals(listOf("A1", "A2"), names(cached))
        assertTrue(cached.complete)
        val walks = store.calls.map { it.substringAfter(' ') }.distinct()
        assertEquals(listOf("begin ${walks[0]}", "commit ${walks[0]}", "begin ${walks[1]}", "abandon ${walks[1]}"), store.calls)
    }

    @Test
    fun aCachePassReadsNoSecondPageAfterAnUntaggedFirst() = runTest {
        val origin = ListOrigin()
        val store = TaggingStore(tags = false, send = origin::send)
        val c = client(store)
        c.observeAll()
        val before = store.requests.size
        assertEquals(listOf("A1"), names(c.observeProjects().first()))
        val cacheReads = store.requests.drop(before).filter { it.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly }
        assertEquals(listOf(pageUrl(1)), cacheReads.map { it.url })
    }

    // -- (c): a maxPages-truncated walk --

    @Test
    fun aTruncatedWalkIsNeverJoinedToTheOldPageAfterIt() = runTest {
        for (store in listOf<(ListOrigin) -> RequestExecutor>(
            { TaggingStore(send = it::send) },
            { StagingStore(send = it::send) },
        )) {
            val origin = ListOrigin().apply { pages = 3 }
            val executor = store(origin)
            client(executor, maxPages = 3).observeAll().let { (seen, _) -> assertEquals(listOf("A1", "A2", "A3"), names(seen.last())) }
            origin.generation = "B"
            val (truncated, _) = client(executor, maxPages = 1).observeAll()
            assertEquals(listOf("B1"), names(truncated.last()))
            assertFalse(truncated.last().complete)
            val cached = client(executor, maxPages = 3).observeProjects().first()
            assertEquals(ObservedSource.Cache, cached.source)
            assertEquals(listOf("B1"), names(cached), "${executor::class.simpleName}")
            assertFalse(cached.complete)
        }
    }

    // -- (d): finishWalk exactly once --

    @Test
    fun cancellingTheNetworkWalkAbandonsItOnce() = runTest {
        val origin = ListOrigin().apply { hold = setOf(2) }
        val store = StagingStore(send = origin::send)
        val job = launch { client(store).observeProjects().collect { } }
        origin.started.await()
        job.cancelAndJoin()
        val id = store.calls.first().substringAfter(' ')
        assertEquals(listOf("begin $id", "abandon $id"), store.calls)
        assertTrue(store.live.isEmpty(), "the abandoned walk's page 1 was never written")
    }

    @Test
    fun aFailedWalkIsAbandonedOnceAndACompletedOneCommittedOnceBeforeItsEmission() = runTest {
        val origin = ListOrigin().apply { failing = setOf(2) }
        val store = StagingStore(send = origin::send)
        client(store).observeAll()
        assertEquals(2, store.calls.size)
        assertTrue(store.calls[1].startsWith("abandon "))
        origin.failing = emptySet()
        store.calls.clear()
        var callsAtEmission: List<String>? = null
        // A collector that fails on the network emission: the walk was already
        // committed, and is not abandoned too.
        val boom = IllegalStateException("collector")
        val e = assertFailsWith<IllegalStateException> {
            client(store).observeProjects().collect {
                if (it.source == ObservedSource.Network) {
                    callsAtEmission = store.calls.toList()
                    throw boom
                }
            }
        }
        assertEquals(boom, e)
        val id = store.calls.first().substringAfter(' ')
        assertEquals(listOf("begin $id", "commit $id"), callsAtEmission)
        assertEquals(listOf("begin $id", "commit $id"), store.calls)
    }

    @Test
    fun aStagingExecutorThatThrowsIsIgnoredAndStillFinishedOnce() = runTest {
        val origin = ListOrigin()
        val calls = mutableListOf<String>()
        val executor = object : RequestExecutor, PageWalkStaging {
            override suspend fun execute(request: ExecutorRequest) = origin.send(request)
            override suspend fun beginWalk(id: String) {
                calls.add("begin")
                error("begin")
            }
            override suspend fun finishWalk(id: String, commit: Boolean) {
                calls.add("finish $commit")
                error("finish")
            }
        }
        val (seen, error) = client(executor).observeAll()
        assertNull(error)
        assertEquals(listOf("A1", "A2"), names(seen.last()))
        assertEquals(listOf("begin", "finish true"), calls)
    }

    /** A staging executor whose finishWalk suspends before it records: only NonCancellable lets a cancelled walk's abandon through. */
    private class SuspendingStaging(private val origin: ListOrigin) : RequestExecutor, PageWalkStaging {
        val calls = mutableListOf<String>()
        override suspend fun execute(request: ExecutorRequest) = origin.send(request)
        override suspend fun beginWalk(id: String) {
            calls.add("begin")
        }
        override suspend fun finishWalk(id: String, commit: Boolean) {
            kotlinx.coroutines.yield()
            calls.add(if (commit) "commit" else "abandon")
        }
    }

    @Test
    fun aCancelledWalkIsAbandonedEvenWhenFinishWalkSuspends() = runTest {
        for (read in listOf<suspend (BasecampClient) -> Unit>(
            { c -> c.observeProjects().collect { } },
            { c -> c.forAccount("12345").projects.list() },
        )) {
            val origin = ListOrigin().apply { hold = setOf(2) }
            val executor = SuspendingStaging(origin)
            val job = launch { read(client(executor)) }
            origin.started.await()
            job.cancelAndJoin()
            assertEquals(listOf("begin", "abandon"), executor.calls)
        }
    }

    @Test
    fun aCancellationDuringTheCommitDoesNotCutItOff() = runTest {
        val origin = ListOrigin()
        val calls = mutableListOf<String>()
        val committing = kotlinx.coroutines.CompletableDeferred<Unit>()
        val release = kotlinx.coroutines.CompletableDeferred<Unit>()
        val executor = object : RequestExecutor, PageWalkStaging {
            override suspend fun execute(request: ExecutorRequest) = origin.send(request)
            override suspend fun beginWalk(id: String) {
                calls.add("begin")
            }
            override suspend fun finishWalk(id: String, commit: Boolean) {
                committing.complete(Unit)
                release.await()
                calls.add("finish $commit")
            }
        }
        val job = launch { client(executor).observeProjects().collect { } }
        committing.await()
        job.cancel()
        release.complete(Unit)
        job.join()
        assertEquals(listOf("begin", "finish true"), calls)
    }

    @Test
    fun aWalkReachesTheKtorRequestBeneathAWrappedDefaultExecutor() = runTest {
        val seen = mutableListOf<PageWalk?>()
        val stack = DefaultExecutor {
            accessToken("t")
            baseUrl = base
            engine = io.ktor.client.engine.mock.MockEngine { request ->
                seen.add(request.attributes.getOrNull(PageWalk.Key))
                val k = request.url.parameters["page"]?.toInt() ?: 1
                val headers = Headers.build { appendAll(json); if (k < 2) append("Link", "<${pageUrl(2)}>; rel=\"next\"") }
                respond("[]", io.ktor.http.HttpStatusCode.OK, headers)
            }
        }
        stack.use { client(RequestExecutor { stack.execute(it) }).forAccount("12345").projects.list() }
        assertEquals(listOf(1, 2), seen.map { it?.page })
    }

    // -- (g): notModified --

    @Test
    fun notModifiedNeedsACacheEmissionOfAsManyPages() = runTest {
        // Every network page revalidates (304) in both stores; only the one
        // whose cache emission held both pages may call the walk unchanged.
        for ((tags, expected) in listOf(true to true, false to false)) {
            val origin = ListOrigin()
            val c = client(TaggingStore(tags = tags, send = origin::send))
            c.observeAll()
            val (seen, _) = c.observeAll()
            assertEquals(listOf(ObservedSource.Cache, ObservedSource.Network), seen.map { it.source })
            assertEquals(if (tags) 2 else 1, seen[0].pages.size)
            assertEquals(listOf(false, expected), seen.map { it.notModified }, "tags=$tags")
        }
    }

    // -- What carries a PageWalk --

    @Test
    fun theNetworkPassCarriesOneWalkPageByPageAndTheCachePassNone() = runTest {
        val origin = ListOrigin()
        val store = TaggingStore(send = origin::send)
        val c = client(store)
        c.observeAll()
        c.observeAll()
        val walks = store.requests.map { it.url to it.requestOptions[PageWalk.Key] }
        val cacheOnly = store.requests.filter { it.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly }
        assertTrue(cacheOnly.isNotEmpty())
        assertTrue(cacheOnly.all { it.requestOptions[PageWalk.Key] == null }, "the cache pass carries no walk")
        val network = walks.filter { it.second != null }
        assertEquals(4, network.size)
        assertEquals(listOf(1, 2, 1, 2), network.map { it.second!!.page })
        assertEquals(listOf(pageUrl(1), pageUrl(2), pageUrl(1), pageUrl(2)), network.map { it.first })
        assertEquals(network[0].second!!.id, network[1].second!!.id)
        assertNotEquals(network[0].second!!.id, network[2].second!!.id)
        assertEquals("${network[1].second!!.id}/2", network[1].second!!.tag)
        assertFalse('/' in network[0].second!!.id)
    }

    @Test
    fun aCallerSetPageWalkNeverReachesTheExecutor() = runTest {
        val origin = ListOrigin()
        val store = TaggingStore(send = { r ->
            if (r.method == HttpMethod.Get) {
                if ("/projects/7" in r.url) {
                    ExecutorResponse(200, json, PROJECT.encodeToByteArray())
                } else {
                    origin.send(r)
                }
            } else {
                ExecutorResponse(201, json, PROJECT.encodeToByteArray())
            }
        })
        val c = client(store)
        val forged = RequestOptions.with(PageWalk.Key, PageWalk("forged", 1))
        val projects = c.forAccount("12345").projects
        projects.get(7, forged)
        projects.listPage(requestOptions = forged)
        projects.create(CreateProjectBody(name = "P"), forged)
        projects.list(options = com.basecamp.sdk.generated.services.ListProjectsOptions(maxItems = 1), requestOptions = forged)
        // Cache-only reads may miss (page 2 was never stored); what matters is what they carried.
        runCatching { projects.get(7, forged.with(CachePolicy.Key, CachePolicy.CacheOnly)) }
        runCatching { projects.list(requestOptions = forged.with(CachePolicy.Key, CachePolicy.CacheOnly)) }
        c.observe { o -> projects.get(7, o) }.toList()
        assertTrue(store.requests.isNotEmpty())
        assertTrue(store.requests.all { it.requestOptions[PageWalk.Key] == null }, store.requests.map { it.requestOptions }.toString())
        // A full list() replaces the forged walk with its own.
        store.requests.clear()
        projects.list(requestOptions = forged)
        assertTrue(store.requests.all { it.requestOptions[PageWalk.Key]?.id.let { id -> id != null && id != "forged" } })
    }

    // -- (h): a full list() is a page walk --

    @Test
    fun aFullListIsAWalkThatPrimesAWholeCacheEmissionAndKeepsItWhenTheNextFails() = runTest {
        val origin = ListOrigin()
        val store = StagingStore(send = origin::send)
        val c = client(store)
        val projects = c.forAccount("12345").projects
        assertEquals(listOf("A1", "A2"), projects.list().map { it.name })
        val walk = store.calls.first().substringAfter(' ')
        assertEquals(listOf("begin $walk", "commit $walk"), store.calls)
        assertEquals(listOf(1, 2), store.requests.map { it.requestOptions[PageWalk.Key]!!.page })

        origin.generation = "B"
        origin.failing = setOf(2)
        assertFailsWith<BasecampException.Api> { projects.list() }
        assertTrue(store.calls.last().startsWith("abandon "))

        val cached = c.observeProjects().first()
        assertEquals(ObservedSource.Cache, cached.source)
        assertEquals(listOf("A1", "A2"), names(cached))
        assertTrue(cached.complete)
    }

    @Test
    fun selectedPageMaxItemsAndCacheOnlyListsAreNotWalks() = runTest {
        val origin = ListOrigin()
        val store = StagingStore(send = origin::send)
        val projects = client(store).forAccount("12345").projects
        projects.list(options = com.basecamp.sdk.generated.services.ListProjectsOptions(maxItems = 1))
        projects.list(options = com.basecamp.sdk.generated.services.ListProjectsOptions(page = 2))
        projects.list()
        store.calls.clear()
        store.requests.clear()
        projects.list(requestOptions = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly))
        assertTrue(store.calls.isEmpty())
        assertTrue(store.requests.all { it.requestOptions[PageWalk.Key] == null })
    }

    @Test
    fun aCancelledListIsAbandonedOnce() = runTest {
        val origin = ListOrigin().apply { hold = setOf(2) }
        val store = StagingStore(send = origin::send)
        val job = launch { client(store).forAccount("12345").projects.list() }
        origin.started.await()
        job.cancelAndJoin()
        val id = store.calls.first().substringAfter(' ')
        assertEquals(listOf("begin $id", "abandon $id"), store.calls)
    }

    @Test
    fun withoutAnExecutorNothingWalks() = runTest {
        var tagged = 0
        val c = testBasecampClient {
            accessToken("t")
            baseUrl = base
            engine = io.ktor.client.engine.mock.MockEngine { request ->
                if (request.attributes.getOrNull(PageWalk.Key) != null) tagged++
                respond("[]", io.ktor.http.HttpStatusCode.OK, json)
            }
        }
        c.observeProjects().toList()
        c.forAccount("12345").projects.list(requestOptions = RequestOptions.with(PageWalk.Key, PageWalk("forged", 1)))
        assertEquals(0, tagged)
    }

    @Test
    fun aPageWalkIdNeverCarriesASlash() {
        assertFailsWith<IllegalArgumentException> { PageWalk("a/b", 1) }
        assertFailsWith<IllegalArgumentException> { PageWalk("a", 0) }
        assertEquals("a/3", PageWalk("a", 3).tag)
        assertEquals("w", PageWalk.firstPageWalkId("w/1"))
        assertNull(PageWalk.firstPageWalkId("w/2"))
        assertNull(PageWalk.firstPageWalkId(null))
        assertNull(PageWalk.firstPageWalkId("/1"))
    }

    private companion object {
        const val PROJECT = """{"id":7,"status":"active","created_at":"2025-01-01T00:00:00Z",""" +
            """"updated_at":"2025-01-01T00:00:00Z","name":"P","url":"https://x/7.json","app_url":"https://x/7","people":{"team":{"count":0,"sample":[]}}}"""
    }
}
