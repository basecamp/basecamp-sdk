package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Boosts surface as an interface, for injecting a test double.
 *
 * Depend on [BoostsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface BoostsApi {
    /**
     * Get a single boost
     * @param boostId The boost ID
     */
    suspend fun get(boostId: Long): Boost =
        throw NotImplementedError("BoostsApi.get is not faked: override it in your fake")

    /**
     * Replace the content of a boost. Only the boost's creator may update it: an
     * @param boostId The boost ID
     * @param body Request body
     */
    suspend fun update(boostId: Long, body: UpdateBoostBody): Boost =
        throw NotImplementedError("BoostsApi.update is not faked: override it in your fake")

    /**
     * Delete a boost
     * @param boostId The boost ID
     */
    suspend fun delete(boostId: Long): Unit =
        throw NotImplementedError("BoostsApi.delete is not faked: override it in your fake")

    /**
     * List boosts on a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listForRecording(recordingId: Long, options: ListRecordingBoostsOptions): ListResult<Boost> =
        throw NotImplementedError("BoostsApi.listForRecording is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListRecordingBoostsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForRecording] needs an expected type to disambiguate.
     */
    suspend fun listForRecording(recordingId: Long, options: PaginationOptions? = null): ListResult<Boost> =
        listForRecording(recordingId, ListRecordingBoostsOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Create a boost on a recording
     * @param recordingId The recording ID
     * @param body Request body
     */
    suspend fun createForRecording(recordingId: Long, body: CreateRecordingBoostBody): Boost =
        throw NotImplementedError("BoostsApi.createForRecording is not faked: override it in your fake")

    /**
     * List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
     * @param recordingId The recording ID
     * @param eventId The event ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listForEvent(recordingId: Long, eventId: Long, options: ListEventBoostsOptions): ListResult<Boost> =
        throw NotImplementedError("BoostsApi.listForEvent is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListEventBoostsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForEvent] needs an expected type to disambiguate.
     */
    suspend fun listForEvent(recordingId: Long, eventId: Long, options: PaginationOptions? = null): ListResult<Boost> =
        listForEvent(recordingId, eventId, ListEventBoostsOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
     * @param recordingId The recording ID
     * @param eventId The event ID
     * @param body Request body
     */
    suspend fun createForEvent(recordingId: Long, eventId: Long, body: CreateEventBoostBody): Boost =
        throw NotImplementedError("BoostsApi.createForEvent is not faked: override it in your fake")
}

/**
 * Service for Boosts operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class BoostsService(client: AccountClient) : BaseService(client), BoostsApi {

    /**
     * Get a single boost
     * @param boostId The boost ID
     */
    override suspend fun get(boostId: Long): Boost {
        val info = OperationInfo(
            service = "Boosts",
            operation = "GetBoost",
            resourceType = "boost",
            isMutation = false,
            projectId = null,
            resourceId = boostId,
        )
        return request(info, {
            httpGet("/boosts/${boostId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Boost>(body)
        }
    }

    /**
     * Replace the content of a boost. Only the boost's creator may update it: an
     * @param boostId The boost ID
     * @param body Request body
     */
    override suspend fun update(boostId: Long, body: UpdateBoostBody): Boost {
        val info = OperationInfo(
            service = "Boosts",
            operation = "UpdateBoost",
            resourceType = "boost",
            isMutation = true,
            projectId = null,
            resourceId = boostId,
        )
        return request(info, {
            httpPut("/boosts/${boostId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Boost>(body)
        }
    }

    /**
     * Delete a boost
     * @param boostId The boost ID
     */
    override suspend fun delete(boostId: Long): Unit {
        val info = OperationInfo(
            service = "Boosts",
            operation = "DeleteBoost",
            resourceType = "boost",
            isMutation = true,
            projectId = null,
            resourceId = boostId,
        )
        request(info, {
            httpDelete("/boosts/${boostId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * List boosts on a recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listForRecording(recordingId: Long, options: ListRecordingBoostsOptions): ListResult<Boost> {
        val info = OperationInfo(
            service = "Boosts",
            operation = "ListRecordingBoosts",
            resourceType = "recording_boost",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "page" to options.page,
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/recordings/${recordingId}/boosts.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Boost>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListRecordingBoostsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForRecording] needs an expected type to disambiguate.
     */
    override suspend fun listForRecording(recordingId: Long, options: PaginationOptions?): ListResult<Boost> =
        listForRecording(recordingId, ListRecordingBoostsOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Create a boost on a recording
     * @param recordingId The recording ID
     * @param body Request body
     */
    override suspend fun createForRecording(recordingId: Long, body: CreateRecordingBoostBody): Boost {
        val info = OperationInfo(
            service = "Boosts",
            operation = "CreateRecordingBoost",
            resourceType = "recording_boost",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpPost("/recordings/${recordingId}/boosts.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Boost>(body)
        }
    }

    /**
     * List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
     * @param recordingId The recording ID
     * @param eventId The event ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listForEvent(recordingId: Long, eventId: Long, options: ListEventBoostsOptions): ListResult<Boost> {
        val info = OperationInfo(
            service = "Boosts",
            operation = "ListEventBoosts",
            resourceType = "event_boost",
            isMutation = false,
            projectId = null,
            resourceId = eventId,
        )
        val qs = buildQueryString(
            "page" to options.page,
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/recordings/${recordingId}/events/${eventId}/boosts.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Boost>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListEventBoostsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForEvent] needs an expected type to disambiguate.
     */
    override suspend fun listForEvent(recordingId: Long, eventId: Long, options: PaginationOptions?): ListResult<Boost> =
        listForEvent(recordingId, eventId, ListEventBoostsOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
     * @param recordingId The recording ID
     * @param eventId The event ID
     * @param body Request body
     */
    override suspend fun createForEvent(recordingId: Long, eventId: Long, body: CreateEventBoostBody): Boost {
        val info = OperationInfo(
            service = "Boosts",
            operation = "CreateEventBoost",
            resourceType = "event_boost",
            isMutation = true,
            projectId = null,
            resourceId = eventId,
        )
        return request(info, {
            httpPost("/recordings/${recordingId}/events/${eventId}/boosts.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Boost>(body)
        }
    }
}
