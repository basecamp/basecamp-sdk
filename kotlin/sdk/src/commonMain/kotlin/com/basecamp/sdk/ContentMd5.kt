package com.basecamp.sdk

import io.ktor.utils.io.readAvailable
import kotlin.io.encoding.Base64

/**
 * An MD5 fed a chunk at a time, for the `Content-MD5` header (RFC 1864) a
 * direct-upload PUT carries (SPEC.md §18 "Attachment Uploads"). An upload can
 * be a file or stream too large to hold, so the bytes are hashed as they are
 * read. MD5 here names the bytes bc3 stored; it protects nothing.
 *
 * One instance hashes one input: [digest] ends it.
 */
internal interface Md5Digest {
    fun update(bytes: ByteArray, offset: Int = 0, count: Int = bytes.size - offset)

    /** The 16-byte digest of everything fed. */
    fun digest(): ByteArray
}

/**
 * The platform's MD5 where it has one (`MessageDigest` on the JVM and
 * Android), else [Md5]: commonMain has no digest of its own.
 */
internal expect fun platformMd5(): Md5Digest

/**
 * MD5 as RFC 1321 writes it, for a target whose platform has none. It lives
 * in commonMain, rather than in such a target's source set, so the JVM tests
 * run it against the shared vectors too.
 */
internal class Md5 : Md5Digest {
    private val state = intArrayOf(0x67452301, 0xefcdab89.toInt(), 0x98badcfe.toInt(), 0x10325476)
    private val block = ByteArray(64)
    private var buffered = 0

    /** Bytes fed so far; RFC 1321 appends the length in bits modulo 2^64, which Long arithmetic wraps to. */
    private var length = 0L

    override fun update(bytes: ByteArray, offset: Int, count: Int) {
        var i = offset
        val end = offset + count
        length += count
        if (buffered > 0) {
            val take = minOf(64 - buffered, count)
            bytes.copyInto(block, buffered, i, i + take)
            buffered += take
            i += take
            if (buffered < 64) return
            compress(block, 0)
            buffered = 0
        }
        while (end - i >= 64) {
            compress(bytes, i)
            i += 64
        }
        if (i < end) {
            bytes.copyInto(block, 0, i, end)
            buffered = end - i
        }
    }

    override fun digest(): ByteArray {
        val bits = length * 8
        // 0x80, then zeros up to 56 bytes into a block, then the bit length, little-endian.
        val padding = if (buffered < 56) 56 - buffered else 120 - buffered
        val tail = ByteArray(padding + 8)
        tail[0] = 0x80.toByte()
        for (k in 0 until 8) tail[padding + k] = (bits ushr (8 * k)).toByte()
        update(tail)
        return ByteArray(16) { (state[it / 4] ushr (8 * (it % 4))).toByte() }
    }

    private fun compress(bytes: ByteArray, offset: Int) {
        val m = IntArray(16) { j ->
            val p = offset + 4 * j
            (bytes[p].toInt() and 0xff) or
                ((bytes[p + 1].toInt() and 0xff) shl 8) or
                ((bytes[p + 2].toInt() and 0xff) shl 16) or
                ((bytes[p + 3].toInt() and 0xff) shl 24)
        }
        var a = state[0]
        var b = state[1]
        var c = state[2]
        var d = state[3]
        for (i in 0 until 64) {
            val f: Int
            val g: Int
            when (i / 16) {
                0 -> { f = (b and c) or (b.inv() and d); g = i }
                1 -> { f = (d and b) or (d.inv() and c); g = (5 * i + 1) % 16 }
                2 -> { f = b xor c xor d; g = (3 * i + 5) % 16 }
                else -> { f = c xor (b or d.inv()); g = (7 * i) % 16 }
            }
            val rotated = (a + f + K[i] + m[g]).rotateLeft(S[i])
            a = d
            d = c
            c = b
            b += rotated
        }
        state[0] += a
        state[1] += b
        state[2] += c
        state[3] += d
    }

    private companion object {
        val S = intArrayOf(
            7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
            5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
            4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
            6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
        )

        /** floor(abs(sin(i + 1)) * 2^32), RFC 1321 §3.4, written out rather than computed in floating point. */
        val K = longArrayOf(
            0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee, 0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
            0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be, 0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
            0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa, 0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
            0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed, 0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
            0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c, 0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
            0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05, 0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
            0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039, 0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
            0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1, 0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391,
        ).let { k -> IntArray(k.size) { k[it].toInt() } }
    }
}

/** RFC 1864's form of an MD5: the standard base64, padded, of its 16 bytes. */
internal fun contentMD5(bytes: ByteArray): String = Base64.encode(platformMd5().apply { update(bytes) }.digest())

/**
 * The `Content-MD5` of [body]'s bytes. Bytes are hashed where they lie; a file
 * or stream is opened once for the digest, through [RequestBody.open], so the
 * send opens it again from the start. Reading here reports no progress: only
 * an executor sending the body calls its `onProgress`.
 */
internal suspend fun contentMD5(body: RequestBody): String {
    val source = body.source
    if (source is RequestBody.Source.Bytes) return contentMD5(source.bytes)
    val md5 = platformMd5()
    val channel = body.open()
    try {
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val read = channel.readAvailable(buffer, 0, buffer.size)
            if (read == -1) break
            if (read > 0) md5.update(buffer, 0, read)
        }
    } finally {
        // A read that failed part way leaves the file or stream open otherwise.
        channel.cancel(null)
    }
    return Base64.encode(md5.digest())
}
