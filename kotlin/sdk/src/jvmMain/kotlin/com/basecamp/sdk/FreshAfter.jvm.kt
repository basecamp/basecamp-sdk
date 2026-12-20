package com.basecamp.sdk

import java.net.ConnectException
import java.net.NoRouteToHostException
import java.net.UnknownHostException
import java.nio.channels.UnresolvedAddressException
import java.security.SecureRandom

private val secureRandom = SecureRandom()

internal actual fun secureRandomBytes(size: Int): ByteArray = ByteArray(size).also { secureRandom.nextBytes(it) }

/**
 * A failed lookup (CIO's [UnresolvedAddressException], OkHttp's and Java's
 * [UnknownHostException]), a refused or unroutable connection, or a connect
 * timeout, anywhere in [error]'s causes. Ktor's ConnectTimeoutException is a
 * [ConnectException] on the JVM, so the first test covers it.
 */
internal actual fun isConnectFailure(error: Throwable): Boolean =
    generateSequence(error) { it.cause.takeIf { c -> c !== it } }.take(16).any {
        it is ConnectException || it is NoRouteToHostException || it is UnknownHostException ||
            it is UnresolvedAddressException
    }
