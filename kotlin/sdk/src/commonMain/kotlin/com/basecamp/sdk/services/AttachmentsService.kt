package com.basecamp.sdk.services

import com.basecamp.sdk.AccountClient
import com.basecamp.sdk.BasecampException
import com.basecamp.sdk.PreparedRequest
import com.basecamp.sdk.RequestBody
import com.basecamp.sdk.RequestOptions
import com.basecamp.sdk.contentMD5
import com.basecamp.sdk.fileLength
import com.basecamp.sdk.generated.models.CreateDirectUploadResponseContent
import com.basecamp.sdk.generated.services.CreateDirectUploadBody
import com.basecamp.sdk.isSameOrigin
import com.basecamp.sdk.preparedAnswerError
import com.basecamp.sdk.refuseConfigureOnPrepared
import io.ktor.http.Headers
import io.ktor.http.HttpMethod
import io.ktor.http.Url
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** Upload progress: bytes sent so far, of the upload's total. */
typealias UploadProgress = (sent: Long, total: Long) -> Unit

/**
 * Attachments, with the direct-upload ladder on top of the generated surface
 * (SPEC.md §18 "Attachment Uploads"):
 *
 * - [upload] — `createDirectUpload` then `uploadDirectUpload`, the PUT
 *   addressed by sgid on the client's own base URL. `direct_upload.url` from
 *   the create is never followed, so the credential never leaves the
 *   configured origin. The PUT carries the bytes' `Content-MD5` (RFC 1864),
 *   hashed before the create: once bc3 has stored the file, it answers a
 *   repeat PUT 204 only when that header names the stored file, so the SDK's
 *   own resend of the PUT, or the caller's after a lost answer, is safe.
 * - [prepareUpload] / [authorize] / [sendPreparedUpload] — the same PUT
 *   prepared for an app's own transfer service (SPEC §13 "Prepared Requests").
 *
 * Every request goes through a generated method, so hooks see
 * `CreateDirectUpload` and `UploadDirectUpload` under their own names, and
 * the caller's request options reach both: the create's unchanged, the PUT's
 * as a copy with `Content-MD5` replacing any the caller set, in any case.
 *
 * The generated [uploadDirectUpload] computes nothing: its caller makes a
 * resend safe the same way, with `Content-MD5` in `requestOptions.headers`.
 */
class AttachmentsService(private val client: AccountClient) :
    com.basecamp.sdk.generated.services.AttachmentsService(client) {

    /** Uploads [data] as [filename]; [contentType] defaults to the type its extension names. */
    suspend fun upload(
        data: ByteArray,
        filename: String,
        contentType: String? = null,
        onProgress: UploadProgress? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): UploadedAttachment =
        upload(RequestBody.bytes(data, typeOr(contentType, filename)), filename, onProgress, requestOptions)

    /**
     * Uploads the file at [path], read as it is sent. [filename] defaults to
     * its last path segment, [contentType] to the type its extension names.
     *
     * @throws BasecampException.Usage if the file cannot be read, before any request.
     */
    suspend fun uploadFile(
        path: String,
        filename: String? = null,
        contentType: String? = null,
        onProgress: UploadProgress? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): UploadedAttachment {
        val name = filename ?: basename(path)
        requireReadable(path)
        return upload(RequestBody.file(path, typeOr(contentType, name)), name, onProgress, requestOptions)
    }

    /**
     * Uploads [body] — bytes, a file or a stream — as [filename], with the
     * body's own content type. A stream must carry its length: the create
     * names the byte size before any byte is sent.
     *
     * The body is read once for its `Content-MD5` before the create, without
     * progress reports, then again for the PUT (and for each resend of it): a
     * file is opened twice, a stream's factory called twice. Every body this
     * SDK takes can be read again (a stream is a factory of fresh channels), so
     * every PUT carries the header. (SPEC §18 sends a one-shot stream, which
     * could not be read twice without holding it, without the header; this
     * SDK takes none.)
     *
     * @throws BasecampException.Usage for a body of unknown length or a blank
     *   filename, before any request. A body that fails to read fails here too,
     *   before anything is staged.
     */
    suspend fun upload(
        body: RequestBody,
        filename: String,
        onProgress: UploadProgress? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): UploadedAttachment {
        val size = body.length ?: throw BasecampException.Usage(
            "An upload needs its exact byte size before it starts; give the stream's length"
        )
        // A blank type is no type: the extension's stands in, on the create and the PUT alike.
        val typed = if (body.contentType.isBlank()) body.withContentType(contentTypeFor(filename)) else body
        requireFilename(filename)
        val md5 = contentMD5(typed)
        val attachment = createFor(filename, typed.contentType, size, requestOptions)
        put(attachment.attachableSgid, typed, size, md5, onProgress, requestOptions)
        return attachment
    }

    /**
     * Creates the direct upload for the file at [path] and returns its PUT
     * unsent, authorized now, for the app's own transfer service. The file is
     * hashed before the create, and the PUT carries its `Content-MD5`.
     *
     * @throws BasecampException.Usage if the file cannot be read, before any request.
     */
    suspend fun prepareUpload(
        path: String,
        filename: String? = null,
        contentType: String? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): PreparedUpload {
        refuseConfigureOnPrepared(requestOptions)
        val name = filename ?: basename(path)
        val size = requireReadable(path)
        requireFilename(name)
        val type = typeOr(contentType, name)
        val md5 = contentMD5(RequestBody.file(path, type))
        val attachment = createFor(name, type, size, requestOptions)
        val prepared = PreparedUpload(client.accountId, originOf(client.parent.config.baseUrl), path, attachment, md5, null)
        return authorize(prepared, requestOptions)
    }

    /**
     * Builds [prepared]'s PUT again with this client's current credentials:
     * after a relaunch (a deserialized upload carries none), or after a 401.
     * It carries the `Content-MD5` [prepared] was hashed with; one serialized
     * before uploads carried it has its file hashed now, and the result keeps
     * that digest, so serializing it again carries the header.
     *
     * @throws BasecampException.Usage when [prepared] belongs to another account or origin.
     */
    suspend fun authorize(
        prepared: PreparedUpload,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): PreparedUpload {
        checkOwnership(prepared)
        requireUnchanged(prepared)
        val md5 = contentMD5Of(prepared)
        val request = prepareUploadDirectUpload(
            prepared.attachableSgid,
            RequestBody.file(prepared.filePath, prepared.contentType),
            withContentMD5(requestOptions, md5),
        )
        return prepared.withRequest(request, md5)
    }

    /**
     * Sends [prepared]'s PUT in this process, through the generated
     * `uploadDirectUpload`, with this client's current credentials.
     *
     * @throws BasecampException.Usage when [prepared] belongs to another account
     *   or origin, or its file no longer has the size it was prepared with.
     */
    suspend fun sendPreparedUpload(
        prepared: PreparedUpload,
        onProgress: UploadProgress? = null,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): UploadedAttachment {
        checkOwnership(prepared)
        val size = requireUnchanged(prepared)
        put(
            prepared.attachableSgid, RequestBody.file(prepared.filePath, prepared.contentType), size,
            contentMD5Of(prepared), onProgress, requestOptions,
        )
        return prepared.attachment
    }

    /**
     * [prepared]'s `Content-MD5`: the one it was hashed with, or, for one
     * serialized before uploads carried it, its file's, hashed now. Without
     * the header a resend of a file bc3 already stored is refused (403).
     */
    private suspend fun contentMD5Of(prepared: PreparedUpload): String =
        prepared.contentMD5 ?: contentMD5(RequestBody.file(prepared.filePath, prepared.contentType))

    /** The prepared file's size, refused when it no longer matches the size the upload was created with. */
    private fun requireUnchanged(prepared: PreparedUpload): Long {
        val size = requireReadable(prepared.filePath)
        if (size != prepared.byteSize) {
            throw BasecampException.Usage(
                "The file changed size since it was prepared (${prepared.byteSize} bytes, now $size); start a new upload"
            )
        }
        return size
    }

    private suspend fun createFor(
        filename: String,
        contentType: String,
        size: Long,
        requestOptions: RequestOptions,
    ): UploadedAttachment {
        val blob = buildJsonObject {
            put("filename", filename)
            put("byte_size", size)
            put("content_type", contentType)
        }
        val created = try {
            createDirectUpload(CreateDirectUploadBody(blob = blob), requestOptions)
        } catch (e: BasecampException) {
            throw hinted(e, CREATE_HINTS)
        }
        return uploadedAttachment(created, filename, contentType, size)
    }

    private suspend fun put(
        attachableSgid: String,
        body: RequestBody,
        size: Long,
        contentMD5: String?,
        onProgress: UploadProgress?,
        requestOptions: RequestOptions,
    ) {
        var reported = -1L
        val sent = onProgress?.let { report ->
            body.withProgress { bytes, _ ->
                reported = bytes
                report(bytes, size)
            }
        } ?: body
        try {
            uploadDirectUpload(attachableSgid, sent, withContentMD5(requestOptions, contentMD5))
        } catch (e: BasecampException) {
            throw hinted(e, PUT_HINTS)
        }
        // A transport that reports no progress still reports completion.
        if (onProgress != null && reported != size) onProgress(size, size)
    }

    private fun checkOwnership(prepared: PreparedUpload) {
        val baseUrl = client.parent.config.baseUrl
        if (prepared.accountId != client.accountId || !isSameOrigin(prepared.origin, baseUrl)) {
            throw BasecampException.Usage(
                "This prepared upload belongs to account ${prepared.accountId} at ${prepared.origin}, " +
                    "not this client's ${client.accountId} at ${originOf(baseUrl)}"
            )
        }
    }

    internal companion object {
        const val HINT_STORAGE_LIMIT =
            "The account has reached its storage limit. Free up space or upgrade before uploading."
        const val HINT_CLOSED =
            "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload."
        const val HINT_ALREADY_UPLOADED =
            "This direct upload already holds a file, or you can't upload to it. Start a new upload."

        val CREATE_HINTS = mapOf(507 to HINT_STORAGE_LIMIT)
        val PUT_HINTS = mapOf(404 to HINT_CLOSED, 403 to HINT_ALREADY_UPLOADED)

        /**
         * The PUT's options: a copy of the caller's with [contentMD5] as the
         * only `Content-MD5`, whatever case the caller wrote theirs in. The
         * caller's object, and so the create's options, stay as they were.
         */
        fun withContentMD5(requestOptions: RequestOptions, contentMD5: String?): RequestOptions =
            contentMD5?.let { requestOptions.replacingHeader(CONTENT_MD5, it) } ?: requestOptions

        private const val CONTENT_MD5 = "Content-MD5"

        fun requireFilename(filename: String) {
            if (filename.isBlank()) {
                throw BasecampException.Usage("An upload needs a filename; none was given or the path has no last segment")
            }
        }

        /**
         * [e] with the SPEC §18 hint for its status when it carries none,
         * keeping its type, code, message and request id.
         */
        fun hinted(e: BasecampException, hints: Map<Int, String>): BasecampException {
            val hint = e.httpStatus?.let { hints[it] }
            val message = e.message ?: ""
            return when {
                // A blank server hint (an empty error_description) is no hint.
                hint == null || !e.hint.isNullOrBlank() -> e
                e is BasecampException.LimitExceeded -> BasecampException.LimitExceeded(message, hint, e.requestId)
                e is BasecampException.NotFound -> BasecampException.NotFound(message, hint, e.requestId, e)
                e is BasecampException.Forbidden -> BasecampException.Forbidden(message, hint, e.requestId, e)
                else -> e
            }
        }

        private val EXTENSION_TYPES = mapOf(
            "png" to "image/png", "jpg" to "image/jpeg", "jpeg" to "image/jpeg", "gif" to "image/gif",
            "webp" to "image/webp", "svg" to "image/svg+xml", "heic" to "image/heic", "heif" to "image/heif",
            "bmp" to "image/bmp", "tif" to "image/tiff", "tiff" to "image/tiff", "ico" to "image/vnd.microsoft.icon",
            "pdf" to "application/pdf", "txt" to "text/plain", "md" to "text/markdown", "csv" to "text/csv",
            "html" to "text/html", "htm" to "text/html", "css" to "text/css", "js" to "text/javascript",
            "json" to "application/json", "xml" to "application/xml", "zip" to "application/zip",
            "gz" to "application/gzip", "tar" to "application/x-tar", "rtf" to "application/rtf",
            "doc" to "application/msword",
            "docx" to "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "xls" to "application/vnd.ms-excel",
            "xlsx" to "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            "ppt" to "application/vnd.ms-powerpoint",
            "pptx" to "application/vnd.openxmlformats-officedocument.presentationml.presentation",
            "key" to "application/vnd.apple.keynote", "pages" to "application/vnd.apple.pages",
            "numbers" to "application/vnd.apple.numbers",
            "mp3" to "audio/mpeg", "m4a" to "audio/mp4", "wav" to "audio/wav", "ogg" to "audio/ogg",
            "mp4" to "video/mp4", "m4v" to "video/x-m4v", "mov" to "video/quicktime", "webm" to "video/webm",
            "avi" to "video/x-msvideo",
        )

        /** The type [filename]'s extension names, else application/octet-stream (bc3 sniffs it itself). */
        fun contentTypeFor(filename: String): String =
            filename.substringAfterLast('.', "").lowercase().let { EXTENSION_TYPES[it] } ?: "application/octet-stream"

        /** [contentType], unless it is null or blank: then the type [filename]'s extension names. */
        fun typeOr(contentType: String?, filename: String): String =
            contentType?.takeIf { it.isNotBlank() } ?: contentTypeFor(filename)

        fun basename(path: String): String = path.substringAfterLast('/').substringAfterLast('\\')

        fun originOf(baseUrl: String): String = com.basecamp.sdk.originOf(Url(baseUrl))

        fun requireReadable(path: String): Long =
            fileLength(path) ?: throw BasecampException.Usage("Cannot read the file to upload: $path")

        /**
         * The create's answer as an [UploadedAttachment]; filename, content
         * type and size fall back to what the caller sent. An answer without
         * an `attachable_sgid` is SPEC §6's malformed body.
         */
        fun uploadedAttachment(created: CreateDirectUploadResponseContent, filename: String, contentType: String, size: Long): UploadedAttachment {
            // An absent attachable_sgid already failed the typed decode; an empty one decodes, and is refused alike.
            val sgid = created.attachableSgid.takeIf { it.isNotEmpty() }
                ?: throw BasecampException.Api.malformedBody(
                    message = "CreateDirectUpload returned no attachable_sgid",
                    decodeFailure = SerializationException("attachable_sgid is empty"),
                )
            return UploadedAttachment(
                attachableSgid = sgid,
                filename = created.filename ?: filename,
                contentType = created.contentType ?: contentType,
                byteSize = created.byteSize ?: size,
                previewable = created.previewable,
                previewStatusUrl = created.previewStatusUrl,
            )
        }

        internal val json = Json { ignoreUnknownKeys = true }
    }
}

/**
 * An attachment whose direct upload was created (SPEC §18): its sgid can go
 * into a draft at once, but rich text naming it saves only once its PUT has
 * answered.
 */
@Serializable
data class UploadedAttachment(
    @SerialName("attachable_sgid") val attachableSgid: String,
    val filename: String,
    @SerialName("content_type") val contentType: String,
    @SerialName("byte_size") val byteSize: Long,
    val previewable: Boolean? = null,
    @SerialName("preview_status_url") val previewStatusUrl: String? = null,
) {
    /**
     * `<bc-attachment sgid="…"></bc-attachment>`, with ` caption="…"` when
     * [caption] is given, each value escaped for an HTML attribute.
     */
    fun richTextTag(caption: String? = null): String = buildString {
        append("<bc-attachment sgid=\"").append(escapeAttribute(attachableSgid)).append('"')
        if (caption != null) append(" caption=\"").append(escapeAttribute(caption)).append('"')
        append("></bc-attachment>")
    }

    private fun escapeAttribute(value: String): String = buildString {
        for (c in value) {
            when (c) {
                '&' -> append("&amp;")
                '<' -> append("&lt;")
                '>' -> append("&gt;")
                '"' -> append("&quot;")
                '\'' -> append("&#39;")
                else -> append(c)
            }
        }
    }
}

/**
 * A direct upload whose file is still to be sent, for an app's own transfer
 * service (SPEC §13 "Prepared Requests").
 *
 * [method], [url], [headers] and [body] are the PUT, authorized when it was
 * prepared; [decode] maps the answer the transfer service brings back.
 * [serialize] writes the account, origin, sgid, file and its metadata,
 * `Content-MD5` included — never the credential, never the bytes — so a
 * relaunched app can [deserialize] it and have `attachments.authorize` build
 * the PUT again, header and all, with fresh credentials.
 */
class PreparedUpload internal constructor(
    val accountId: String,
    /** The API origin the upload was created on; only that origin's client can send it. */
    val origin: String,
    /** The local file the PUT sends. */
    val filePath: String,
    val attachment: UploadedAttachment,
    /**
     * The file's `Content-MD5` (RFC 1864), hashed when the upload was
     * prepared; the PUT carries it. Null for one serialized before uploads
     * carried it, until `attachments.authorize` hashes its file.
     */
    val contentMD5: String?,
    private val request: PreparedRequest<Unit>?,
) {
    val attachableSgid: String get() = attachment.attachableSgid
    val filename: String get() = attachment.filename
    val contentType: String get() = attachment.contentType
    val byteSize: Long get() = attachment.byteSize

    /** False after [deserialize], until `attachments.authorize` builds the PUT again. */
    val isAuthorized: Boolean get() = request != null

    val method: HttpMethod get() = authorized().method
    val url: String get() = authorized().url
    val headers: Headers get() = authorized().headers
    val body: RequestBody get() = authorized().body!!

    internal fun withRequest(request: PreparedRequest<Unit>, contentMD5: String) =
        PreparedUpload(accountId, origin, filePath, attachment, contentMD5, request)

    private fun authorized(): PreparedRequest<Unit> = request ?: throw BasecampException.Usage(
        "A deserialized upload carries no credentials; build its request with attachments.authorize"
    )

    /**
     * Maps the PUT's answer: a 2xx is the [UploadedAttachment]; anything else
     * is the [BasecampException] SPEC §6 makes of it, with the upload hints of
     * SPEC §18 (a 401 is [BasecampException.Auth]: authorize again).
     */
    fun decode(status: Int, headers: Map<String, String> = emptyMap(), body: ByteArray = ByteArray(0)): UploadedAttachment {
        if (status in 200..299) return attachment
        // A deserialized upload has no request yet; its origin resolves a relative Location.
        val error = preparedAnswerError(request?.url ?: "$origin/", status, headers, body, AttachmentsService.json)
        throw AttachmentsService.hinted(error, AttachmentsService.PUT_HINTS)
    }

    /**
     * As [decode], but first refuses an answer that came from any URL but the
     * one the PUT was sent to: pass the URL it was sent to ([requestUrl], this
     * upload's [url] once authorized) and the URL its response came from
     * ([responseUrl]: OkHttp's `response.request.url`, Ktor's
     * `response.call.request.url`). A prepared upload PUT is never redirected
     * (SPEC §13 "Prepared Requests"): a client that follows a 3xx can bring
     * back a 2xx from wherever it pointed, and that answer is not this
     * upload's, so it is an `api_error` here, never success. This cannot
     * stop the bytes being sent there; send the PUT on a client that does not
     * follow redirects (OkHttp's `followRedirects(false)`) for that. Prefer
     * this overload.
     */
    fun decode(
        status: Int,
        requestUrl: String,
        responseUrl: String,
        headers: Map<String, String> = emptyMap(),
        body: ByteArray = ByteArray(0),
    ): UploadedAttachment {
        // The URL pair is the runtime's word; the upload's own origin is not.
        // A PUT sent anywhere else (a rewritten URL) answered nothing of this
        // upload's, however its answer matches the URL it was sent to.
        val sentHere = runCatching { com.basecamp.sdk.sameOrigin(Url(requestUrl), Url(origin)) }.getOrDefault(false)
        if (!sentHere) {
            throw BasecampException.Api(
                "The upload was sent to another origin, not the account's",
                httpStatus = status,
                hint = "Start a new upload",
                retryable = false,
            )
        }
        com.basecamp.sdk.answeredElsewhere(requestUrl, responseUrl, status, "The upload", hint = "Start a new upload")
            ?.let { throw it }
        return decode(status, headers, body)
    }

    /** A string carrying no credential and no bytes, for a task description or WorkManager Data. */
    fun serialize(): String = AttachmentsService.json.encodeToString(
        Serialized.serializer(),
        Serialized(FORMAT_VERSION, accountId, origin, filePath, attachment, contentMD5),
    )

    override fun toString(): String = "PreparedUpload($accountId, $origin, $filename, $byteSize bytes)"

    @Serializable
    private data class Serialized(
        val version: Int,
        @SerialName("account_id") val accountId: String,
        val origin: String,
        @SerialName("file_path") val filePath: String,
        val attachment: UploadedAttachment,
        // Absent from what an SDK wrote before uploads carried it; the format
        // version stays, since both read the other's.
        @SerialName("content_md5") val contentMD5: String? = null,
    )

    companion object {
        /** The [serialize] format this SDK writes and reads. */
        const val FORMAT_VERSION: Int = 1

        /**
         * Reads what [serialize] wrote. The result carries no credentials:
         * build its request with `attachments.authorize`.
         *
         * @throws BasecampException.Usage for another format version or an unreadable string.
         */
        fun deserialize(serialized: String): PreparedUpload {
            val value = try {
                AttachmentsService.json.decodeFromString(Serialized.serializer(), serialized)
            } catch (e: SerializationException) {
                throw BasecampException.Usage("Not a serialized prepared upload: ${e.message}")
            } catch (e: IllegalArgumentException) {
                throw BasecampException.Usage("Not a serialized prepared upload: ${e.message}")
            }
            if (value.version != FORMAT_VERSION) {
                throw BasecampException.Usage(
                    "A prepared upload in format ${value.version} cannot be read by this SDK (format $FORMAT_VERSION)"
                )
            }
            return PreparedUpload(value.accountId, value.origin, value.filePath, value.attachment, value.contentMD5, null)
        }
    }
}
