package com.basecamp.sdk

import com.basecamp.sdk.generated.services.GetTodolistOrGroupOptions
import com.basecamp.sdk.generated.services.ListTodosetTodosOptions
import com.basecamp.sdk.generated.todolists
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.generated.todosets
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.Url
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * Drives the expanded to-do list read, the to-do set read and the loose to-do
 * list through the shared `spec/fixtures` bodies, the same bytes the other SDKs
 * read. JVM-only because `commonTest` has no filesystem.
 */
class TodoReadsFixtureTest {

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    private fun fixture(path: String): String = File(repoRoot(), "spec/fixtures/$path").readText()

    private fun client(body: String, status: HttpStatusCode = HttpStatusCode.OK, seen: MutableList<Url>? = null): BasecampClient =
        testBasecampClient {
            accessToken("test-token")
            engine = MockEngine { request ->
                seen?.add(request.url)
                respond(
                    content = body,
                    status = status,
                    headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }

    @Test
    fun expandedReadSendsTheParamAndDecodesTheNestedMembers() = runTest {
        val seen = mutableListOf<Url>()
        val client = client(fixture("todolists/get-expanded.json"), seen = seen)

        val list = client.forAccount("195539477").todolists.get(1069479519, GetTodolistOrGroupOptions(expanded = true))

        assertEquals("true", seen.single().parameters["expanded"])
        assertEquals("Parts and wiring for the locator.", list.plainTextDescription)
        assertEquals(listOf(1069479520L), list.remainingTodos?.map { it.id })
        assertEquals(listOf(1069479525L), list.recentlyCompletedTodos?.map { it.id })
        val group = assertNotNull(list.groups).single()
        assertEquals(1069479600L, group.id)
        assertEquals(listOf(1069479601L), group.remainingTodos?.map { it.id })
        assertNull(group.groups)
        client.close()
    }

    @Test
    fun defaultReadSendsNoExpandedParam() = runTest {
        val seen = mutableListOf<Url>()
        val client = client(fixture("todolists/get.json"), seen = seen)

        val list = client.forAccount("195539477").todolists.get(1069479519)

        assertNull(seen.single().parameters["expanded"])
        assertNull(list.remainingTodos)
        assertNull(list.groups)
        client.close()
    }

    @Test
    fun expandedReadSurfacesNotFound() = runTest {
        val client = client("""{"error": "Not found"}""", status = HttpStatusCode.NotFound)
        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("195539477").todolists.get(999, GetTodolistOrGroupOptions(expanded = true))
        }
        client.close()
    }

    @Test
    fun todosetReadDecodesPreviewsHillChartAndAppTodoslistsUrl() = runTest {
        val client = client(fixture("todosets/get.json"))

        val todoset = client.forAccount("195539477").todosets.get(1069479338)

        assertEquals(listOf(1069479519L, 1069479530L), todoset.todolists?.map { it.id })
        assertEquals("0/3", todoset.todolists?.get(0)?.completedRatio)
        assertEquals("<div>Parts and wiring for the locator.</div>", todoset.todolists?.get(0)?.description)
        assertNull(todoset.todolists?.get(1)?.description)
        assertEquals(
            "https://3.basecampapi.com/195539477/buckets/2085958500/todosets/1069479338/hill.json",
            todoset.hillChartUrl,
        )
        assertEquals(
            "https://3.basecamp.com/195539477/buckets/2085958500/todosets/1069479338/todolists",
            todoset.appTodoslistsUrl,
        )
        @Suppress("DEPRECATION")
        assertNull(todoset.appTodolistsUrl)
        client.close()
    }

    @Test
    fun listTodosetTodosPassesStatusAndCompleted() = runTest {
        val seen = mutableListOf<Url>()
        val client = client("[" + fixture("todos/get.json") + "]", seen = seen)

        val todos = client.forAccount("195539477").todos.listTodosetTodos(
            2085958500, 1069479338, ListTodosetTodosOptions(status = "archived", completed = true),
        )

        assertEquals(listOf(1069479520L), todos.map { it.id })
        val url = seen.first()
        assertEquals("/195539477/buckets/2085958500/todosets/1069479338/todos.json", url.encodedPath)
        assertEquals("archived", url.parameters["status"])
        assertEquals("true", url.parameters["completed"])
        client.close()
    }

    @Test
    fun listTodosetTodosSurfacesNotFound() = runTest {
        val client = client("""{"error": "Not found"}""", status = HttpStatusCode.NotFound)
        assertFailsWith<BasecampException.NotFound> {
            client.forAccount("195539477").todos.listTodosetTodos(2085958500, 1069479338)
        }
        client.close()
    }
}
