package com.basecamp.sdk

/** java.util.UUID's version 4, from a cryptographically strong generator. */
internal actual fun randomUuidV4(): String = java.util.UUID.randomUUID().toString()
