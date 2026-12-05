package com.basecamp.sdk

import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.io.encoding.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/**
 * The MD5s behind a direct upload's Content-MD5 (SPEC.md §18) — the JVM's
 * MessageDigest and the commonMain fallback alike — against the vectors every
 * SDK shares, each fed whole, a byte at a time and in uneven chunks so a
 * block-boundary or carry bug fails.
 */
class Md5Test {

    private val root: File = generateSequence(File("").absoluteFile) { it.parentFile }
        .first { File(it, "openapi.json").isFile && File(it, "conformance/vectors").isDirectory }

    private fun md5(newDigest: () -> Md5Digest, input: ByteArray, chunks: (Int) -> List<Int>): String {
        val md5 = newDigest()
        var offset = 0
        for (size in chunks(input.size)) {
            md5.update(input, offset, size)
            offset += size
        }
        assertEquals(input.size, offset)
        return Base64.encode(md5.digest())
    }

    private val cases = Json.parseToJsonElement(File(root, "conformance/vectors/content-md5.json").readText())
        .jsonObject["cases"]!!.jsonArray

    private fun input(case: JsonObject): ByteArray =
        case["utf8"]?.jsonPrimitive?.content?.encodeToByteArray()
            ?: case["repeat"]!!.jsonObject.let { repeat ->
                val byte = repeat["byte"]!!.jsonPrimitive.content.single().code.toByte()
                ByteArray(repeat["count"]!!.jsonPrimitive.int) { byte }
            }

    @Test
    fun thePlatformDigestMatchesEverySharedVector() = check(::platformMd5)

    @Test
    fun theFallbackDigestMatchesEverySharedVector() = check(::Md5)

    @Test
    fun theJvmUsesMessageDigest() {
        assertFalse(platformMd5() is Md5, "the JVM has MD5 of its own")
    }

    @Test
    fun aFileLargerThanOneReadIsHashedAsItIsRead() = runTest {
        val case = cases.map { it.jsonObject }.single { it["name"]!!.jsonPrimitive.content == "1000003 x \"a\"" }
        val dir = kotlin.io.path.createTempDirectory("content-md5").toFile()
        try {
            val file = File(dir, "big.bin").apply { writeBytes(input(case)) }
            assertEquals(case["contentMD5"]!!.jsonPrimitive.content, contentMD5(RequestBody.file(file.path, "application/octet-stream")))
        } finally {
            dir.deleteRecursively()
        }
    }

    private fun check(newDigest: () -> Md5Digest) {
        assertTrue(cases.size > 10, "the vectors file has its cases")
        for (element in cases) {
            val case = element.jsonObject
            val name = case["name"]!!.jsonPrimitive.content
            val input = input(case)
            val expected = case["contentMD5"]!!.jsonPrimitive.content

            assertEquals(expected, md5(newDigest, input) { listOf(it) }, "$name, whole")
            assertEquals(expected, md5(newDigest, input) { n -> List(n) { 1 } }, "$name, a byte at a time")
            assertEquals(expected, md5(newDigest, input) { n ->
                listOf(minOf(7, n), minOf(64, maxOf(n - 7, 0)), maxOf(n - 71, 0))
            }, "$name, 7 then 64 then the rest")
        }
    }
}
