package com.basecamp.sdk.http

import io.ktor.client.HttpClientEngineContainer
import java.util.ServiceLoader

/**
 * Looks where Ktor's engine-less `HttpClient { }` looks on the JVM: a
 * [ServiceLoader] over [HttpClientEngineContainer], through that interface's own
 * class loader.
 */
internal actual fun defaultEngineAvailable(): Boolean =
    ServiceLoader.load(HttpClientEngineContainer::class.java, HttpClientEngineContainer::class.java.classLoader)
        .iterator().hasNext()
