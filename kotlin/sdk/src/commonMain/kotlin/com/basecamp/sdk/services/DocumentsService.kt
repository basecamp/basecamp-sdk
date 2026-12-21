package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.generated.models.Document
import com.basecamp.sdk.generated.services.ReplaceDocumentPartialBody
import com.basecamp.sdk.generated.services.UpdateDocumentBody

/**
 * A document's writable state, the receiver of the [DocumentsService.edit]
 * block.
 *
 * [title] and [content] start as the values the GET read, so the block can
 * inspect them. Only the fields the block assigns are sent: assigning one
 * records it, even when the value is the one already read, and a field the
 * block leaves alone stays off the wire, so Basecamp keeps it. Clearing a
 * field means assigning it `""`.
 */
class DocumentFields internal constructor(
    title: String,
    content: String,
) {
    private val assigned = mutableSetOf<String>()

    /** Plain-text title. Assign `""` to clear — the document then reads back as "Untitled". */
    var title: String = title
        set(value) { assigned += "title"; field = value }

    /** Rich text body (HTML). Assign `""` to clear. */
    var content: String = content
        set(value) { assigned += "content"; field = value }

    /** The body of what the block assigned: an unassigned field is null, so it stays off the wire. */
    internal fun assignedBody(): ReplaceDocumentPartialBody = ReplaceDocumentPartialBody(
        title = title.takeIf { "title" in assigned },
        content = content.takeIf { "content" in assigned },
    )

    internal val isAssigned: Boolean get() = assigned.isNotEmpty()
}

/**
 * Documents service with [update] and [edit] on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field an update leaves out (basecamp/bc3#15113), so
 * [update] is one PUT of the fields the caller set, and [edit] is a GET and a
 * PUT of the fields its block assigned. Both send through the same wire
 * operation as `replace` (`ReplaceDocument`), so hooks observe it, not a
 * synthetic composite. `replace` writes the whole writable state: it sends an
 * unset title or content as cleared.
 */
class DocumentsService(client: AccountClient) :
    com.basecamp.sdk.generated.services.DocumentsService(client) {

    /**
     * Sets the given fields on a document in one PUT. A null field is not
     * sent, so Basecamp keeps it; an explicit `""` clears. A body that sets
     * neither field is sent empty, and Basecamp answers it with the document
     * unchanged.
     *
     * It reads nothing, so without [UpdateDocumentBody.contentVersion] it
     * overwrites an edit someone saved after your read. Set it from that read to
     * have the update refused instead, with
     * [com.basecamp.sdk.BasecampException.ContentVersionConflict].
     */
    suspend fun update(
        documentId: Long,
        body: UpdateDocumentBody,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): Document = replacePartial(
        documentId,
        ReplaceDocumentPartialBody(title = body.title, content = body.content, contentVersion = body.contentVersion),
        requestOptions = requestOptions,
    )

    /**
     * Edits a document through a block: GETs the current document, runs the
     * block with its writable state ([DocumentFields]) as receiver, and PUTs
     * only the fields the block assigned. A field the block leaves alone is
     * not sent, so Basecamp keeps it; clearing one means assigning it `""`. A
     * block that assigns nothing sends no PUT, and `edit` returns the document
     * it read. If the block throws, nothing is written.
     *
     * The PUT carries the `contentVersion` the GET read. If anyone edits the title
     * or content between the two, `edit` throws
     * [com.basecamp.sdk.BasecampException.ContentVersionConflict] and saves
     * nothing, whichever field the block assigned. Call `edit` again to run the
     * block on the document as it is now; `edit` never does so by itself.
     *
     * ```kotlin
     * account.documents.edit(documentId) {
     *     title = "🚨 $title"
     *     content = "" // clears the body
     * }
     * ```
     */
    suspend fun edit(documentId: Long, block: DocumentFields.() -> Unit): Document =
        edit(documentId, RequestOptions.Default, block)

    /**
     * [edit] carrying [requestOptions] to both of its calls, the GET and the
     * PUT. Options come before the block so the trailing-lambda form stays.
     */
    suspend fun edit(documentId: Long, requestOptions: RequestOptions, block: DocumentFields.() -> Unit): Document {
        val document = get(documentId, requestOptions = requestOptions.forEditRead())
        val fields = DocumentFields(title = document.title, content = document.content ?: "").apply(block)
        return if (fields.isAssigned) {
            val body = fields.assignedBody().copy(contentVersion = document.contentVersion)
            replacePartial(documentId, body, requestOptions = requestOptions)
        } else {
            document
        }
    }
}
