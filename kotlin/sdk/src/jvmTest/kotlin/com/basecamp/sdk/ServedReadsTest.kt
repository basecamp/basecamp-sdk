package com.basecamp.sdk

import com.basecamp.sdk.generated.campfires
import com.basecamp.sdk.generated.cardTables
import com.basecamp.sdk.generated.cloudFiles
import com.basecamp.sdk.generated.comments
import com.basecamp.sdk.generated.documents
import com.basecamp.sdk.generated.everything
import com.basecamp.sdk.generated.googleDocuments
import com.basecamp.sdk.generated.models.Comment
import com.basecamp.sdk.generated.models.RecordingStatus
import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.myNotifications
import com.basecamp.sdk.generated.people
import com.basecamp.sdk.generated.recordings
import com.basecamp.sdk.generated.search
import com.basecamp.sdk.generated.todos
import com.basecamp.sdk.generated.uploads
import com.basecamp.sdk.generated.vaults
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/**
 * Fields BC3 serves on chat lines, comments and Docs & Files items, read
 * through the generated services from the shared fixtures. JVM-only because
 * `commonTest` has no filesystem.
 */
class ServedReadsTest {

    private fun fixture(name: String): String {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return File(requireNotNull(dir) { "could not locate repo root" }, "spec/fixtures/$name").readText()
    }

    private suspend fun <T> serving(body: String, call: suspend (AccountClient) -> T): T {
        val client = testBasecampClient {
            accessToken("test-token")
            engine = MockEngine {
                respond(body, HttpStatusCode.OK, headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()))
            }
        }
        return try {
            call(client.forAccount("195539477"))
        } finally {
            client.close()
        }
    }

    private fun checkBoostsAndReplies(comments: List<Comment>, title: String?, type: RecordingType?) {
        val (boosted, reply, orphan) = comments
        assertEquals(2, boosted.boosts?.size)
        assertEquals("Victor Cooper", boosted.boosts?.first()?.booster?.name)
        assertNull(boosted.originalId)
        assertNull(boosted.excerpt)
        assertNull(boosted.original)

        assertEquals(emptyList(), reply.boosts)
        assertEquals(boosted.id, reply.originalId)
        assertEquals("Super excited to get going!", reply.excerpt)
        val original = assertNotNull(reply.original)
        assertEquals(boosted.id, original.id)
        assertEquals(RecordingStatus.ACTIVE, original.status)
        assertEquals(boosted.createdAt, original.createdAt)
        assertEquals(boosted.url, original.url)
        assertEquals(boosted.appUrl, original.appUrl)
        assertEquals(boosted.content, original.content)
        assertEquals(boosted.creator.name, original.creator.name)
        assertEquals(title, original.title)
        assertEquals(type, original.type)
        assertEquals(1, original.contentAttachments.size)

        assertEquals(1069479370L, orphan.originalId)
        assertEquals("Great job", orphan.excerpt)
        assertNull(orphan.original)
    }

    @Test
    fun commentsListCarriesBoostsAndReplies() = runTest {
        val comments = serving(fixture("comments/replies_list.json")) { it.comments.list(1) }
        checkBoostsAndReplies(comments, "Re: We won Leto!", RecordingType.COMMENT)
    }

    /** `title` and `type` are optional, and BC3 sent neither before #15104. */
    @Test
    fun readsAnOriginalWithoutTitleAndType() = runTest {
        val comments = Json.parseToJsonElement(fixture("comments/replies_list.json")).jsonArray.map { it.jsonObject }
        val original = comments[1].getValue("original").jsonObject - "title" - "type"
        val body = JsonArray(listOf(comments[0], JsonObject(comments[1] + ("original" to JsonObject(original))), comments[2]))
        checkBoostsAndReplies(serving(body.toString()) { it.comments.list(1) }, null, null)
    }

    @Test
    fun aCommentWithoutBoostsOrAnOriginal() = runTest {
        val comment = serving(fixture("comments/get.json")) { it.comments.get(1) }
        assertNull(comment.boosts)
        assertNull(comment.originalId)
        assertNull(comment.excerpt)
        assertNull(comment.original)
    }

    @Test
    fun chatLinesCarryUuidAndFileFields() = runTest {
        val lines = serving(fixture("campfires/gallery_lines.json")) { it.campfires.listLines(1) }
        val (gallery, _, reply) = lines

        assertEquals(listOf("gallery-4f1c", null, "reply-9b2e"), lines.map { it.uuid })
        assertEquals("Leto hinges", gallery.title)
        val files = assertNotNull(gallery.attachments)
        assertEquals(listOf(204800L, 5242880L, 512L), files.map { it.byteSize })
        assertEquals(listOf(1024, null, null), files.map { it.width })
        assertEquals(listOf(768, null, null), files.map { it.height })
        assertEquals(listOf("sample-key-hinge", "sample-key-demo", "sample-key-parts"), files.map { it.key })
        assertEquals(listOf(true, true, false), files.map { it.previewable })
        assertEquals(listOf(null, true, null), files.map { it.processingPreview })
        assertEquals("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full", files[0].previewUrl)
        assertEquals("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card", files[0].thumbnailUrl)
        assertEquals("sample-key-hinge", reply.original?.attachments?.single()?.key)
    }

    @Test
    fun aChatLineWithoutUuidOrFileFields() = runTest {
        val line = serving(fixture("campfires/upload_line_get.json")) { it.campfires.getLine(1, 2) }
        assertNull(line.uuid)
        val file = assertNotNull(line.attachments).single()
        assertNull(file.width)
        assertNull(file.height)
        assertNull(file.key)
        assertNull(file.previewable)
        assertNull(file.processingPreview)
    }

    @Test
    fun docsAndFilesItemsCarryColor() = runTest {
        val reads = listOf<Triple<String, String, suspend (AccountClient) -> String?>>(
            Triple("vaults", "blue") { it.vaults.get(1).color },
            Triple("documents", "green") { it.documents.get(1).color },
            Triple("uploads", "orange") { it.uploads.get(1).color },
            Triple("cloud_files", "aqua") { it.cloudFiles.cloudFile(1).color },
            Triple("google_documents", "purple") { it.googleDocuments.googleDocument(1).color },
        )
        for ((name, color, read) in reads) {
            val body = Json.parseToJsonElement(fixture("$name/get.json")).jsonObject
            assertEquals(color, serving(body.toString(), read), name)
            assertNull(serving(JsonObject(body + ("color" to JsonNull)).toString(), read), name)
            assertNull(serving(JsonObject(body - "color").toString(), read), name)
        }
    }

    @Test
    fun everythingFilesCarryColor() = runTest {
        val files = serving(fixture("everything/files.json")) { it.everything.everythingFiles() }
        assertEquals(listOf("orange", null, null), files.map { it.color })
    }

    @Test
    fun anAttachedFileCarriesItsPreviews() = runTest {
        val (upload, _, attached) = serving(fixture("everything/files.json")) { it.everything.everythingFiles() }
        assertEquals(listOf(null, null, null), listOf(upload.previewable, upload.previewUrl, upload.thumbnailUrl))
        assertEquals(true, attached.previewable)
        assertEquals("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full", attached.previewUrl)
        assertEquals("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card", attached.thumbnailUrl)
    }

    @Test
    fun aFileInATodosNotesCarriesItsCaption() = runTest {
        val todo = serving(fixture("todos/get.json")) { it.todos.get(1) }
        assertEquals(listOf("The locator board, front side", null), todo.descriptionAttachments.map { it.caption })
    }

    @Test
    fun chatLinesCarrySoundPictureAndLanguage() = runTest {
        val (play, code) = serving(fixture("campfires/play_and_code_lines.json")) { it.campfires.listLines(1) }
        assertEquals("https://3.basecamp.com/sounds/nyan.mp3", play.soundUrl)
        assertEquals("https://3.basecamp.com/images/nyan.gif", play.imageUrl)
        assertNull(play.content)
        assertNull(play.language)
        val original = assertNotNull(play.original)
        assertEquals(listOf("ruby", null, null), listOf(original.language, original.soundUrl, original.imageUrl))
        assertEquals(listOf("ruby", null, null), listOf(code.language, code.soundUrl, code.imageUrl))
        assertEquals("https://3.basecamp.com/sounds/trombone.mp3", code.original?.soundUrl)
        assertEquals("https://3.basecamp.com/images/trombone.gif", code.original?.imageUrl)
    }

    @Test
    fun aPersonalAgentCarriesItsBoss() = runTest {
        val boss = serving(fixture("people/get-personal-agent.json")) { it.people.get(1) }.boss
        assertEquals(1049715915L to "Victor Cooper", boss?.id to boss?.name)
    }

    @Test
    fun aMessageFoundBySearchCarriesItsCategory() = runTest {
        val (message, todo) = serving(fixture("search/results.json")) { it.search.search("leto") }
        assertEquals("Announcement", message.category?.name)
        assertNull(todo.category)
    }

    @Test
    fun aCardTableCarriesItsStreamName() = runTest {
        val table = serving(fixture("cards/card_table.json")) { it.cardTables.get(1) }
        assertEquals("InNhbXBsZS1jYXJkLXRhYmxlLXN0cmVhbSI=--sample-signature", table.signedStreamName)
    }

    @Test
    fun backlinksCarryTheTextAroundTheLink() = runTest {
        val (todo, line) = serving(fixture("recordings/backlinks.json")) { it.recordings.listBacklinks(1) }
        assertEquals(RecordingType.TODO, todo.type)
        assertEquals("Research findings", todo.excerptHighlight)
        assertNotNull(todo.referencedAt)
        assertNull(todo.pingTitle)
        assertEquals(listOf(null, null, "Annie B."), listOf(line.excerpt, line.excerptHighlight, line.pingTitle))
    }

    @Test
    fun unreadsNameWhatIsUnread() = runTest {
        val unreads = serving(fixture("my_notifications/unreads.json")) { it.myNotifications.myUnreads() }
        assertEquals(listOf("inbox", "pings"), unreads.map { it.section })
    }
}
