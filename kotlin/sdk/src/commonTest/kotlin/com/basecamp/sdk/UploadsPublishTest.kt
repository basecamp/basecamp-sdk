package com.basecamp.sdk

import com.basecamp.sdk.generated.services.CreateUploadBody
import com.basecamp.sdk.generated.uploads
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs

/**
 * Publishing a staged attachment (`uploads.create`), with retries on
 * throughout, as they are by default: the SDK sends it once, and the caller
 * decides what follows (SPEC.md §18 "Attachment Uploads", "Publishing").
 */
class UploadsPublishTest {

    private val body = CreateUploadBody(
        attachableSgid = "BAh7staged",
        description = "<div>Logo</div>",
        baseName = "logo",
        visibleToClients = false,
        notify = "everyone",
    )

    private val json = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())

    private fun client(engine: MockEngine) = testBasecampClient {
        accessToken("test-token")
        this.engine = engine
    }

    @Test
    fun publishSendsTheStagedAttachmentAndDecodesTheUpload() = runTest {
        val engine = MockEngine { respond(UPLOAD, HttpStatusCode.Created, json) }

        val upload = client(engine).forAccount("12345").uploads.create(vaultId = 2, body = body)

        assertEquals(1069479400L, upload.id)
        assertEquals("logo.png", upload.filename)
        val sent = engine.requestHistory.single()
        assertEquals(HttpMethod.Post, sent.method)
        assertEquals("/12345/vaults/2/uploads.json", sent.url.encodedPath)
        val fields = Json.parseToJsonElement(sent.body.toByteArray().decodeToString()).jsonObject
        assertEquals(setOf("attachable_sgid", "description", "base_name", "visible_to_clients", "notify"), fields.keys)
        assertEquals("everyone", fields.getValue("notify").jsonPrimitive.content)
        assertEquals("BAh7staged", fields.getValue("attachable_sgid").jsonPrimitive.content)
        assertEquals(false, fields.getValue("visible_to_clients").jsonPrimitive.boolean)
    }

    // A retry's 404 and 507 leave the first request's outcome unknown, so each
    // must reach the caller as itself.
    @Test
    fun notFoundAndStorageLimitKeepTheirStatus() = runTest {
        suspend fun failure(status: Int): BasecampException {
            val engine = MockEngine { respond("""{"error": "No"}""", HttpStatusCode.fromValue(status), json) }
            val error = assertFailsWith<BasecampException> {
                client(engine).forAccount("12345").uploads.create(vaultId = 2, body = body)
            }
            assertEquals(status, error.httpStatus)
            // A status is an answer: no resend and no probe (SPEC §13).
            assertEquals(1, engine.requestHistory.size, "$status must not be resent")
            return error
        }

        assertIs<BasecampException.NotFound>(failure(404))
        val full = failure(507)
        assertEquals("limit_exceeded", full.code)
        assertEquals(false, full.retryable)
        assertEquals("api_error", failure(500).code)
        assertEquals("api_error", failure(503).code)
    }

    @Test
    fun aLostAnswerIsANetworkErrorAfterOneAttempt() = runTest {
        // MockEngine's requestHistory leaves out requests whose handler threw.
        val sent = mutableListOf<io.ktor.client.request.HttpRequestData>()
        val engine = MockEngine { request ->
            sent += request
            throw java.io.IOException("Connection reset by peer")
        }

        val error = assertFailsWith<BasecampException.Network> {
            client(engine).forAccount("12345").uploads.create(vaultId = 2, body = body)
        }
        // One attempt, then one GetMyProfile probe, which fails too and changes nothing (SPEC §13).
        assertEquals(listOf(HttpMethod.Post, HttpMethod.Get), sent.map { it.method })
        assertEquals("/12345/my/profile.json", sent[1].url.encodedPath)
        assertEquals(sent[0].headers["Idempotency-Key"], error.idempotencyKey)
        assertEquals(false, error.retryable)
    }

    private companion object {
        /** `spec/fixtures/uploads/get.json`, without its optional members. */
        const val UPLOAD = """{
            "id": 1069479400, "status": "active", "visible_to_clients": false,
            "created_at": "2022-11-22T08:35:00.000Z", "updated_at": "2022-11-22T08:35:00.000Z",
            "title": "logo.png", "inherits_status": true, "type": "Upload",
            "url": "https://3.basecampapi.com/12345/uploads/1069479400.json",
            "app_url": "https://3.basecamp.com/12345/uploads/1069479400",
            "parent": {"id": 2, "title": "Docs & Files", "type": "Vault",
                "url": "https://3.basecampapi.com/12345/vaults/2.json",
                "app_url": "https://3.basecamp.com/12345/vaults/2"},
            "bucket": {"id": 1, "name": "The Leto Laptop", "type": "Project"},
            "creator": {"id": 1, "name": "Victor Cooper"},
            "description_attachments": [], "filename": "logo.png"
        }"""
    }
}
