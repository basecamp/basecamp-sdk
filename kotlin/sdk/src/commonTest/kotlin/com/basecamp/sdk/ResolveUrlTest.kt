package com.basecamp.sdk

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respondOk
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

/** URL resolution (SPEC.md §25) beyond the shared vectors: the Kotlin surface and the development-host rule. */
class ResolveUrlTest {

    private fun account(baseUrl: String = "https://3.basecampapi.com", hosts: Set<String> = emptySet()) =
        testBasecampClient {
            accessToken("test")
            this.baseUrl = baseUrl
            developmentHttpHosts = hosts
            engine = MockEngine { respondOk("") }
        }.forAccount("1234567")

    @Test fun aResourceNamesItsReadAndItsIds() {
        val r = account().resolveUrl("https://app.basecamp.com/1234567/buckets/41/todos/1069#__recording_1071")
        r as ResolvedUrl.Resource
        assertEquals(ResourceKind.Todo, r.resource.kind)
        assertEquals("GetTodo", r.resource.operation)
        assertEquals("1234567", r.accountId)
        assertEquals(41L, r.resource.bucketId)
        assertEquals(1069L, r.resource.id("todoId"))
        assertNull(r.resource.id("bucketId"), "the bucket is not one of GetTodo's labels")
        assertNull(r.resource.date("todoId"))
        assertEquals(1071L, r.resource.anchor)
    }

    @Test fun anOccurrenceCarriesItsDateAsTheGeneratedReadTakesIt() {
        val r = account().resolveUrl("https://3.basecamp.com/1234567/buckets/1/schedule_entries/2/occurrences/20240229")
        r as ResolvedUrl.Resource
        assertEquals(ResourceKind.ScheduleEntryOccurrence, r.resource.kind)
        assertEquals(listOf(ResourceParam.Id("entryId", 2), ResourceParam.Date("date", "2024-02-29")), r.resource.params)
        assertEquals("2024-02-29", r.resource.date("date"))
    }

    @Test fun everyOutcomeIsAValue() {
        val a = account()
        assertEquals(ResolvedUrl.OtherAccount("0007654"), a.resolveUrl("https://3.basecamp.com/0007654/projects"))
        assertEquals(ResolvedUrl.Unrecognized("1234567"), a.resolveUrl("https://3.basecamp.com/1234567/projects"))
        assertEquals(ResolvedUrl.Unrecognized(null), a.resolveUrl("https://3.basecamp.com/"))
        assertEquals(ResolvedUrl.Foreign, a.resolveUrl("https://3.basecamp.com.evil.example/1234567/projects/1"))
        assertEquals(ResolvedUrl.Invalid, a.resolveUrl("https://3.basecamp.com/1234567/buckets/1/todos/2\\x"))
        assertEquals(ResolvedUrl.Invalid, a.resolveUrl("not a url"))
    }

    @Test fun aNonAsciiSchemeLookalikeIsInvalidNotFolded() {
        // U+017F (long s) folds to 's' under a case-insensitive compare.
        assertEquals(ResolvedUrl.Invalid, account().resolveUrl("http\u017F://3.basecamp.com/1234567/projects/1"))
        assertFailsWith<BasecampException.Usage> { account().resolveUrl("x", listOf("http\u017F://staging.example")) }
    }

    @Test fun aDevelopmentHostOriginResolvesOverPlainHttp() {
        val dev = "bc3.example.test"
        val a = account("http://$dev:3001", setOf(dev))
        val r = a.resolveUrl("http://$dev:3000/1234567/buckets/2000001/todos/2000002", listOf("http://$dev:3000"))
        r as ResolvedUrl.Resource
        assertEquals(ResourceKind.Todo, r.resource.kind)
        assertEquals(2000002L, r.resource.id("todoId"))
        // The base URL's own origin needs no listing.
        assertEquals(ResourceKind.Todo, (a.resolveUrl("http://$dev:3001/1234567/buckets/1/todos/2") as ResolvedUrl.Resource).resource.kind)
        assertFailsWith<BasecampException.Usage> { a.resolveUrl("x", listOf("http://other.example.test")) }
    }

    @Test fun aBadOriginThrowsBeforeTheUrlIsRead() {
        val a = account()
        for (bad in listOf("https://staging.example/path", "staging.example", "https://user@staging.example", "https://[::1]")) {
            assertFailsWith<BasecampException.Usage>(bad) { a.resolveUrl("not a url", listOf(bad)) }
        }
    }

    @Test fun aPortIsComparedByValue() {
        val r = account().resolveUrl("https://3.basecamp.com:00443/1234567/projects/9")
        assertEquals(ResourceKind.Project, (r as ResolvedUrl.Resource).resource.kind)
        assertEquals(ResolvedUrl.Foreign, account().resolveUrl("https://3.basecamp.com:4430/1234567/projects/9"))
    }

    @Test fun aBaseUrlTheGrammarRefusesContributesNoOrigin() {
        // Ktor reads ":0" as the default port; the resolver reads it as written.
        assertEquals(ResolvedUrl.Foreign, account("https://3.basecampapi.com:0").resolveUrl("https://app.basecamp.com/1234567/projects/9"))
    }

    @Test fun aBaseUrlsPathDoesNotDecideItsOrigin() {
        val r = account("https://3.basecampapi.com/caf\u00e9").resolveUrl("https://app.basecamp.com/1234567/projects/9")
        assertEquals(ResourceKind.Project, (r as ResolvedUrl.Resource).resource.kind)
    }

    @Test fun aLeapDayIsACenturyRule() {
        val a = account()
        fun occurrence(date: String) = a.resolveUrl("https://3.basecamp.com/1234567/schedule_entries/2/occurrences/$date")
        assertEquals(ResolvedUrl.Unrecognized("1234567"), occurrence("19000229"))
        assertEquals("2000-02-29", (occurrence("20000229") as ResolvedUrl.Resource).resource.date("date"))
        assertEquals("2024-02-29", (occurrence("2024-02-29") as ResolvedUrl.Resource).resource.date("date"))
        assertEquals(ResolvedUrl.Unrecognized("1234567"), occurrence("2023-02-29"))
    }

    @Test fun theKindSwitchIsExhaustiveOverTheOutcomes() {
        val label = when (val r = account().resolveUrl("https://3.basecamp.com/1234567/projects/9")) {
            is ResolvedUrl.Resource -> r.resource.kind.name
            is ResolvedUrl.OtherAccount -> "other"
            is ResolvedUrl.Unrecognized -> "unrecognized"
            ResolvedUrl.Foreign -> "foreign"
            ResolvedUrl.Invalid -> "invalid"
        }
        assertEquals("Project", label)
    }
}
