package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Cards surface as an interface, for injecting a test double.
 *
 * Depend on [CardsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CardsApi {
    /**
     * Get a card by ID
     * @param cardId The card ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(cardId: Long, requestOptions: RequestOptions = RequestOptions.Default): Card =
        throw NotImplementedError("CardsApi.get is not faked: override it in your fake")

    /**
     * Update an existing card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateVerbatim(cardId: Long, body: UpdateCardBody, requestOptions: RequestOptions = RequestOptions.Default): Card =
        throw NotImplementedError("CardsApi.updateVerbatim is not faked: override it in your fake")

    /**
     * Assign a card to one person, replacing its assignees and notifying the new one.
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun assign(cardId: Long, body: AssignCardBody, requestOptions: RequestOptions = RequestOptions.Default): Card =
        throw NotImplementedError("CardsApi.assign is not faked: override it in your fake")

    /**
     * Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun move(cardId: Long, body: MoveCardBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("CardsApi.move is not faked: override it in your fake")

    /**
     * List cards in a column
     * @param columnId The column ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(columnId: Long, options: ListCardsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Card> =
        throw NotImplementedError("CardsApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListCardsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(columnId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Card> =
        list(columnId, ListCardsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List cards in a column — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param columnId The column ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(columnId: Long, options: ListCardsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Card> =
        throw NotImplementedError("CardsApi.listPage is not faked: override it in your fake")

    /**
     * Create a card in a column
     * @param columnId The column ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(columnId: Long, body: CreateCardBody, requestOptions: RequestOptions = RequestOptions.Default): Card =
        throw NotImplementedError("CardsApi.create is not faked: override it in your fake")
}

/**
 * Service for Cards operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class CardsService(client: AccountClient) : BaseService(client), CardsApi {

    /**
     * Get a card by ID
     * @param cardId The card ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(cardId: Long, requestOptions: RequestOptions): Card {
        val info = OperationInfo(
            service = "Cards",
            operation = "GetCard",
            resourceType = "card",
            isMutation = false,
            projectId = null,
            resourceId = cardId,
        )
        return request(info, requestOptions, {
            httpGet("/card_tables/cards/${cardId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Card>(body)
        }
    }

    /**
     * Update an existing card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun updateVerbatim(cardId: Long, body: UpdateCardBody, requestOptions: RequestOptions): Card {
        val info = OperationInfo(
            service = "Cards",
            operation = "UpdateCard",
            resourceType = "card",
            isMutation = true,
            projectId = null,
            resourceId = cardId,
        )
        return request(info, requestOptions, {
            httpPut("/card_tables/cards/${cardId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Card>(body)
        }
    }

    /**
     * Assign a card to one person, replacing its assignees and notifying the new one.
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun assign(cardId: Long, body: AssignCardBody, requestOptions: RequestOptions): Card {
        val info = OperationInfo(
            service = "Cards",
            operation = "AssignCard",
            resourceType = "card",
            isMutation = true,
            projectId = null,
            resourceId = cardId,
        )
        return request(info, requestOptions, {
            httpPost("/card_tables/cards/${cardId}/assignments.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("assignee_id", kotlinx.serialization.json.JsonPrimitive(body.assigneeId))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Card>(body)
        }
    }

    /**
     * Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun move(cardId: Long, body: MoveCardBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Cards",
            operation = "MoveCard",
            resourceType = "card",
            isMutation = true,
            projectId = null,
            resourceId = cardId,
        )
        request(info, requestOptions, {
            httpPost("/card_tables/cards/${cardId}/moves.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("column_id", kotlinx.serialization.json.JsonPrimitive(body.columnId))
                body.position?.let { put("position", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List cards in a column
     * @param columnId The column ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(columnId: Long, options: ListCardsOptions, requestOptions: RequestOptions): ListResult<Card> {
        val info = OperationInfo(
            service = "Cards",
            operation = "ListCards",
            resourceType = "card",
            isMutation = false,
            projectId = null,
            resourceId = columnId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/card_tables/lists/${columnId}/cards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Card>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListCardsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    final override suspend fun list(columnId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Card> =
        list(columnId, ListCardsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List cards in a column — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param columnId The column ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(columnId: Long, options: ListCardsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Card> {
        val info = OperationInfo(
            service = "Cards",
            operation = "ListCards",
            resourceType = "card",
            isMutation = false,
            projectId = null,
            resourceId = columnId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/card_tables/lists/${columnId}/cards.json", requestOptions, {
            httpGet("/card_tables/lists/${columnId}/cards.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Card>>(body)
        }
    }

    /**
     * Create a card in a column
     * @param columnId The column ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun create(columnId: Long, body: CreateCardBody, requestOptions: RequestOptions): Card {
        val info = OperationInfo(
            service = "Cards",
            operation = "CreateCard",
            resourceType = "card",
            isMutation = true,
            projectId = null,
            resourceId = columnId,
        )
        return request(info, requestOptions, {
            httpPost("/card_tables/lists/${columnId}/cards.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                body.content?.let { put("content", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Card>(body)
        }
    }
}
