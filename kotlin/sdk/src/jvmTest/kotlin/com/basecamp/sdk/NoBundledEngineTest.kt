package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.http.NO_ENGINE_MESSAGE
import com.basecamp.sdk.http.defaultEngineAvailable
import com.basecamp.sdk.oauth.discover
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.headersOf
import kotlinx.coroutines.runBlocking
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse

/**
 * What a consumer of basecamp-sdk alone sees: no Ktor engine. The jvmTest task
 * excludes this class, and the jvmTestNoEngine task (sdk/build.gradle.kts) runs
 * it on jvmTest's classpath less ktor-client-cio.
 */
class NoBundledEngineTest {
    @Test
    fun theClasspathCarriesNoEngine() {
        // The premise of every other test here. If an engine reaches this
        // classpath some other way, they would pass for the wrong reason.
        assertFalse(defaultEngineAvailable(), "a Ktor engine is on the no-engine test classpath")
    }

    @Test
    fun aClientWithoutAnEngineFailsNamingTheWayOut() {
        val e = assertFailsWith<IllegalStateException> {
            BasecampClient { accessToken("token") }
        }
        assertEquals(NO_ENGINE_MESSAGE, e.message)
    }

    @Test
    fun oauthDiscoveryWithoutAClientFailsTheSameWay() = runBlocking {
        val e = assertFailsWith<IllegalStateException> {
            discover("https://launchpad.37signals.com")
        }
        assertEquals(NO_ENGINE_MESSAGE, e.message)
    }

    @Test
    fun aCallerEngineNeedsNothingOnTheClasspath() = runBlocking {
        val client = BasecampClient {
            accessToken("token")
            engine = MockEngine {
                respond("[]", headers = headersOf(HttpHeaders.ContentType, "application/json"))
            }
        }
        assertEquals(0, client.forAccount("12345").projects.list().size)
        client.close()
    }
}
