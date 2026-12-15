package com.basecamp.sdk

import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * A project's color, people and all_access, read from home, the project list
 * and a single project through the shared `spec/fixtures/projects` files.
 * JVM-only because `commonTest` has no filesystem.
 */
class ProjectFieldsTest {

    private fun fixture(name: String): String {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return File(requireNotNull(dir) { "could not locate repo root" }, "spec/fixtures/projects/$name").readText()
    }

    private suspend fun <T> serving(body: String, call: suspend (AccountClient) -> T): T {
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine {
                respond(body, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()))
            }
        }
        return try {
            call(client.forAccount("195539477"))
        } finally {
            client.close()
        }
    }

    private fun check(projects: List<Project>) {
        val (colored, uncolored) = projects
        checkColored(colored)
        assertNull(uncolored.color)
        assertEquals(true, uncolored.allAccess)
        assertEquals(1, uncolored.people?.team?.count)
    }

    private fun checkColored(project: Project) {
        assertEquals("blue", project.color)
        assertEquals(false, project.allAccess)
        val team = assertNotNull(project.people).team
        assertEquals(3, team.count)
        assertEquals(listOf("Annie Bryan", "Cheryl Walters", "Jared Davis"), team.sample.map { it.name })
        assertEquals(1049715938L, team.sample.first().id)
        assertEquals(
            "https://3.basecampapi.com/195539477/people/BAhpBOJkkT4=--732a71fbd28ec10d9bf4466abd3588a8bea40bdb/avatar",
            team.sample.first().avatarUrl,
        )
    }

    @Test
    fun home() = runTest {
        val body = """{"projects": ${fixture("list.json")}, "stacks": [], "ordered_root_bucket_ids": []}"""
        check(serving(body) { it.projects.home() }.projects)
    }

    @Test
    fun list() = runTest {
        check(serving(fixture("list.json")) { it.projects.list() })
    }

    @Test
    fun get() = runTest {
        checkColored(serving(fixture("get.json")) { it.projects.get(2085958499) })
    }

    @Test
    fun nullWhenNotSent() = runTest {
        val body = """{"id": 1, "status": "active", "created_at": "2022-10-28T08:23:58.169Z",
            "updated_at": "2022-10-28T08:23:58.169Z", "name": "Old", "url": "https://example.com/1.json",
            "app_url": "https://example.com/1"}"""
        val project = serving(body) { it.projects.get(1) }
        assertNull(project.color)
        assertNull(project.people)
        assertNull(project.allAccess)
    }
}
