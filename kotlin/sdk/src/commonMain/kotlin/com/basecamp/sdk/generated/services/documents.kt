package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Documents surface as an interface, for injecting a test double.
 *
 * Depend on [DocumentsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface DocumentsApi {
    /**
     * Get a single document by id
     * @param documentId The document ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(documentId: Long, requestOptions: RequestOptions = RequestOptions.Default): Document =
        throw NotImplementedError("DocumentsApi.get is not faked: override it in your fake")

    /**
     * Replace a document with a new complete representation.
     * @param documentId The document ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun replace(documentId: Long, body: ReplaceDocumentBody, requestOptions: RequestOptions = RequestOptions.Default): Document =
        throw NotImplementedError("DocumentsApi.replace is not faked: override it in your fake")

    /**
     * List documents in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(vaultId: Long, options: ListDocumentsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Document> =
        throw NotImplementedError("DocumentsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListDocumentsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(vaultId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Document> =
        list(vaultId, ListDocumentsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List documents in a vault — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param vaultId The vault ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(vaultId: Long, options: ListDocumentsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Document> =
        throw NotImplementedError("DocumentsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new document in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(vaultId: Long, body: CreateDocumentBody, requestOptions: RequestOptions = RequestOptions.Default): Document =
        throw NotImplementedError("DocumentsApi.create is not faked: override it in your fake")
}

/**
 * Service for Documents operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class DocumentsService(client: AccountClient) : BaseService(client), DocumentsApi {

    /**
     * Get a single document by id
     * @param documentId The document ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(documentId: Long, requestOptions: RequestOptions): Document {
        val info = OperationInfo(
            service = "Documents",
            operation = "GetDocument",
            resourceType = "document",
            isMutation = false,
            projectId = null,
            resourceId = documentId,
        )
        return request(info, requestOptions, {
            httpGet("/documents/${documentId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Document>(body)
        }
    }

    /**
     * Replace a document with a new complete representation.
     * @param documentId The document ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun replace(documentId: Long, body: ReplaceDocumentBody, requestOptions: RequestOptions): Document {
        val info = OperationInfo(
            service = "Documents",
            operation = "ReplaceDocument",
            resourceType = "document",
            isMutation = true,
            projectId = null,
            resourceId = documentId,
        )
        return request(info, requestOptions, {
            httpPut("/documents/${documentId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                val fillClears = body.title != null || body.content != null
                if (fillClears) put("title", kotlinx.serialization.json.JsonPrimitive((body.title ?: "")))
                if (fillClears) put("content", kotlinx.serialization.json.JsonPrimitive((body.content ?: "")))
                body.contentVersion?.let { put("content_version", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Document>(body)
        }
    }

    /**
     * [replace], sending only the members [body] sets: no explicit clears and
     * no required member. The SDK's update and edit composites send through it.
     */
    internal suspend fun replacePartial(documentId: Long, body: ReplaceDocumentPartialBody, requestOptions: RequestOptions = RequestOptions.Default): Document {
        val info = OperationInfo(
            service = "Documents",
            operation = "ReplaceDocument",
            resourceType = "document",
            isMutation = true,
            projectId = null,
            resourceId = documentId,
        )
        return request(info, requestOptions, {
            httpPut("/documents/${documentId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.contentVersion?.let { put("content_version", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Document>(body)
        }
    }

    /**
     * List documents in a vault
     * @param vaultId The vault ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(vaultId: Long, options: ListDocumentsOptions, requestOptions: RequestOptions): ListResult<Document> {
        val info = OperationInfo(
            service = "Documents",
            operation = "ListDocuments",
            resourceType = "document",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/vaults/${vaultId}/documents.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Document>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListDocumentsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    final override suspend fun list(vaultId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Document> =
        list(vaultId, ListDocumentsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List documents in a vault — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param vaultId The vault ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(vaultId: Long, options: ListDocumentsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Document> {
        val info = OperationInfo(
            service = "Documents",
            operation = "ListDocuments",
            resourceType = "document",
            isMutation = false,
            projectId = null,
            resourceId = vaultId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/vaults/${vaultId}/documents.json", requestOptions, {
            httpGet("/vaults/${vaultId}/documents.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Document>>(body)
        }
    }

    /**
     * Create a new document in a vault
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(vaultId: Long, body: CreateDocumentBody, requestOptions: RequestOptions): Document {
        val info = OperationInfo(
            service = "Documents",
            operation = "CreateDocument",
            resourceType = "document",
            isMutation = true,
            projectId = null,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPost("/vaults/${vaultId}/documents.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.status?.let { put("status", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Document>(body)
        }
    }
}
