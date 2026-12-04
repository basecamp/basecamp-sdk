package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Campfires surface as an interface, for injecting a test double.
 *
 * Depend on [CampfiresApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CampfiresApi {
    /**
     * List all chatbots for a campfire
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listChatbots(bucketId: Long, campfireId: Long, options: PaginationOptions? = null): ListResult<Chatbot> =
        throw NotImplementedError("CampfiresApi.listChatbots is not faked: override it in your fake")

    /**
     * List all chatbots for a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listChatbots] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listChatbotsPage(bucketId: Long, campfireId: Long, continuation: String? = null): Page<Chatbot> =
        throw NotImplementedError("CampfiresApi.listChatbotsPage is not faked: override it in your fake")

    /**
     * Create a new chatbot for a campfire
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param body Request body
     */
    suspend fun createChatbot(bucketId: Long, campfireId: Long, body: CreateChatbotBody): Chatbot =
        throw NotImplementedError("CampfiresApi.createChatbot is not faked: override it in your fake")

    /**
     * Get a chatbot by ID
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     */
    suspend fun getChatbot(bucketId: Long, campfireId: Long, chatbotId: Long): Chatbot =
        throw NotImplementedError("CampfiresApi.getChatbot is not faked: override it in your fake")

    /**
     * Update an existing chatbot
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     * @param body Request body
     */
    suspend fun updateChatbot(bucketId: Long, campfireId: Long, chatbotId: Long, body: UpdateChatbotBody): Chatbot =
        throw NotImplementedError("CampfiresApi.updateChatbot is not faked: override it in your fake")

    /**
     * Delete a chatbot
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     */
    suspend fun deleteChatbot(bucketId: Long, campfireId: Long, chatbotId: Long): Unit =
        throw NotImplementedError("CampfiresApi.deleteChatbot is not faked: override it in your fake")

    /**
     * List all campfires across the account
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(options: ListCampfiresOptions): ListResult<Campfire> =
        throw NotImplementedError("CampfiresApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListCampfiresOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(options: PaginationOptions? = null): ListResult<Campfire> =
        list(ListCampfiresOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all campfires across the account — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listPage(options: ListCampfiresPageOptions? = null, continuation: String? = null): Page<Campfire> =
        throw NotImplementedError("CampfiresApi.listPage is not faked: override it in your fake")

    /**
     * Get a campfire by ID
     * @param campfireId The campfire ID
     */
    suspend fun get(campfireId: Long): Campfire =
        throw NotImplementedError("CampfiresApi.get is not faked: override it in your fake")

    /**
     * List all lines (messages) in a campfire
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listLines(campfireId: Long, options: ListCampfireLinesOptions? = null): ListResult<CampfireLine> =
        throw NotImplementedError("CampfiresApi.listLines is not faked: override it in your fake")

    /**
     * List all lines (messages) in a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listLines] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param campfireId The campfire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listLinesPage(campfireId: Long, options: ListCampfireLinesPageOptions? = null, continuation: String? = null): Page<CampfireLine> =
        throw NotImplementedError("CampfiresApi.listLinesPage is not faked: override it in your fake")

    /**
     * Create a new line (message) in a campfire
     * @param campfireId The campfire ID
     * @param body Request body
     */
    suspend fun createLine(campfireId: Long, body: CreateCampfireLineBody): CampfireLine =
        throw NotImplementedError("CampfiresApi.createLine is not faked: override it in your fake")

    /**
     * Get a campfire line by ID
     * @param campfireId The campfire ID
     * @param lineId The line ID
     */
    suspend fun getLine(campfireId: Long, lineId: Long): CampfireLine =
        throw NotImplementedError("CampfiresApi.getLine is not faked: override it in your fake")

    /**
     * Update an existing campfire line; the content is always treated as rich text (HTML).
     * @param campfireId The campfire ID
     * @param lineId The line ID
     * @param body Request body
     */
    suspend fun updateLine(campfireId: Long, lineId: Long, body: UpdateCampfireLineBody): Unit =
        throw NotImplementedError("CampfiresApi.updateLine is not faked: override it in your fake")

    /**
     * Delete a campfire line; allowed for the line's creator or an admin.
     * @param campfireId The campfire ID
     * @param lineId The line ID
     */
    suspend fun deleteLine(campfireId: Long, lineId: Long): Unit =
        throw NotImplementedError("CampfiresApi.deleteLine is not faked: override it in your fake")

    /**
     * List uploaded files in a campfire
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listUploads(campfireId: Long, options: ListCampfireUploadsOptions? = null): ListResult<CampfireLine> =
        throw NotImplementedError("CampfiresApi.listUploads is not faked: override it in your fake")

    /**
     * List uploaded files in a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listUploads] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param campfireId The campfire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listUploadsPage(campfireId: Long, options: ListCampfireUploadsPageOptions? = null, continuation: String? = null): Page<CampfireLine> =
        throw NotImplementedError("CampfiresApi.listUploadsPage is not faked: override it in your fake")

    /**
     * Upload a file to a campfire
     * @param campfireId The campfire ID
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name Filename for the uploaded file (e.g. "report.pdf").
     */
    suspend fun createUpload(campfireId: Long, data: ByteArray, contentType: String, name: String): CampfireLine =
        throw NotImplementedError("CampfiresApi.createUpload is not faked: override it in your fake")
}

/**
 * Service for Campfires operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CampfiresService(client: AccountClient) : BaseService(client), CampfiresApi {

    /**
     * List all chatbots for a campfire
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listChatbots(bucketId: Long, campfireId: Long, options: PaginationOptions?): ListResult<Chatbot> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListChatbots",
            resourceType = "chatbot",
            isMutation = false,
            projectId = bucketId,
            resourceId = campfireId,
        )
        return requestPaginated(info, options, {
            httpGet("/buckets/${bucketId}/chats/${campfireId}/integrations.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Chatbot>>(body)
        }
    }

    /**
     * List all chatbots for a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listChatbots] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listChatbotsPage(bucketId: Long, campfireId: Long, continuation: String?): Page<Chatbot> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListChatbots",
            resourceType = "chatbot",
            isMutation = false,
            projectId = bucketId,
            resourceId = campfireId,
        )
        return requestPage(info, continuation, "/buckets/${bucketId}/chats/${campfireId}/integrations.json", {
            httpGet("/buckets/${bucketId}/chats/${campfireId}/integrations.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Chatbot>>(body)
        }
    }

    /**
     * Create a new chatbot for a campfire
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param body Request body
     */
    override suspend fun createChatbot(bucketId: Long, campfireId: Long, body: CreateChatbotBody): Chatbot {
        val info = OperationInfo(
            service = "Campfires",
            operation = "CreateChatbot",
            resourceType = "chatbot",
            isMutation = true,
            projectId = bucketId,
            resourceId = campfireId,
        )
        return request(info, {
            httpPost("/buckets/${bucketId}/chats/${campfireId}/integrations.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("service_name", kotlinx.serialization.json.JsonPrimitive(body.serviceName))
                body.commandUrl?.let { put("command_url", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Chatbot>(body)
        }
    }

    /**
     * Get a chatbot by ID
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     */
    override suspend fun getChatbot(bucketId: Long, campfireId: Long, chatbotId: Long): Chatbot {
        val info = OperationInfo(
            service = "Campfires",
            operation = "GetChatbot",
            resourceType = "chatbot",
            isMutation = false,
            projectId = bucketId,
            resourceId = chatbotId,
        )
        return request(info, {
            httpGet("/buckets/${bucketId}/chats/${campfireId}/integrations/${chatbotId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Chatbot>(body)
        }
    }

    /**
     * Update an existing chatbot
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     * @param body Request body
     */
    override suspend fun updateChatbot(bucketId: Long, campfireId: Long, chatbotId: Long, body: UpdateChatbotBody): Chatbot {
        val info = OperationInfo(
            service = "Campfires",
            operation = "UpdateChatbot",
            resourceType = "chatbot",
            isMutation = true,
            projectId = bucketId,
            resourceId = chatbotId,
        )
        return request(info, {
            httpPut("/buckets/${bucketId}/chats/${campfireId}/integrations/${chatbotId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("service_name", kotlinx.serialization.json.JsonPrimitive(body.serviceName))
                body.commandUrl?.let { put("command_url", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Chatbot>(body)
        }
    }

    /**
     * Delete a chatbot
     * @param bucketId The bucket ID
     * @param campfireId The campfire ID
     * @param chatbotId The chatbot ID
     */
    override suspend fun deleteChatbot(bucketId: Long, campfireId: Long, chatbotId: Long): Unit {
        val info = OperationInfo(
            service = "Campfires",
            operation = "DeleteChatbot",
            resourceType = "chatbot",
            isMutation = true,
            projectId = bucketId,
            resourceId = chatbotId,
        )
        request(info, {
            httpDelete("/buckets/${bucketId}/chats/${campfireId}/integrations/${chatbotId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * List all campfires across the account
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(options: ListCampfiresOptions): ListResult<Campfire> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfires",
            resourceType = "campfire",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/chats.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Campfire>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListCampfiresOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(options: PaginationOptions?): ListResult<Campfire> =
        list(ListCampfiresOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all campfires across the account — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listPage(options: ListCampfiresPageOptions?, continuation: String?): Page<Campfire> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfires",
            resourceType = "campfire",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/chats.json", {
            httpGet("/chats.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Campfire>>(body)
        }
    }

    /**
     * Get a campfire by ID
     * @param campfireId The campfire ID
     */
    override suspend fun get(campfireId: Long): Campfire {
        val info = OperationInfo(
            service = "Campfires",
            operation = "GetCampfire",
            resourceType = "campfire",
            isMutation = false,
            projectId = null,
            resourceId = campfireId,
        )
        return request(info, {
            httpGet("/chats/${campfireId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Campfire>(body)
        }
    }

    /**
     * List all lines (messages) in a campfire
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listLines(campfireId: Long, options: ListCampfireLinesOptions?): ListResult<CampfireLine> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfireLines",
            resourceType = "campfire_line",
            isMutation = false,
            projectId = null,
            resourceId = campfireId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/chats/${campfireId}/lines.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<CampfireLine>>(body)
        }
    }

    /**
     * List all lines (messages) in a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listLines] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param campfireId The campfire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listLinesPage(campfireId: Long, options: ListCampfireLinesPageOptions?, continuation: String?): Page<CampfireLine> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfireLines",
            resourceType = "campfire_line",
            isMutation = false,
            projectId = null,
            resourceId = campfireId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/chats/${campfireId}/lines.json", {
            httpGet("/chats/${campfireId}/lines.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<CampfireLine>>(body)
        }
    }

    /**
     * Create a new line (message) in a campfire
     * @param campfireId The campfire ID
     * @param body Request body
     */
    override suspend fun createLine(campfireId: Long, body: CreateCampfireLineBody): CampfireLine {
        val info = OperationInfo(
            service = "Campfires",
            operation = "CreateCampfireLine",
            resourceType = "campfire_line",
            isMutation = true,
            projectId = null,
            resourceId = campfireId,
        )
        return request(info, {
            httpPost("/chats/${campfireId}/lines.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.contentType?.let { put("content_type", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CampfireLine>(body)
        }
    }

    /**
     * Get a campfire line by ID
     * @param campfireId The campfire ID
     * @param lineId The line ID
     */
    override suspend fun getLine(campfireId: Long, lineId: Long): CampfireLine {
        val info = OperationInfo(
            service = "Campfires",
            operation = "GetCampfireLine",
            resourceType = "campfire_line",
            isMutation = false,
            projectId = null,
            resourceId = lineId,
        )
        return request(info, {
            httpGet("/chats/${campfireId}/lines/${lineId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<CampfireLine>(body)
        }
    }

    /**
     * Update an existing campfire line; the content is always treated as rich text (HTML).
     * @param campfireId The campfire ID
     * @param lineId The line ID
     * @param body Request body
     */
    override suspend fun updateLine(campfireId: Long, lineId: Long, body: UpdateCampfireLineBody): Unit {
        val info = OperationInfo(
            service = "Campfires",
            operation = "UpdateCampfireLine",
            resourceType = "campfire_line",
            isMutation = true,
            projectId = null,
            resourceId = lineId,
        )
        request(info, {
            httpPut("/chats/${campfireId}/lines/${lineId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Delete a campfire line; allowed for the line's creator or an admin.
     * @param campfireId The campfire ID
     * @param lineId The line ID
     */
    override suspend fun deleteLine(campfireId: Long, lineId: Long): Unit {
        val info = OperationInfo(
            service = "Campfires",
            operation = "DeleteCampfireLine",
            resourceType = "campfire_line",
            isMutation = true,
            projectId = null,
            resourceId = lineId,
        )
        request(info, {
            httpDelete("/chats/${campfireId}/lines/${lineId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * List uploaded files in a campfire
     * @param campfireId The campfire ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listUploads(campfireId: Long, options: ListCampfireUploadsOptions?): ListResult<CampfireLine> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfireUploads",
            resourceType = "campfire_upload",
            isMutation = false,
            projectId = null,
            resourceId = campfireId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/chats/${campfireId}/uploads.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<CampfireLine>>(body)
        }
    }

    /**
     * List uploaded files in a campfire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listUploads] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param campfireId The campfire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listUploadsPage(campfireId: Long, options: ListCampfireUploadsPageOptions?, continuation: String?): Page<CampfireLine> {
        val info = OperationInfo(
            service = "Campfires",
            operation = "ListCampfireUploads",
            resourceType = "campfire_upload",
            isMutation = false,
            projectId = null,
            resourceId = campfireId,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/chats/${campfireId}/uploads.json", {
            httpGet("/chats/${campfireId}/uploads.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<CampfireLine>>(body)
        }
    }

    /**
     * Upload a file to a campfire
     * @param campfireId The campfire ID
     * @param data Binary file data to upload
     * @param contentType MIME type of the file
     * @param name Filename for the uploaded file (e.g. "report.pdf").
     */
    override suspend fun createUpload(campfireId: Long, data: ByteArray, contentType: String, name: String): CampfireLine {
        val info = OperationInfo(
            service = "Campfires",
            operation = "CreateCampfireUpload",
            resourceType = "campfire_upload",
            isMutation = true,
            projectId = null,
            resourceId = campfireId,
        )
        val qs = buildQueryString(
            "name" to name,
        )
        return request(info, {
            httpPostBinary("/chats/${campfireId}/uploads.json" + qs, data, contentType)
        }) { body ->
            json.decodeFromString<CampfireLine>(body)
        }
    }
}
