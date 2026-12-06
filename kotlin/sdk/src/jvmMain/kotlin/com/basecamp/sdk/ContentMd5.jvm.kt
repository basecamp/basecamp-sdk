package com.basecamp.sdk

import java.security.MessageDigest

internal actual fun platformMd5(): Md5Digest = object : Md5Digest {
    private val md5 = MessageDigest.getInstance("MD5")

    override fun update(bytes: ByteArray, offset: Int, count: Int) = md5.update(bytes, offset, count)

    override fun digest(): ByteArray = md5.digest()
}
