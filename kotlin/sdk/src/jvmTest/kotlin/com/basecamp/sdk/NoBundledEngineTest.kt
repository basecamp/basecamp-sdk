package com.basecamp.sdk

import com.basecamp.sdk.generated.projects
import com.basecamp.sdk.http.NO_ENGINE_MESSAGE
import com.basecamp.sdk.http.defaultEngineAvailable
import com.basecamp.sdk.oauth.discover
import com.basecamp.sdk.oauth.exchangeCode
import com.basecamp.sdk.oauth.refreshToken
import com.basecamp.sdk.oauth.requestDeviceAuthorization
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.headersOf
import kotlinx.coroutines.runBlocking
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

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
    fun theMessageNamesTheOauthHelpersWayOutToo() {
        // The OAuth helpers raise the same message; it has to tell their
        // callers about their own `client` parameter, not only the builder's.
        assertTrue(NO_ENGINE_MESSAGE.contains("client = ..."), NO_ENGINE_MESSAGE)
    }

    // Each OAuth helper builds its client before its own try, so the missing
    // engine surfaces as itself rather than as a transport or discovery
    // failure. These hold that for every helper that builds one.
    @Test
    fun oauthHelpersWithoutAClientFailTheSameWay() = runBlocking {
        val calls: List<Pair<String, suspend () -> Unit>> = listOf(
            "discover" to { discover("https://launchpad.37signals.com") },
            "exchangeCode" to {
                exchangeCode("https://launchpad.37signals.com/authorization/token", "code", "https://app.example/cb", "id", "secret")
            },
            "refreshToken" to { refreshToken("https://launchpad.37signals.com/authorization/token", "refresh", "id") },
            "requestDeviceAuthorization" to {
                requestDeviceAuthorization("https://launchpad.37signals.com/oauth/device", "id")
            },
        )
        for ((name, call) in calls) {
            val e = assertFailsWith<IllegalStateException>(name) { call() }
            assertEquals(NO_ENGINE_MESSAGE, e.message, name)
        }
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
