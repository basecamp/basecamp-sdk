package com.basecamp.sdk

import com.basecamp.sdk.generated.attachments
import com.basecamp.sdk.generated.models.CreateAttachmentResponseContent
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * What `attachments.create` returns, read through the shared fixtures in
 * `spec/fixtures/attachments/`. JVM-only because `commonTest` has no filesystem.
 */
class AttachmentCreateTest {

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    private suspend fun create(fixture: String): CreateAttachmentResponseContent {
        val answer = File(repoRoot(), "spec/fixtures/attachments/$fixture").readText()
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine {
                respond(
                    answer,
                    HttpStatusCode.Created,
                    headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        try {
            return client.forAccount("195539477").attachments.create(byteArrayOf(1), "image/png", "company-logo.png")
        } finally {
            client.close()
        }
    }

    @Test
    fun returnsTheWholeAttachment() = runTest {
        val logo = create("create_full.json")

        assertEquals(1046628515L, logo.id)
        assertNotNull(logo.sgid)
        assertEquals(logo.attachableSgid, logo.sgid)
        assertEquals("c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff", logo.key)
        assertEquals("image/png", logo.contentType)
        assertEquals(1281L, logo.byteSize)
        assertEquals("company-logo.png", logo.filename)
        assertEquals(true, logo.previewable)
        assertNull(logo.processingPreview)
        // Spelled 164.0 on the wire.
        assertEquals(164, logo.width)
        assertEquals(39, logo.height)
        assertNull(logo.caption)
        assertEquals(
            "https://preview.3.basecamp.com/195539477/blobs/c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff/previews/full",
            logo.previewUrl,
        )
        assertNotNull(logo.thumbnailUrl)
        assertNotNull(logo.statusUrl)
        assertNotNull(logo.downloadUrl)
    }

    @Test
    fun readsNullDimensionsWhileThePreviewIsBeingMade() = runTest {
        val video = create("create_processing.json")

        assertEquals(true, video.processingPreview)
        assertNull(video.width)
        assertNull(video.height)
    }

    /** The answer before BC3 #15097. */
    @Test
    fun readsAnAnswerWithAttachableSgidAlone() = runTest {
        val sparse = create("create.json")

        assertEquals(CreateAttachmentResponseContent(attachableSgid = assertNotNull(sparse.attachableSgid)), sparse)
    }
}
