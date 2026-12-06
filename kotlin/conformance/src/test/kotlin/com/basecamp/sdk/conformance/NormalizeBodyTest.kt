package com.basecamp.sdk.conformance

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * The runner unwraps a fixture's `{"projects": [...]}` for an operation that
 * responds with a list, and leaves an object response alone even when its one
 * member present is an array.
 */
class NormalizeBodyTest {
    private val walker = SchemaWalker("../openapi.json")
    private fun parse(s: String): JsonElement = Json.parseToJsonElement(s)

    @Test
    fun `a list operation's wrapped array is unwrapped`() {
        assertEquals(true, walker.respondsWithArray("ListProjects"))
        assertEquals(parse("[]"), normalizeBody(parse("""{"projects":[]}"""), 200, walker.respondsWithArray("ListProjects")))
    }

    @Test
    fun `an object response with one array member present stays an object`() {
        assertEquals(false, walker.respondsWithArray("GetNavigationPings"))
        val body = parse("""{"unreads":[]}""")
        assertEquals(body, normalizeBody(body, 200, walker.respondsWithArray("GetNavigationPings")))
    }

    @Test
    fun `an error body is never unwrapped`() {
        val body = parse("""{"payload_url":["is invalid"]}""")
        assertEquals(body, normalizeBody(body, 422, true))
    }

    @Test
    fun `an operation with no schema keeps the unwrap`() {
        assertEquals(null, walker.respondsWithArray("NoSuchOperation"))
        assertEquals(parse("[1]"), normalizeBody(parse("""{"x":[1]}"""), 200, null))
    }
}
