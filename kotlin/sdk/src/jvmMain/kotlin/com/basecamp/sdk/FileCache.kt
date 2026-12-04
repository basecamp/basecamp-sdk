package com.basecamp.sdk

import java.io.File
import java.io.IOException
import java.nio.file.AtomicMoveNotSupportedException
import java.nio.file.Files
import java.nio.file.NoSuchFileException
import java.nio.file.Path
import java.nio.file.StandardCopyOption
import java.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * A persistent [ResponseCache] on the file system (SPEC.md §17), for the JVM
 * and Android: one file per entry at
 * `directory/<hex SHA-256 of partition>/<hex SHA-256 of url>`, so
 * [clear] removes one partition's directory and no other's.
 *
 * Writes go to a temporary file in the same directory, then are renamed into
 * place, so a crash never leaves half an entry. A file that does not parse is
 * a miss and is deleted. [clearAll] deletes only the partition directories
 * this store names, never anything else in [directory].
 *
 * [directory] belongs to the store: give it one of its own. [clearAll]
 * removes every directory in it named by 64 hex digits, which is how this
 * store names partitions, so a store pointed at a shared directory could
 * remove someone else's directory named the same way.
 *
 * Persistent, so a client using it needs a `cacheIdentity`. The directory
 * holds response bodies: put it where the app keeps private data.
 */
class FileCache(private val directory: Path) : ResponseCache {
    constructor(directory: File) : this(directory.toPath())

    override val persistent: Boolean get() = true

    override suspend fun get(partition: String, url: String): CachedResponse? = withContext(Dispatchers.IO) {
        val file = entryPath(partition, url)
        val bytes = try {
            Files.readAllBytes(file)
        } catch (_: NoSuchFileException) {
            null
        }
        bytes?.let { decode(it) ?: run { Files.deleteIfExists(file); null } }
    }

    override suspend fun set(partition: String, url: String, response: CachedResponse) {
        withContext(Dispatchers.IO) {
            val dir = partitionDir(partition)
            Files.createDirectories(dir)
            val tmp = Files.createTempFile(dir, ".tmp-", ".part")
            try {
                Files.write(tmp, encode(response))
                val target = entryPath(partition, url)
                try {
                    Files.move(tmp, target, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING)
                } catch (_: AtomicMoveNotSupportedException) {
                    Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING)
                }
            } finally {
                Files.deleteIfExists(tmp)
            }
        }
    }

    override suspend fun remove(partition: String, url: String) {
        withContext(Dispatchers.IO) { Files.deleteIfExists(entryPath(partition, url)) }
    }

    override suspend fun clear(partition: String) {
        withContext(Dispatchers.IO) { deleteTree(partitionDir(partition)) }
    }

    override suspend fun clearAll() {
        withContext(Dispatchers.IO) {
            if (Files.isDirectory(directory)) {
                Files.list(directory).use { children ->
                    children.filter { Files.isDirectory(it) && HEX_NAME.matches(it.fileName.toString()) }
                        .toList()
                        .forEach(::deleteTree)
                }
            }
        }
    }

    private fun partitionDir(partition: String): Path = directory.resolve(sha256Hex(partition.encodeToByteArray()))

    private fun entryPath(partition: String, url: String): Path =
        partitionDir(partition).resolve(sha256Hex(url.encodeToByteArray()))

    /** Deletes [root] and what it holds; one level deep is all this store writes. */
    private fun deleteTree(root: Path) {
        if (!Files.isDirectory(root)) return
        Files.list(root).use { children -> children.toList().forEach { Files.deleteIfExists(it) } }
        try {
            Files.deleteIfExists(root)
        } catch (_: IOException) {
            // A concurrent writer put a file back; the entries that were here are gone.
        }
    }

    @Serializable
    private class Stored(
        val v: Int,
        val etag: String? = null,
        val lastModified: String? = null,
        val headers: Map<String, List<String>> = emptyMap(),
        val body: String,
    )

    private fun encode(response: CachedResponse): ByteArray =
        format.encodeToString(
            Stored.serializer(),
            Stored(
                v = FORMAT_VERSION,
                etag = response.etag,
                lastModified = response.lastModified,
                headers = response.headers,
                body = Base64.getEncoder().encodeToString(response.body),
            ),
        ).encodeToByteArray()

    private fun decode(bytes: ByteArray): CachedResponse? = try {
        val stored = format.decodeFromString(Stored.serializer(), bytes.decodeToString())
        if (stored.v != FORMAT_VERSION) {
            null
        } else {
            CachedResponse(stored.etag, stored.lastModified, Base64.getDecoder().decode(stored.body), stored.headers)
        }
    } catch (_: Exception) {
        null
    }

    private companion object {
        const val FORMAT_VERSION = 1
        val HEX_NAME = Regex("[0-9a-f]{64}")
        val format = Json { ignoreUnknownKeys = true }
    }
}
