package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Embeds surface as an interface, for injecting a test double.
 *
 * Depend on [EmbedsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface EmbedsApi {
    /**
     * Create an embed for a URL, or return the one Basecamp already has for it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: CreateEmbedBody, requestOptions: RequestOptions = RequestOptions.Default): Embed =
        throw NotImplementedError("EmbedsApi.create is not faked: override it in your fake")

    /**
     * Get an embed by its sgid.
     * @param sgid An embed's signed global id, an opaque string.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(sgid: String, requestOptions: RequestOptions = RequestOptions.Default): Embed =
        throw NotImplementedError("EmbedsApi.get is not faked: override it in your fake")

    /**
     * Get a web page's title, description and picture, or nothing if it has none.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createLinkPreview(body: CreateLinkPreviewBody, requestOptions: RequestOptions = RequestOptions.Default): LinkPreview? =
        throw NotImplementedError("EmbedsApi.createLinkPreview is not faked: override it in your fake")
}

/**
 * Service for Embeds operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class EmbedsService(client: AccountClient) : BaseService(client), EmbedsApi {

    /**
     * Create an embed for a URL, or return the one Basecamp already has for it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(body: CreateEmbedBody, requestOptions: RequestOptions): Embed {
        val info = OperationInfo(
            service = "Embeds",
            operation = "CreateEmbed",
            resourceType = "embed",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/embeds.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("url", kotlinx.serialization.json.JsonPrimitive(body.url))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Embed>(body)
        }
    }

    /**
     * Get an embed by its sgid.
     * @param sgid An embed's signed global id, an opaque string.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(sgid: String, requestOptions: RequestOptions): Embed {
        val info = OperationInfo(
            service = "Embeds",
            operation = "GetEmbed",
            resourceType = "embed",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/embeds/${pathSegment(sgid)}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Embed>(body)
        }
    }

    /**
     * Get a web page's title, description and picture, or nothing if it has none.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createLinkPreview(body: CreateLinkPreviewBody, requestOptions: RequestOptions): LinkPreview? {
        val info = OperationInfo(
            service = "Embeds",
            operation = "CreateLinkPreview",
            resourceType = "link_preview",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/unfurl_link.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("url", kotlinx.serialization.json.JsonPrimitive(body.url))
            }), operationName = info.operation)
        }) { body ->
            if (body.isEmpty()) null else json.decodeFromString<LinkPreview>(body)
        }
    }
}
