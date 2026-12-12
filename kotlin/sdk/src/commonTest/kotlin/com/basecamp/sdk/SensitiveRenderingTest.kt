package com.basecamp.sdk

import com.basecamp.sdk.generated.models.CreateStreamTicketResponseContent
import com.basecamp.sdk.generated.models.Device
import com.basecamp.sdk.generated.models.DevicePlatform
import com.basecamp.sdk.generated.models.Person
import com.basecamp.sdk.generated.services.CreateDeviceBody
import com.basecamp.sdk.generated.services.UpdateDeviceBody
import com.basecamp.sdk.generated.eventFeed
import com.basecamp.sdk.generated.`internal`
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Instant

/**
 * SPEC.md §9 "Bearer Members Render Redacted": a member whose
 * x-basecamp-sensitive says bearer renders as [REDACTED] in toString, however
 * the value is reached, and keeps its value everywhere else.
 */
class SensitiveRenderingTest {

    private val token = "apns-7f3a-push-token"
    private val instant = Instant.parse("2026-12-11T00:00:00Z")
    private val device = Device(
        id = 1, userId = 2, name = "Annie's iPhone", token = token,
        createdAt = instant, updatedAt = instant, platform = DevicePlatform.IOS, uuid = "install-1",
    )

    private fun assertRedacts(text: String, vararg secrets: String) {
        for (secret in secrets) assertFalse(secret in text, "renders $secret: $text")
        assertTrue("[REDACTED]" in text, "shows no [REDACTED]: $text")
    }

    @Test
    fun aDeviceRendersItsTokenRedactedAndTheRestAsADataClassWould() {
        assertEquals(
            "Device(id=1, userId=2, name=Annie's iPhone, token=[REDACTED], createdAt=$instant, " +
                "updatedAt=$instant, platform=ios, uuid=install-1)",
            device.toString(),
        )
        assertRedacts("$device", token)
        assertRedacts(listOf(device).toString(), token)
        assertRedacts(mapOf("d" to device).toString(), token)
        assertRedacts(Pair(device, 1).toString(), token)
    }

    @Test
    fun theTokenKeepsItsValueOnTheWireAndInEquality() {
        assertEquals(token, device.token)
        assertTrue(token in Json.encodeToString(Device.serializer(), device))
        assertEquals(device, device.copy())
        assertEquals(device.hashCode(), device.copy().hashCode())
        assertFalse(device == device.copy(token = "other"))
    }

    @Test
    fun requestBodiesRenderTheTokenRedacted() {
        assertRedacts(CreateDeviceBody(name = "phone", token = token, platform = DevicePlatform.IOS, uuid = "u").toString(), token)
        assertRedacts(UpdateDeviceBody(token = token).toString(), token)
        assertEquals("UpdateDeviceBody(name=phone, token=null, platform=null, uuid=null)", UpdateDeviceBody(name = "phone").toString())
    }

    @Test
    fun personDataIsNotBearerAndRendersAsADataClassWould() {
        // Only bearer members redact; a person's name and email are not
        // (SPEC.md §9), so a Person keeps the data-class rendering.
        val person = Person(id = 9, name = "Annie Example", emailAddress = "annie@example.com")
        assertTrue("name=Annie Example" in person.toString())
        assertTrue("emailAddress=annie@example.com" in person.toString())
        assertFalse("[REDACTED]" in person.toString())
    }

    @Test
    fun aStreamTicketRendersTicketAndUrlRedacted() {
        val ticket = CreateStreamTicketResponseContent(ticket = "tkt-secret", expiresIn = 120, url = "wss://example.com/cable?ticket=tkt-secret")
        assertEquals("CreateStreamTicketResponseContent(ticket=[REDACTED], expiresIn=120, url=[REDACTED])", ticket.toString())
    }

    /** Everything the SDK hands a hook, as a hook that logs it would render it. */
    private class Recording : BasecampHooks {
        val lines = mutableListOf<String>()
        private fun chain(e: Throwable?): String =
            generateSequence(e) { it.cause }.joinToString(" <- ") { "$it ${it.message}" }
        override fun onOperationStart(info: OperationInfo) { lines += "$info" }
        override fun onOperationEnd(info: OperationInfo, result: OperationResult) { lines += "$info $result ${chain(result.error)}" }
        override fun onRequestStart(info: RequestInfo) { lines += "$info" }
        override fun onRequestEnd(info: RequestInfo, result: RequestResult) { lines += "$info $result" }
        override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) { lines += "$info $attempt ${chain(error)}" }
    }

    private fun client(hooks: BasecampHooks, status: Int, body: String) = testBasecampClient {
        accessToken("t")
        enableRetry = false
        this.hooks = hooks
        engine = MockEngine { respond(body, HttpStatusCode.fromValue(status), headersOf(HttpHeaders.ContentType, "application/json")) }
    }

    private val deviceJson = """{"id":1,"user_id":2,"name":"phone","platform":"ios","token":"$token","uuid":"u",""" +
        """"created_at":"2026-12-11T00:00:00Z","updated_at":"2026-12-11T00:00:00Z"}"""

    @Test
    fun hooksNeverCarryABearerValueOnSuccessOrFailure() = runTest {
        // Success: the token goes out in the request body and comes back in the response.
        val ok = Recording()
        client(ok, 200, deviceJson).forAccount("1").`internal`.createDevice(
            CreateDeviceBody(name = "phone", token = token, platform = DevicePlatform.IOS, uuid = "u"),
        )
        // Failure: a 422 whose body carries the token.
        val failed = Recording()
        runCatching {
            client(failed, 422, """{"error":"Validation failed","device":{"token":"$token"}}""").forAccount("1").`internal`
                .updateDevice(1, UpdateDeviceBody(token = token))
        }.also { assertEquals(422, (it.exceptionOrNull() as? BasecampException)?.httpStatus, "${it.exceptionOrNull()}") }
        // A stream ticket mint: the ticket and its URL come back in the response.
        val minted = Recording()
        client(minted, 200, """{"ticket":"tkt-7f3a-secret","expires_in":120,"url":"wss://example.com/cable?ticket=tkt-7f3a-secret"}""")
            .forAccount("1").eventFeed.createStreamTicket()

        for ((name, hooks) in listOf("success" to ok, "failure" to failed, "mint" to minted)) {
            assertTrue(hooks.lines.isNotEmpty(), "$name: no hook fired")
            for (line in hooks.lines) {
                assertFalse(token in line, "$name: a hook carries the token: $line")
                assertFalse("tkt-7f3a-secret" in line, "$name: a hook carries the ticket: $line")
            }
        }
    }
}
