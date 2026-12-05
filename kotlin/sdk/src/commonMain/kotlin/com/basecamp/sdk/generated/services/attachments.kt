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
     * Create an attachment (upload a file for embedding)
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(data: ByteArray, contentType: String, name: String, requestOptions: RequestOptions = RequestOptions.Default): CreateAttachmentResponseContent =
        throw NotImplementedError("AttachmentsApi.create is not faked: override it in your fake")

    /**
     * Create an attachment (upload a file for embedding)
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: RequestBody, name: String, requestOptions: RequestOptions = RequestOptions.Default): CreateAttachmentResponseContent =
        throw NotImplementedError("AttachmentsApi.create is not faked: override it in your fake")
}

/**
 * Service for Attachments operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class AttachmentsService(client: AccountClient) : BaseService(client), AttachmentsApi {

    /**
     * Create an attachment (upload a file for embedding)
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(data: ByteArray, contentType: String, name: String, requestOptions: RequestOptions): CreateAttachmentResponseContent {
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
            httpPostBinary("/attachments.json" + qs, data, contentType)
        }) { body ->
            json.decodeFromString<CreateAttachmentResponseContent>(body)
        }
    }

    /**
     * Create an attachment (upload a file for embedding)
     * @param body The file or stream to upload, with its MIME type and an optional progress callback; sent as it is read
     * @param name name
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(body: RequestBody, name: String, requestOptions: RequestOptions): CreateAttachmentResponseContent {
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
}
