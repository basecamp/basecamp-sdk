package com.basecamp.sdk

import io.ktor.util.cio.readChannel
import io.ktor.utils.io.ByteReadChannel
import java.io.File

internal actual fun openFileChannel(path: String): ByteReadChannel = File(path).readChannel()

internal actual fun fileLength(path: String): Long? = File(path).takeIf { it.isFile }?.length()
