package com.basecamp.sdk.generator

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/**
 * Pins how a raw-body (octet-stream) operation reaches the wire, whatever its
 * verb. The PUT branch once sent a bare `httpPut(path)`, so the generated
 * `uploadDirectUpload` took the file's bytes and dropped them: the request
 * went out empty, answered 204, and no conformance case looked at its body.
 * Run against the real spec, so a new raw-body operation is covered the day
 * it is added.
 */
class RawBodyEmissionTest {

    private val api = OpenApiParser(
        Json { ignoreUnknownKeys = true }.parseToJsonElement(File("../../openapi.json").readText()) as JsonObject
    )
    private val services = OperationParser(api, PathItems.generatedVerbs("../../spec/generated-verbs.json"))
        .groupOperations()
    private val emitter = ServiceEmitter(api)

    private val attachments = emitter.generateService(services.getValue("Attachments"))

    /** Each generated method's source, from its KDoc to its closing brace. */
    private fun methods(source: String): List<String> =
        source.split("\n    /**").drop(1)

    @Test
    fun everyRawBodyOperationSendsItsBody() {
        val rawBodyServices = services.values.filter { s -> s.operations.any { it.bodyContentType == "octet-stream" } }
        assertTrue(rawBodyServices.isNotEmpty(), "the spec has raw-body operations")
        for (service in rawBodyServices) {
            val source = emitter.generateService(service)
            for (op in service.operations.filter { it.bodyContentType == "octet-stream" }) {
                val bodies = methods(source).filter { "operation = \"${op.operationId}\"" in it }
                assertEquals(3, bodies.size, "${op.operationId}: bytes, RequestBody and prepared variants")
                for (method in bodies) {
                    val sendsBody = listOf("data, contentType", "body,", ", body)").any { it in method }
                    assertTrue(sendsBody, "${op.operationId} must pass its body to the wire:\n$method")
                }
            }
        }
    }

    @Test
    fun createAttachmentNamesItsOperation() {
        // The name is what keys the POST (SPEC §13 "Idempotency Keys") and
        // finds its retry policy, on the default path as on every other.
        assertTrue(
            "httpPostBinary(\"/attachments.json\" + qs, data, contentType, operationName = info.operation)" in attachments,
            attachments,
        )
    }

    @Test
    fun uploadDirectUploadPutsItsBytes() {
        assertTrue(
            "httpPutBinary(\"/attachments/direct_uploads/${'$'}{pathSegment(attachableSgid)}.json\", data, contentType, operationName = info.operation)" in attachments,
            attachments,
        )
        assertTrue(
            "httpPutBody(\"/attachments/direct_uploads/${'$'}{pathSegment(attachableSgid)}.json\", body, operationName = info.operation)" in attachments,
            attachments,
        )
        assertFalse("httpPut(\"/attachments/direct_uploads/" in attachments, "no bodiless PUT")
    }

    @Test
    fun uploadDirectUploadHasAPreparedSibling() {
        assertTrue(
            "suspend fun prepareUploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions = RequestOptions.Default): PreparedRequest<Unit> {" in attachments,
            attachments,
        )
        assertTrue(
            "return prepare(info, requestOptions, \"PUT\", \"/attachments/direct_uploads/${'$'}{pathSegment(attachableSgid)}.json\", body) { }" in attachments,
            attachments,
        )
    }

    @Test
    fun attachmentsIsExtensibleAndHandWritten() {
        assertTrue(attachments.contains("open class AttachmentsService(client: AccountClient)"))
        assertEquals("com.basecamp.sdk.services.AttachmentsService", HAND_WRITTEN_SERVICES["Attachments"])
    }
}
