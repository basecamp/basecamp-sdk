package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import java.nio.file.Files
import java.nio.file.Path
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC.md §17 FileCache: a directory per partition, atomic writes, corrupt = miss + delete. */
class FileCacheTest {

    private fun tempDir(): Path = Files.createTempDirectory("basecamp-filecache-test")

    private val entry = CachedResponse(
        etag = "\"v1\"",
        lastModified = "Wed, 01 Jan 2025 00:00:00 GMT",
        body = byteArrayOf(0, 1, 2, 0x7f, -1),
        headers = mapOf("Link" to listOf("<https://x/?page=2>; rel=\"next\""), "X-Total-Count" to listOf("7")),
    )

    @Test
    fun anEntryRoundTripsAtItsHashedPath() = runTest {
        val dir = tempDir()
        val store = FileCache(dir)
        assertTrue(store.persistent)
        store.set("user-1", "https://3.basecampapi.com/1/projects.json", entry)

        assertEquals(entry, store.get("user-1", "https://3.basecampapi.com/1/projects.json"))
        val file = dir.resolve(sha256Hex("user-1".encodeToByteArray()))
            .resolve(sha256Hex("https://3.basecampapi.com/1/projects.json".encodeToByteArray()))
        assertTrue(Files.isRegularFile(file))
        // No temporary file is left beside the entry.
        assertEquals(1, Files.list(file.parent).use { it.count() })
        assertNull(store.get("user-2", "https://3.basecampapi.com/1/projects.json"))
    }

    @Test
    fun clearingOnePartitionLeavesAnother() = runTest {
        val store = FileCache(tempDir())
        store.set("A", "u", entry)
        store.set("B", "u", entry)
        store.clear("A")
        assertNull(store.get("A", "u"))
        assertEquals(entry, store.get("B", "u"))
        store.remove("B", "u")
        assertNull(store.get("B", "u"))
    }

    @Test
    fun aFileThatDoesNotParseIsAMissAndIsDeleted() = runTest {
        val dir = tempDir()
        val store = FileCache(dir)
        store.set("A", "u", entry)
        val file = dir.resolve(sha256Hex("A".encodeToByteArray())).resolve(sha256Hex("u".encodeToByteArray()))
        Files.write(file, "{ half an entr".encodeToByteArray())

        assertNull(store.get("A", "u"))
        assertFalse(Files.exists(file))
    }

    @Test
    fun clearAllRemovesOnlyTheStoresOwnDirectories() = runTest {
        val dir = tempDir()
        val unrelated = Files.createDirectory(dir.resolve("app-data"))
        Files.write(unrelated.resolve("keep.txt"), "keep".encodeToByteArray())
        val store = FileCache(dir.toFile())
        store.set("A", "u", entry)
        store.set("B", "u", entry)

        store.clearAll()

        assertNull(store.get("A", "u"))
        assertNull(store.get("B", "u"))
        assertTrue(Files.exists(unrelated.resolve("keep.txt")))
    }

    @Test
    fun aClientWithAFileCacheSurvivesAcrossClientsUnderOneIdentity() = runTest {
        val dir = tempDir()
        val body = """{"id":1,"status":"active","created_at":"2025-01-01T00:00:00Z","updated_at":"2025-01-01T00:00:00Z",""" +
            """"name":"Stored","url":"https://x/1.json","app_url":"https://x/1"}"""
        var sent = 0
        val online = MockEngine {
            sent++
            respond(body, HttpStatusCode.OK, headersOf(
                HttpHeaders.ContentType to listOf("application/json"),
                HttpHeaders.ETag to listOf("\"v1\""),
            ))
        }
        val first = BasecampClient {
            accessToken("t1")
            baseUrl = "http://localhost:3000"
            engine = online
            cache = FileCache(dir)
            cacheIdentity = "user-1"
        }
        first.forAccount("12345").projects.get(1L)
        first.close()
        assertEquals(1, sent)

        // A new client, a new store object over the same directory, a refreshed
        // token, and an engine that refuses everything: the read is the disk's.
        val offline = MockEngine { error("the second client sent a request") }
        val second = BasecampClient {
            accessToken("t2")
            baseUrl = "http://localhost:3000"
            engine = offline
            cache = FileCache(dir)
            cacheIdentity = "user-1"
        }
        val name = second.forAccount("12345").projects.get(
            1L, requestOptions = RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly),
        ).name
        second.close()
        assertEquals("Stored", name)
        assertEquals(0, offline.requestHistory.size)
    }
}
