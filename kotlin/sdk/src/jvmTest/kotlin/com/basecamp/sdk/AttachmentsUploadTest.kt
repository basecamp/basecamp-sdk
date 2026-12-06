package com.basecamp.sdk

import com.basecamp.sdk.generated.attachments
import com.basecamp.sdk.services.PreparedUpload
import com.basecamp.sdk.services.UploadedAttachment
import io.ktor.client.engine.mock.*
import io.ktor.http.*
import io.ktor.utils.io.ByteReadChannel
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import java.io.File
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** The SPEC §18 direct-upload composite and the SPEC §13 prepared rung. */
class AttachmentsUploadTest {

    private val json = Json { ignoreUnknownKeys = true }
    private val sgid = "BAh7CEkiCGdpZAY6BkVU--f4fec6f98f"
    private val tempFiles = mutableListOf<File>()

    @AfterTest
    fun cleanUp() {
        tempFiles.forEach { it.delete() }
    }

    /** [contentType] as the wire carries it: Ktor keeps a body's type on the body, and the engine writes it as the header. */
    private class Captured(val method: HttpMethod, val url: Url, val headers: Headers, val body: ByteArray, val contentType: String?)

    /** bc3's whole create answer (the browser's JSON), nulls and all, so decoding it is tested too. */
    private fun createAnswer(directUploadUrl: String = "https://3.basecampapi.com/12345/attachments/direct_uploads/$sgid") = """{
        "id": 1046628513,
        "byte_size": 12,
        "content_type": "image/png",
        "created_at": null,
        "image_representation_id": null,
        "metadata": {},
        "filename": "logo.png",
        "processed_at": null,
        "updated_at": null,
        "signed_id": "$sgid",
        "attachable_sgid": "$sgid",
        "caption": null,
        "previewable": true,
        "url": "https://3.basecampapi.com/12345/blobs/$sgid/previews/full?signed=true",
        "preview_status_url": "https://3.basecampapi.com/12345/attachments/$sgid.json",
        "direct_upload": {"url": "$directUploadUrl", "headers": {"Content-type": "image/png"}}
    }"""

    /** "hello upload"'s Content-MD5, as conformance/vectors/content-md5.json gives it. */
    private val helloMD5 = "u5DT3gEmPtJ7lZyy7/An+Q=="

    /** Every header on [request] named Content-MD5 in any case, each value. */
    private fun contentMD5s(request: Captured): List<String> =
        request.headers.entries().filter { it.key.equals("Content-MD5", ignoreCase = true) }.flatMap { it.value }

    private fun client(
        captured: MutableList<Captured>,
        createStatus: Int = 200,
        putStatus: Int = 204,
        createBody: String = createAnswer(),
        errorBody: String = "{}",
    ): BasecampClient {
        val engine = MockEngine { request ->
            captured += Captured(
                request.method, request.url, request.headers, request.body.toByteArray(),
                request.headers[HttpHeaders.ContentType] ?: request.body.contentType?.toString(),
            )
            val jsonHeaders = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())
            if (request.method == HttpMethod.Post) {
                respond(if (createStatus == 200) createBody else errorBody, HttpStatusCode.fromValue(createStatus), jsonHeaders)
            } else {
                respond(if (putStatus < 300) "" else errorBody, HttpStatusCode.fromValue(putStatus), jsonHeaders)
            }
        }
        return testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            maxRetries = 1
        }
    }

    private fun tempFile(name: String, content: String): File =
        File(kotlin.io.path.createTempDirectory("attachments-upload").toFile(), name).also {
            it.writeText(content)
            tempFiles += it
            tempFiles += it.parentFile
        }

    @Test
    fun uploadCreatesThenPutsTheBytesToTheSgidRoute() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val options = RequestOptions(headers = mapOf("X-Trace" to "upload-1"))

        val result = client.forAccount("12345").attachments.upload(
            "hello upload".encodeToByteArray(), "logo.png", requestOptions = options,
        )

        assertEquals(2, captured.size)
        val (create, put) = captured
        assertEquals(HttpMethod.Post, create.method)
        assertEquals("/12345/attachments/direct_uploads.json", create.url.encodedPath)
        val blob = json.parseToJsonElement(create.body.decodeToString()).jsonObject["blob"]!!.jsonObject
        assertEquals("logo.png", blob["filename"]!!.jsonPrimitive.content)
        assertEquals(12L, blob["byte_size"]!!.jsonPrimitive.long)
        assertEquals("image/png", blob["content_type"]!!.jsonPrimitive.content)

        assertEquals(HttpMethod.Put, put.method)
        assertEquals("/12345/attachments/direct_uploads/$sgid.json", put.url.encodedPath)
        assertEquals("hello upload", put.body.decodeToString())
        assertEquals("image/png", put.contentType)
        assertEquals(listOf(helloMD5), contentMD5s(put))
        assertEquals(emptyList(), contentMD5s(create), "the create carries no Content-MD5")
        // The caller's options and the credential reach both requests.
        for (request in captured) {
            assertEquals("upload-1", request.headers["X-Trace"])
            assertEquals("Bearer test-token", request.headers[HttpHeaders.Authorization])
        }

        assertEquals(
            UploadedAttachment(sgid, "logo.png", "image/png", 12, true, "https://3.basecampapi.com/12345/attachments/$sgid.json"),
            result,
        )
        client.close()
    }

    @Test
    fun theForeignDirectUploadUrlIsNeverFollowed() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured, createBody = createAnswer("https://uploads.example.net/elsewhere/$sgid"))

        client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png")

        assertEquals(2, captured.size)
        assertEquals("3.basecampapi.com", captured[1].url.host)
        assertEquals("/12345/attachments/direct_uploads/$sgid.json", captured[1].url.encodedPath)
        client.close()
    }

    @Test
    fun aFullAccountIsLimitExceededWithTheStorageHintAndNoPut() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured, createStatus = 507)

        val e = assertFailsWith<BasecampException.LimitExceeded> {
            client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png")
        }
        assertEquals("limit_exceeded", e.code)
        assertEquals("The account has reached its storage limit. Free up space or upgrade before uploading.", e.hint)
        assertEquals(1, captured.size)
        client.close()
    }

    @Test
    fun aDeletedUploadIsNotFoundWithItsHint() = runTest {
        val client = client(mutableListOf(), putStatus = 404)

        val e = assertFailsWith<BasecampException.NotFound> {
            client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png")
        }
        assertEquals("not_found", e.code)
        assertEquals("This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.", e.hint)
        client.close()
    }

    @Test
    fun anAlreadyUploadedUploadIsForbiddenWithItsHint() = runTest {
        val client = client(mutableListOf(), putStatus = 403)

        val e = assertFailsWith<BasecampException.Forbidden> {
            client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png")
        }
        assertEquals("forbidden", e.code)
        assertEquals("This direct upload already holds a file, or you can't upload to it. Start a new upload.", e.hint)
        client.close()
    }

    @Test
    fun aStreamWithoutASizeIsRefusedBeforeAnyRequest() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val stream = RequestBody.stream("image/png") { ByteReadChannel("hello upload".encodeToByteArray()) }

        assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").attachments.upload(stream, "logo.png")
        }
        assertEquals(0, captured.size)
        client.close()
    }

    @Test
    fun aBlankServerHintStillGetsTheSpecHint() = runTest {
        val blank = """{"error": "nope", "error_description": ""}"""
        val cases = listOf(
            Triple(507, 204, "The account has reached its storage limit. Free up space or upgrade before uploading."),
            Triple(200, 404, "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload."),
            Triple(200, 403, "This direct upload already holds a file, or you can't upload to it. Start a new upload."),
        )
        for ((createStatus, putStatus, hint) in cases) {
            val client = client(mutableListOf(), createStatus = createStatus, putStatus = putStatus, errorBody = blank)
            val e = assertFailsWith<BasecampException> {
                client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png")
            }
            assertEquals(hint, e.hint, "HTTP ${if (createStatus != 200) createStatus else putStatus}")
            client.close()
        }
    }

    @Test
    fun aNegativeLengthIsRefusedBeforeAnyRequest() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments

        assertFailsWith<BasecampException.Usage> {
            attachments.upload(RequestBody.stream("image/png", length = -1) { ByteReadChannel("x") }, "logo.png")
        }
        assertFailsWith<BasecampException.Usage> {
            attachments.prepareUploadDirectUpload(sgid, RequestBody.stream("image/png", length = -1) { ByteReadChannel("x") })
        }
        assertEquals(0, captured.size)
        client.close()
    }

    @Test
    fun anEmptyContentTypeFallsBackToTheExtension() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")
        fun createdType(request: Captured) =
            json.parseToJsonElement(request.body.decodeToString()).jsonObject["blob"]!!.jsonObject["content_type"]!!.jsonPrimitive.content

        attachments.upload("hello upload".encodeToByteArray(), "logo.png", contentType = "")
        attachments.uploadFile(file.path, contentType = "")
        attachments.upload(RequestBody.bytes("hello upload".encodeToByteArray(), ""), "logo.png")
        val prepared = attachments.prepareUpload(file.path, contentType = "")

        assertEquals(7, captured.size)
        for (request in captured) {
            val type = if (request.method == HttpMethod.Post) createdType(request) else request.contentType
            assertEquals("image/png", type, "${request.method.value} ${request.url}")
        }
        assertEquals("image/png", prepared.contentType)
        assertEquals("image/png", prepared.headers[HttpHeaders.ContentType])
        client.close()
    }

    @Test
    fun aStreamWithASizeIsSent() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val stream = RequestBody.stream("image/png", length = 12) { ByteReadChannel("hello upload".encodeToByteArray()) }

        client.forAccount("12345").attachments.upload(stream, "logo.png")

        assertEquals("hello upload", captured[1].body.decodeToString())
        client.close()
    }

    @Test
    fun aFileUploadsUnderItsOwnNameTypeAndSizeAndReportsCompletion() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val file = tempFile("report.pdf", "hello upload")
        val progress = mutableListOf<Pair<Long, Long>>()

        client.forAccount("12345").attachments.uploadFile(file.path, onProgress = { sent, total -> progress += sent to total })

        val blob = json.parseToJsonElement(captured[0].body.decodeToString()).jsonObject["blob"]!!.jsonObject
        assertEquals("report.pdf", blob["filename"]!!.jsonPrimitive.content)
        assertEquals("application/pdf", blob["content_type"]!!.jsonPrimitive.content)
        assertEquals(12L, blob["byte_size"]!!.jsonPrimitive.long)
        assertEquals("hello upload", captured[1].body.decodeToString())
        assertEquals(12L to 12L, progress.last())
        client.close()
    }

    @Test
    fun anUnknownExtensionIsOctetStream() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)

        client.forAccount("12345").attachments.upload("x".encodeToByteArray(), "notes.unknownext")

        val blob = json.parseToJsonElement(captured[0].body.decodeToString()).jsonObject["blob"]!!.jsonObject
        assertEquals("application/octet-stream", blob["content_type"]!!.jsonPrimitive.content)
        client.close()
    }

    @Test
    fun richTextTagEscapesEveryAttributeValue() {
        val attachment = UploadedAttachment("a&b<c>\"d'e", "f.png", "image/png", 1)

        assertEquals(
            "<bc-attachment sgid=\"a&amp;b&lt;c&gt;&quot;d&#39;e\"></bc-attachment>",
            attachment.richTextTag(),
        )
        assertEquals(
            "<bc-attachment sgid=\"a&amp;b&lt;c&gt;&quot;d&#39;e\" caption=\"Tom &amp; Jerry&#39;s &quot;&lt;b&gt;&quot;\"></bc-attachment>",
            attachment.richTextTag("Tom & Jerry's \"<b>\""),
        )
    }

    @Test
    fun aPreparedUploadSerializesWithoutCredentialsAndCompletesAfterAuthorize() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")

        val prepared = attachments.prepareUpload(file.path)

        assertEquals(1, captured.size, "prepare makes the create only")
        assertEquals(HttpMethod.Put, prepared.method)
        assertEquals("https://3.basecampapi.com/12345/attachments/direct_uploads/$sgid.json", prepared.url)
        assertEquals("Bearer test-token", prepared.headers[HttpHeaders.Authorization])
        assertEquals("image/png", prepared.headers[HttpHeaders.ContentType])
        assertEquals("12", prepared.headers[HttpHeaders.ContentLength])
        assertEquals(file.path, (prepared.body.source as RequestBody.Source.File).path)

        val serialized = prepared.serialize()
        for (secret in listOf("Authorization", "Bearer", "test-token", "hello upload")) {
            assertFalse(serialized.contains(secret, ignoreCase = true), "serialized form carries $secret: $serialized")
        }

        val restored = PreparedUpload.deserialize(serialized)
        assertFalse(restored.isAuthorized)
        assertFailsWith<BasecampException.Usage> { restored.headers }
        assertEquals("12345", restored.accountId)
        assertEquals("https://3.basecampapi.com", restored.origin)
        assertEquals(sgid, restored.attachableSgid)
        assertEquals(file.path, restored.filePath)
        assertEquals(12L, restored.byteSize)

        val reauthorized = attachments.authorize(restored)
        assertEquals("Bearer test-token", reauthorized.headers[HttpHeaders.Authorization])
        assertEquals(prepared.url, reauthorized.url)

        val result = attachments.sendPreparedUpload(reauthorized)
        assertEquals(2, captured.size)
        assertEquals(HttpMethod.Put, captured[1].method)
        assertEquals("/12345/attachments/direct_uploads/$sgid.json", captured[1].url.encodedPath)
        assertEquals("hello upload", captured[1].body.decodeToString())
        assertEquals(sgid, result.attachableSgid)

        assertEquals(sgid, restored.decode(204, emptyMap(), ByteArray(0)).attachableSgid)
        client.close()
    }

    @Test
    fun aPreparedUploadDecodesFailuresWithTheSpecMapping() = runTest {
        val client = client(mutableListOf())
        val prepared = client.forAccount("12345").attachments.prepareUpload(tempFile("logo.png", "hello upload").path)

        val notFound = assertFailsWith<BasecampException.NotFound> { prepared.decode(404, emptyMap(), "{}".encodeToByteArray()) }
        assertEquals("This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.", notFound.hint)
        val auth = assertFailsWith<BasecampException.Auth> { prepared.decode(401, mapOf("x-request-id" to "r-1"), ByteArray(0)) }
        assertEquals("auth_required", auth.code)
        assertEquals("r-1", auth.requestId)
        client.close()
    }

    @Test
    fun anotherAccountsPreparedUploadIsRefused() = runTest {
        val client = client(mutableListOf())
        val prepared = client.forAccount("12345").attachments.prepareUpload(tempFile("logo.png", "hello upload").path)
        val other = client.forAccount("999").attachments

        assertFailsWith<BasecampException.Usage> { other.authorize(PreparedUpload.deserialize(prepared.serialize())) }
        assertFailsWith<BasecampException.Usage> { other.sendPreparedUpload(prepared) }
        client.close()
    }

    @Test
    fun anUnknownFormatVersionIsRefused() {
        // Every field a valid serialized upload carries, so only the version
        // can refuse it, not a missing field.
        val future = """{
            "version": 99,
            "account_id": "12345",
            "origin": "https://3.basecampapi.com",
            "file_path": "/tmp/logo.png",
            "attachment": {"attachable_sgid": "$sgid", "filename": "logo.png", "content_type": "image/png", "byte_size": 12}
        }"""
        val current = PreparedUpload.deserialize(future.replace("\"version\": 99", "\"version\": ${PreparedUpload.FORMAT_VERSION}"))
        assertEquals(sgid, current.attachableSgid, "the same body in the current format reads")

        val e = assertFailsWith<BasecampException.Usage> { PreparedUpload.deserialize(future) }
        assertTrue("format 99" in e.message.orEmpty(), e.message)
        assertFailsWith<BasecampException.Usage> { PreparedUpload.deserialize("not json") }
    }

    @Test
    fun anUnreadableFileIsRefusedBeforeAnyRequest() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)

        assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").attachments.uploadFile("/nonexistent/attachments-upload/x.png")
        }
        assertEquals(0, captured.size)
        client.close()
    }

    @Test
    fun authorizeRefusesAFileThatChangedSize() = runTest {
        val client = client(mutableListOf())
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")
        val restored = PreparedUpload.deserialize(attachments.prepareUpload(file.path).serialize())

        file.writeText("hello upload, longer now")

        assertFailsWith<BasecampException.Usage> { attachments.authorize(restored) }
        client.close()
    }

    @Test
    fun prepareUploadRefusesConfigureBeforeAnyRequest() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val options = RequestOptions(configure = { headers.append("X-Native", "1") })

        assertFailsWith<BasecampException.Usage> {
            client.forAccount("12345").attachments.prepareUpload(tempFile("logo.png", "hello upload").path, requestOptions = options)
        }
        assertEquals(0, captured.size)
        client.close()
    }

    @Test
    fun anUnfollowedRedirectDecodesToTheLocationOriginOnly() = runTest {
        val client = client(mutableListOf())
        val attachments = client.forAccount("12345").attachments
        val prepared = attachments.prepareUpload(tempFile("logo.png", "hello upload").path)
        val restored = PreparedUpload.deserialize(prepared.serialize())
        val generic = attachments.prepareUploadDirectUpload(sgid, RequestBody.bytes("x".encodeToByteArray(), "image/png"))
        val headers = mapOf("location" to "https://storage.example.com/blob/key?X-Amz-Signature=sekret-signature")
        val body = "redirect body text with a sekret-body".encodeToByteArray()

        val failures = listOf(
            assertFailsWith<BasecampException> { prepared.decode(302, headers, body) },
            assertFailsWith<BasecampException> { restored.decode(302, headers, body) },
            assertFailsWith<BasecampException> { generic.decode(302, headers, body) },
        )
        for (e in failures) {
            val message = e.message.orEmpty()
            assertTrue("https://storage.example.com" in message, message)
            assertFalse("sekret" in message || "/blob/key" in message, message)
            assertEquals(302, e.httpStatus)
        }
        client.close()
    }

    @Test
    fun aPreparedUploadAnsweredAtAnotherUrlIsNeverSuccess() = runTest {
        val client = client(mutableListOf())
        val attachments = client.forAccount("12345").attachments
        val prepared = attachments.prepareUpload(tempFile("logo.png", "hello upload").path)
        val restored = PreparedUpload.deserialize(prepared.serialize())
        val sent = prepared.url

        // Answered where it was sent: the attachment, for the live and the restored upload alike.
        assertEquals(sgid, prepared.decode(204, sent, sent).attachableSgid)
        assertEquals(sgid, restored.decode(204, sent, sent).attachableSgid)
        // The same resource spelled differently: the host's case, an escaped path character.
        val respelled = sent.replace("3.basecampapi.com", "3.BasecampAPI.com").replace("direct_uploads", "direct%5Fuploads")
        assertEquals(sgid, prepared.decode(204, sent, respelled).attachableSgid)
        // An escaped host character names the same host, as Foundation reads it.
        assertEquals(sgid, prepared.decode(204, sent, sent.replace("3.basecampapi.com", "3.b%61secampapi.com")).attachableSgid)
        // A non-2xx answered where it was sent keeps SPEC §6's mapping and §18's hint.
        assertFailsWith<BasecampException.NotFound> { prepared.decode(404, sent, sent) }

        val elsewhere = listOf(
            "https://storage.example.com/blob/key?X-Amz-Signature=sekret-signature",
            sent.replace("/direct_uploads/", "/direct_uploads/sekret/"),
            "$sent?sekret=1",
            // An empty query is not no query, as Swift's URL.query reads it.
            "$sent?",
        )
        // Repeated keys reordered are another query; an escaped colon in the host is no port.
        val queried = "$sent?x=1&y=2&x=3"
        assertFailsWith<BasecampException.Api> { prepared.decode(204, queried, "$sent?x=1&x=3&y=2") }
        // A host that cannot be decoded is another URL, refused as such.
        assertFailsWith<BasecampException.Api> { prepared.decode(204, sent, sent.replace("3.basecampapi.com", "3.basecamp%api.com")) }
        for (answered in elsewhere) {
            for (upload in listOf(prepared, restored)) {
                val e = assertFailsWith<BasecampException.Api>(answered) { upload.decode(204, sent, answered) }
                assertEquals(204, e.httpStatus)
                assertFalse(e.retryable)
                assertEquals("Start a new upload", e.hint)
                assertFalse("sekret" in e.message.orEmpty(), e.message)
            }
        }
        assertTrue(
            "https://storage.example.com" in
                assertFailsWith<BasecampException.Api> { prepared.decode(204, sent, elsewhere[0]) }.message.orEmpty()
        )
        // A PUT the runtime sent somewhere else answered nothing of this upload's,
        // even where its answer matches the URL it was sent to.
        val rewritten = "https://storage.example.com/blob/key"
        val escapedPort = sent.replace("3.basecampapi.com", "3.basecampapi.com%3A443")
        for (upload in listOf(prepared, restored)) {
            assertFailsWith<BasecampException.Api> { upload.decode(204, escapedPort, escapedPort) }
            val e = assertFailsWith<BasecampException.Api> { upload.decode(204, rewritten, rewritten) }
            assertFalse(e.retryable)
            assertEquals("Start a new upload", e.hint)
        }
        client.close()
    }

    @Test
    fun aPreparedRequestAnsweredAtAnotherUrlIsNeverSuccess() = runTest {
        val client = client(mutableListOf())
        val generic = client.forAccount("12345").attachments
            .prepareUploadDirectUpload(sgid, RequestBody.bytes("x".encodeToByteArray(), "image/png"))

        generic.decode(204, emptyMap(), ByteArray(0), generic.url)
        val e = assertFailsWith<BasecampException.Api> {
            generic.decode(204, emptyMap(), ByteArray(0), "https://storage.example.com/blob/key?sig=sekret")
        }
        assertEquals(204, e.httpStatus)
        assertFalse(e.retryable)
        assertFalse("sekret" in e.message.orEmpty(), e.message)
        assertTrue("https://storage.example.com" in e.message.orEmpty(), e.message)
        client.close()
    }

    @Test
    fun anIpv6BaseUrlSendsItsOwnPreparedUpload() = runTest {
        val captured = mutableListOf<Captured>()
        val engine = MockEngine { request ->
            captured += Captured(request.method, request.url, request.headers, request.body.toByteArray(), null)
            val jsonHeaders = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())
            if (request.method == HttpMethod.Post) respond(createAnswer(), HttpStatusCode.OK, jsonHeaders)
            else respond("", HttpStatusCode.NoContent, jsonHeaders)
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            baseUrl = "http://[::1]:8080"
        }
        val attachments = client.forAccount("12345").attachments
        val prepared = attachments.prepareUpload(tempFile("logo.png", "hello upload").path)

        assertEquals("http://[::1]:8080", prepared.origin)
        val restored = PreparedUpload.deserialize(prepared.serialize())
        attachments.sendPreparedUpload(attachments.authorize(restored))
        assertEquals(HttpMethod.Put, captured.last().method)
        client.close()
    }

    @Test
    fun anEmptyFilenameIsRefusedBeforeAnyRequest() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")

        assertFailsWith<BasecampException.Usage> { attachments.upload("x".encodeToByteArray(), "") }
        assertFailsWith<BasecampException.Usage> { attachments.uploadFile(file.path, filename = "") }
        assertFailsWith<BasecampException.Usage> { attachments.prepareUpload(file.path, filename = "") }
        // The basename of a path ending in a separator is empty too.
        assertFailsWith<BasecampException.Usage> { attachments.uploadFile(file.parent + "/") }
        assertEquals(0, captured.size)
        client.close()
    }

    @Test
    fun everyReadableSourceSendsItsContentMD5AndTheHashReportsNoProgress() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")
        var opened = 0
        val progress = mutableListOf<Long>()
        val stream = RequestBody.stream("image/png", length = 12) {
            opened++
            ByteReadChannel("hello upload".encodeToByteArray())
        }

        attachments.upload("hello upload".encodeToByteArray(), "logo.png", onProgress = { sent, _ -> progress += sent })
        attachments.uploadFile(file.path)
        attachments.upload(RequestBody.file(file.path, "image/png"), "logo.png")
        attachments.upload(stream, "logo.png")

        assertEquals(8, captured.size)
        for (request in captured) {
            val expected = if (request.method == HttpMethod.Put) listOf(helloMD5) else emptyList()
            assertEquals(expected, contentMD5s(request), "${request.method.value} ${request.url}")
            if (request.method == HttpMethod.Put) assertEquals("hello upload", request.body.decodeToString())
        }
        assertEquals(2, opened, "the stream factory is opened once to hash and once to send")
        // The mock engine reports no progress of its own: only the completion the composite adds.
        assertEquals(listOf(12L), progress)
        client.close()
    }

    @Test
    fun aRetriedPutResendsTheSameContentMD5() = runTest {
        val captured = mutableListOf<Captured>()
        var puts = 0
        val engine = MockEngine { request ->
            captured += Captured(request.method, request.url, request.headers, request.body.toByteArray(), null)
            val jsonHeaders = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString())
            when {
                request.method == HttpMethod.Post -> respond(createAnswer(), HttpStatusCode.OK, jsonHeaders)
                puts++ == 0 -> respond("{}", HttpStatusCode.ServiceUnavailable, jsonHeaders)
                else -> respond("", HttpStatusCode.NoContent, jsonHeaders)
            }
        }
        val client = testBasecampClient {
            accessToken("test-token")
            this.engine = engine
            maxRetries = 3
        }

        client.forAccount("12345").attachments.upload(
            RequestBody.stream("image/png", length = 12) { ByteReadChannel("hello upload".encodeToByteArray()) },
            "logo.png",
        )

        val sent = captured.filter { it.method == HttpMethod.Put }
        assertEquals(2, sent.size, "the 503 is retried once")
        for (put in sent) {
            assertEquals(listOf(helloMD5), contentMD5s(put))
            assertEquals("hello upload", put.body.decodeToString())
        }
        client.close()
    }

    @Test
    fun aCallersOwnContentMD5IsReplacedOnThePutAndTheirOptionsAreUntouched() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val headers = mapOf("content-MD5" to "d3Jvbmc=", "X-Trace" to "upload-1")
        val options = RequestOptions(headers = headers)

        client.forAccount("12345").attachments.upload("hello upload".encodeToByteArray(), "logo.png", requestOptions = options)

        val (create, put) = captured
        assertEquals(listOf(helloMD5), contentMD5s(put))
        assertEquals("upload-1", put.headers["X-Trace"])
        // The create goes with the caller's options as given: no Content-MD5 of the SDK's.
        assertEquals(listOf("d3Jvbmc="), contentMD5s(create))
        assertEquals(headers, options.headers, "the caller's options are not changed")
        client.close()
    }

    @Test
    fun aPreparedUploadCarriesItsContentMD5ThroughSerialization() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val attachments = client.forAccount("12345").attachments
        val file = tempFile("logo.png", "hello upload")
        val options = RequestOptions(headers = mapOf("CONTENT-md5" to "d3Jvbmc="))

        val prepared = attachments.prepareUpload(file.path, requestOptions = options)

        assertEquals(helloMD5, prepared.contentMD5)
        assertEquals(listOf(helloMD5), prepared.headers.entries().filter { it.key.equals("Content-MD5", true) }.flatMap { it.value })
        assertEquals(emptyList(), contentMD5s(captured[0]).filter { it == helloMD5 }, "the create carries no computed Content-MD5")

        val restored = PreparedUpload.deserialize(prepared.serialize())
        assertEquals(helloMD5, restored.contentMD5)
        val reauthorized = attachments.authorize(restored)
        assertEquals(helloMD5, reauthorized.headers["Content-MD5"])

        val beforeRestored = captured.size
        attachments.sendPreparedUpload(restored)
        assertEquals(beforeRestored + 1, captured.size, "the restored upload sends one PUT")
        assertEquals(HttpMethod.Put, captured.last().method)
        assertEquals(listOf(helloMD5), contentMD5s(captured.last()))

        // One serialized before uploads carried the header still reads; its file is hashed then, so its PUT carries it.
        val older = """{
            "version": 1,
            "account_id": "12345",
            "origin": "https://3.basecampapi.com",
            "file_path": "${file.path}",
            "attachment": {"attachable_sgid": "$sgid", "filename": "logo.png", "content_type": "image/png", "byte_size": 12}
        }"""
        val legacy = PreparedUpload.deserialize(older)
        assertEquals(null, legacy.contentMD5)
        val legacyAuthorized = attachments.authorize(legacy)
        assertEquals(helloMD5, legacyAuthorized.headers["Content-MD5"])
        assertEquals(helloMD5, legacyAuthorized.contentMD5, "authorize keeps the digest it computed")
        assertTrue("content_md5" in legacyAuthorized.serialize())
        val beforeLegacy = captured.size
        attachments.sendPreparedUpload(legacy)
        assertEquals(beforeLegacy + 1, captured.size, "the legacy upload sends one PUT")
        assertEquals(HttpMethod.Put, captured.last().method)
        assertEquals(listOf(helloMD5), contentMD5s(captured.last()))
        client.close()
    }

    @Test
    fun anUnreadableStreamFailsBeforeAnythingIsStaged() = runTest {
        val captured = mutableListOf<Captured>()
        val client = client(captured)
        val broken = RequestBody.stream("image/png", length = 12) { throw IllegalStateException("gone") }

        assertFailsWith<IllegalStateException> { client.forAccount("12345").attachments.upload(broken, "logo.png") }
        assertEquals(0, captured.size)
        client.close()
    }
}
