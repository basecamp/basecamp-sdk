package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Schedules surface as an interface, for injecting a test double.
 *
 * Depend on [SchedulesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface SchedulesApi {
    /**
     * Get a single schedule entry by id.
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getEntry(entryId: Long, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry =
        throw NotImplementedError("SchedulesApi.getEntry is not faked: override it in your fake")

    /**
     * Replace a schedule entry with a new complete representation.
     * @param entryId The entry ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun replaceEntry(entryId: Long, body: ReplaceScheduleEntryBody, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry =
        throw NotImplementedError("SchedulesApi.replaceEntry is not faked: override it in your fake")

    /**
     * Get a specific occurrence of a recurring schedule entry
     * @param entryId The entry ID
     * @param date The date
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getEntryOccurrence(entryId: Long, date: String, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry =
        throw NotImplementedError("SchedulesApi.getEntryOccurrence is not faked: override it in your fake")

    /**
     * Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
     * @param entryId The entry ID
     * @param date The date the occurrence falls on now, before the change.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun replaceEntryOccurrence(entryId: Long, date: String, body: ReplaceScheduleEntryOccurrenceBody, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry =
        throw NotImplementedError("SchedulesApi.replaceEntryOccurrence is not faked: override it in your fake")

    /**
     * Get a schedule
     * @param scheduleId The schedule ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(scheduleId: Long, requestOptions: RequestOptions = RequestOptions.Default): Schedule =
        throw NotImplementedError("SchedulesApi.get is not faked: override it in your fake")

    /**
     * Update schedule settings
     * @param scheduleId The schedule ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateSettings(scheduleId: Long, body: UpdateScheduleSettingsBody, requestOptions: RequestOptions = RequestOptions.Default): Schedule =
        throw NotImplementedError("SchedulesApi.updateSettings is not faked: override it in your fake")

    /**
     * List entries on a schedule
     * @param scheduleId The schedule ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listEntries(scheduleId: Long, options: ListScheduleEntriesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ScheduleEntry> =
        throw NotImplementedError("SchedulesApi.listEntries is not faked: override it in your fake")

    /**
     * List entries on a schedule — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listEntries] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param scheduleId The schedule ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listEntriesPage(scheduleId: Long, options: ListScheduleEntriesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<ScheduleEntry> =
        throw NotImplementedError("SchedulesApi.listEntriesPage is not faked: override it in your fake")

    /**
     * Create a new schedule entry
     * @param scheduleId The schedule ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createEntry(scheduleId: Long, body: CreateScheduleEntryBody, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry =
        throw NotImplementedError("SchedulesApi.createEntry is not faked: override it in your fake")
}

/**
 * Service for Schedules operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class SchedulesService(client: AccountClient) : BaseService(client), SchedulesApi {

    /**
     * Get a single schedule entry by id.
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun getEntry(entryId: Long, requestOptions: RequestOptions): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "GetScheduleEntry",
            resourceType = "schedule_entry",
            isMutation = false,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpGet("/schedule_entries/${entryId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }

    /**
     * Replace a schedule entry with a new complete representation.
     * @param entryId The entry ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun replaceEntry(entryId: Long, body: ReplaceScheduleEntryBody, requestOptions: RequestOptions): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "ReplaceScheduleEntry",
            resourceType = "schedule_entry",
            isMutation = true,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpPut("/schedule_entries/${entryId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("summary", kotlinx.serialization.json.JsonPrimitive((body.summary ?: "")))
                put("starts_at", kotlinx.serialization.json.JsonPrimitive(body.startsAt))
                put("ends_at", kotlinx.serialization.json.JsonPrimitive(body.endsAt))
                put("description", kotlinx.serialization.json.JsonPrimitive((body.description ?: "")))
                body.participantIds?.let { put("participant_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                put("all_day", kotlinx.serialization.json.JsonPrimitive((body.allDay ?: false)))
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.url?.let { put("url", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.highlighted?.let { put("highlighted", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }

    /**
     * [replaceEntry], sending only the members [body] sets: no explicit clears and
     * no required member. The SDK's update and edit composites send through it.
     */
    internal suspend fun replaceEntryPartial(entryId: Long, body: ReplaceScheduleEntryPartialBody, requestOptions: RequestOptions = RequestOptions.Default): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "ReplaceScheduleEntry",
            resourceType = "schedule_entry",
            isMutation = true,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpPut("/schedule_entries/${entryId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.summary?.let { put("summary", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.startsAt?.let { put("starts_at", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.endsAt?.let { put("ends_at", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.participantIds?.let { put("participant_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.allDay?.let { put("all_day", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.url?.let { put("url", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.highlighted?.let { put("highlighted", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }

    /**
     * Get a specific occurrence of a recurring schedule entry
     * @param entryId The entry ID
     * @param date The date
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun getEntryOccurrence(entryId: Long, date: String, requestOptions: RequestOptions): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "GetScheduleEntryOccurrence",
            resourceType = "schedule_entry_occurrence",
            isMutation = false,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpGet("/schedule_entries/${entryId}/occurrences/${pathSegment(date)}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }

    /**
     * Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
     * @param entryId The entry ID
     * @param date The date the occurrence falls on now, before the change.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun replaceEntryOccurrence(entryId: Long, date: String, body: ReplaceScheduleEntryOccurrenceBody, requestOptions: RequestOptions): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "ReplaceScheduleEntryOccurrence",
            resourceType = "schedule_entry_occurrence",
            isMutation = true,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpPut("/schedule_entries/${entryId}/occurrences/${pathSegment(date)}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.summary?.let { put("summary", kotlinx.serialization.json.JsonPrimitive(it)) }
                put("starts_at", kotlinx.serialization.json.JsonPrimitive(body.startsAt))
                put("ends_at", kotlinx.serialization.json.JsonPrimitive(body.endsAt))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.participantIds?.let { put("participant_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.allDay?.let { put("all_day", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.url?.let { put("url", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.highlighted?.let { put("highlighted", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.applyEditsToFuture?.let { put("apply_edits_to_future", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.recurrenceSchedule?.let { put("recurrence_schedule", it) }
                body.recursUntil?.let { put("recurs_until", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }

    /**
     * Get a schedule
     * @param scheduleId The schedule ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(scheduleId: Long, requestOptions: RequestOptions): Schedule {
        val info = OperationInfo(
            service = "Schedules",
            operation = "GetSchedule",
            resourceType = "schedule",
            isMutation = false,
            projectId = null,
            resourceId = scheduleId,
        )
        return request(info, requestOptions, {
            httpGet("/schedules/${scheduleId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Schedule>(body)
        }
    }

    /**
     * Update schedule settings
     * @param scheduleId The schedule ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun updateSettings(scheduleId: Long, body: UpdateScheduleSettingsBody, requestOptions: RequestOptions): Schedule {
        val info = OperationInfo(
            service = "Schedules",
            operation = "UpdateScheduleSettings",
            resourceType = "schedule_setting",
            isMutation = true,
            projectId = null,
            resourceId = scheduleId,
        )
        return request(info, requestOptions, {
            httpPut("/schedules/${scheduleId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("include_due_assignments", kotlinx.serialization.json.JsonPrimitive(body.includeDueAssignments))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Schedule>(body)
        }
    }

    /**
     * List entries on a schedule
     * @param scheduleId The schedule ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun listEntries(scheduleId: Long, options: ListScheduleEntriesOptions?, requestOptions: RequestOptions): ListResult<ScheduleEntry> {
        val info = OperationInfo(
            service = "Schedules",
            operation = "ListScheduleEntries",
            resourceType = "schedule_entry",
            isMutation = false,
            projectId = null,
            resourceId = scheduleId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/schedules/${scheduleId}/entries.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ScheduleEntry>>(body)
        }
    }

    /**
     * List entries on a schedule — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listEntries] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param scheduleId The schedule ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listEntriesPage(scheduleId: Long, options: ListScheduleEntriesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<ScheduleEntry> {
        val info = OperationInfo(
            service = "Schedules",
            operation = "ListScheduleEntries",
            resourceType = "schedule_entry",
            isMutation = false,
            projectId = null,
            resourceId = scheduleId,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/schedules/${scheduleId}/entries.json", requestOptions, {
            httpGet("/schedules/${scheduleId}/entries.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ScheduleEntry>>(body)
        }
    }

    /**
     * Create a new schedule entry
     * @param scheduleId The schedule ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun createEntry(scheduleId: Long, body: CreateScheduleEntryBody, requestOptions: RequestOptions): ScheduleEntry {
        val info = OperationInfo(
            service = "Schedules",
            operation = "CreateScheduleEntry",
            resourceType = "schedule_entry",
            isMutation = true,
            projectId = null,
            resourceId = scheduleId,
        )
        return request(info, requestOptions, {
            httpPost("/schedules/${scheduleId}/entries.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("summary", kotlinx.serialization.json.JsonPrimitive(body.summary))
                put("starts_at", kotlinx.serialization.json.JsonPrimitive(body.startsAt))
                put("ends_at", kotlinx.serialization.json.JsonPrimitive(body.endsAt))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.participantIds?.let { put("participant_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.allDay?.let { put("all_day", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.notify?.let { put("notify", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.url?.let { put("url", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.highlighted?.let { put("highlighted", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.status?.let { put("status", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.recurrenceSchedule?.let { put("recurrence_schedule", it) }
                body.recursUntil?.let { put("recurs_until", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.timeZoneName?.let { put("time_zone_name", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ScheduleEntry>(body)
        }
    }
}
