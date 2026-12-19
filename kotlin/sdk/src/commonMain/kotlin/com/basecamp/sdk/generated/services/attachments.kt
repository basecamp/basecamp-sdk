package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Attachments surface as an interface, for injecting a test double.
 *
 * Depend on [AttachmentsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface AttachmentsApi {
    /**
     * Create an attachment (upload a file for embedding).
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(data: ByteArray, contentType: String, name: String, requestOptions: RequestOptions = RequestOptions.Default): CreateAttachmentResponseContent =
        throw NotImplementedError("AttachmentsApi.create is not faked: override it in your fake")

    /**
     * Create an attachment (upload a file for embedding).
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: RequestBody, name: String, requestOptions: RequestOptions = RequestOptions.Default): CreateAttachmentResponseContent =
        throw NotImplementedError("AttachmentsApi.create is not faked: override it in your fake")

    /**
     * Create a direct upload: an attachment awaiting its file, with where to send it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createDirectUpload(body: CreateDirectUploadBody, requestOptions: RequestOptions = RequestOptions.Default): CreateDirectUploadResponseContent =
        throw NotImplementedError("AttachmentsApi.createDirectUpload is not faked: override it in your fake")

    /**
     * Upload a direct upload's file. A direct upload takes its file once. Once it is
     * @param attachableSgid The attachable_sgid CreateDirectUpload returned.
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uploadDirectUpload(attachableSgid: String, data: ByteArray, contentType: String, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("AttachmentsApi.uploadDirectUpload is not faked: override it in your fake")

    /**
     * Upload a direct upload's file. A direct upload takes its file once. Once it is
     * @param attachableSgid The attachable_sgid CreateDirectUpload returned.
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun uploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("AttachmentsApi.uploadDirectUpload is not faked: override it in your fake")
}

/**
 * Service for Attachments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class AttachmentsService(client: AccountClient) : BaseService(client), AttachmentsApi {

    /**
     * Create an attachment (upload a file for embedding).
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(data: ByteArray, contentType: String, name: String, requestOptions: RequestOptions): CreateAttachmentResponseContent {
        val info = OperationInfo(
            service = "Attachments",
            operation = "CreateAttachment",
            resourceType = "attachment",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "name" to name,
        )
        return request(info, requestOptions, {
            httpPostBinary("/attachments.json" + qs, data, contentType, operationName = info.operation)
        }) { body ->
            json.decodeFromString<CreateAttachmentResponseContent>(body)
        }
    }

    /**
     * Create an attachment (upload a file for embedding).
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(body: RequestBody, name: String, requestOptions: RequestOptions): CreateAttachmentResponseContent {
        val info = OperationInfo(
            service = "Attachments",
            operation = "CreateAttachment",
            resourceType = "attachment",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "name" to name,
        )
        return request(info, requestOptions, {
            httpPostBody("/attachments.json" + qs, body, operationName = info.operation)
        }) { body ->
            json.decodeFromString<CreateAttachmentResponseContent>(body)
        }
    }

    /**
     * Builds the create request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
     * @param body The file or stream to upload, with its MIME type
     * @param name name
     * @param requestOptions Per-call options; their headers ride on the prepared request
     */
    suspend fun prepareCreate(body: RequestBody, name: String, requestOptions: RequestOptions = RequestOptions.Default): PreparedRequest<CreateAttachmentResponseContent> {
        val info = OperationInfo(
            service = "Attachments",
            operation = "CreateAttachment",
            resourceType = "attachment",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "name" to name,
        )
        return prepare(info, requestOptions, "POST", "/attachments.json" + qs, body) { body -> json.decodeFromString<CreateAttachmentResponseContent>(body) }
    }

    /**
     * Create a direct upload: an attachment awaiting its file, with where to send it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun createDirectUpload(body: CreateDirectUploadBody, requestOptions: RequestOptions): CreateDirectUploadResponseContent {
        val info = OperationInfo(
            service = "Attachments",
            operation = "CreateDirectUpload",
            resourceType = "direct_upload",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/attachments/direct_uploads.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("blob", body.blob)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CreateDirectUploadResponseContent>(body)
        }
    }

    /**
     * Upload a direct upload's file. A direct upload takes its file once. Once it is
     * @param attachableSgid The attachable_sgid CreateDirectUpload returned.
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun uploadDirectUpload(attachableSgid: String, data: ByteArray, contentType: String, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Attachments",
            operation = "UploadDirectUpload",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPutBinary("/attachments/direct_uploads/${pathSegment(attachableSgid)}.json", data, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Upload a direct upload's file. A direct upload takes its file once. Once it is
     * @param attachableSgid The attachable_sgid CreateDirectUpload returned.
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun uploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Attachments",
            operation = "UploadDirectUpload",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPutBody("/attachments/direct_uploads/${pathSegment(attachableSgid)}.json", body, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Builds the uploadDirectUpload request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
     * @param attachableSgid The attachable_sgid CreateDirectUpload returned.
     * @param body The file or stream to upload, with its MIME type
     * @param requestOptions Per-call options; their headers ride on the prepared request
     */
    suspend fun prepareUploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions = RequestOptions.Default): PreparedRequest<Unit> {
        val info = OperationInfo(
            service = "Attachments",
            operation = "UploadDirectUpload",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return prepare(info, requestOptions, "PUT", "/attachments/direct_uploads/${pathSegment(attachableSgid)}.json", body) { }
    }
}
