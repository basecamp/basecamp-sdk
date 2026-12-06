package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Timesheets surface as an interface, for injecting a test double.
 *
 * Depend on [TimesheetsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TimesheetsApi {
    /**
     * Get timesheet for a specific project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun forProject(projectId: Long, options: GetProjectTimesheetOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<TimesheetEntry> =
        throw NotImplementedError("TimesheetsApi.forProject is not faked: override it in your fake")

    /**
     * Get timesheet for a specific project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [forProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun forProjectPage(projectId: Long, options: GetProjectTimesheetPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<TimesheetEntry> =
        throw NotImplementedError("TimesheetsApi.forProjectPage is not faked: override it in your fake")

    /**
     * Get timesheet for a specific recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun forRecording(recordingId: Long, options: GetRecordingTimesheetOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<TimesheetEntry> =
        throw NotImplementedError("TimesheetsApi.forRecording is not faked: override it in your fake")

    /**
     * Get timesheet for a specific recording — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [forRecording] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun forRecordingPage(recordingId: Long, options: GetRecordingTimesheetPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<TimesheetEntry> =
        throw NotImplementedError("TimesheetsApi.forRecordingPage is not faked: override it in your fake")

    /**
     * Create a timesheet entry on a recording
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(recordingId: Long, body: CreateTimesheetEntryBody, requestOptions: RequestOptions = RequestOptions.Default): TimesheetEntry =
        throw NotImplementedError("TimesheetsApi.create is not faked: override it in your fake")

    /**
     * Get account-wide timesheet report
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun report(options: GetTimesheetReportOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): List<TimesheetEntry> =
        throw NotImplementedError("TimesheetsApi.report is not faked: override it in your fake")

    /**
     * Get a single timesheet entry
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(entryId: Long, requestOptions: RequestOptions = RequestOptions.Default): TimesheetEntry =
        throw NotImplementedError("TimesheetsApi.get is not faked: override it in your fake")

    /**
     * Update a timesheet entry
     * @param entryId The entry ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(entryId: Long, body: UpdateTimesheetEntryBody, requestOptions: RequestOptions = RequestOptions.Default): TimesheetEntry =
        throw NotImplementedError("TimesheetsApi.update is not faked: override it in your fake")

    /**
     * Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun destroy(entryId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TimesheetsApi.destroy is not faked: override it in your fake")
}

/**
 * Service for Timesheets operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class TimesheetsService(client: AccountClient) : BaseService(client), TimesheetsApi {

    /**
     * Get timesheet for a specific project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun forProject(projectId: Long, options: GetProjectTimesheetOptions?, requestOptions: RequestOptions): ListResult<TimesheetEntry> {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetProjectTimesheet",
            resourceType = "project_timesheet",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "from" to options?.from,
            "to" to options?.to,
            "person_id" to options?.personId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/projects/${projectId}/timesheet.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimesheetEntry>>(body)
        }
    }

    /**
     * Get timesheet for a specific project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [forProject] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param projectId The project ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun forProjectPage(projectId: Long, options: GetProjectTimesheetPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<TimesheetEntry> {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetProjectTimesheet",
            resourceType = "project_timesheet",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "from" to options?.from,
            "to" to options?.to,
            "person_id" to options?.personId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects/${projectId}/timesheet.json", requestOptions, {
            httpGet("/projects/${projectId}/timesheet.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimesheetEntry>>(body)
        }
    }

    /**
     * Get timesheet for a specific recording
     * @param recordingId The recording ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun forRecording(recordingId: Long, options: GetRecordingTimesheetOptions?, requestOptions: RequestOptions): ListResult<TimesheetEntry> {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetRecordingTimesheet",
            resourceType = "recording_timesheet",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "from" to options?.from,
            "to" to options?.to,
            "person_id" to options?.personId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/recordings/${recordingId}/timesheet.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimesheetEntry>>(body)
        }
    }

    /**
     * Get timesheet for a specific recording — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [forRecording] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param recordingId The recording ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun forRecordingPage(recordingId: Long, options: GetRecordingTimesheetPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<TimesheetEntry> {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetRecordingTimesheet",
            resourceType = "recording_timesheet",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        val qs = buildQueryString(
            "from" to options?.from,
            "to" to options?.to,
            "person_id" to options?.personId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/recordings/${recordingId}/timesheet.json", requestOptions, {
            httpGet("/recordings/${recordingId}/timesheet.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimesheetEntry>>(body)
        }
    }

    /**
     * Create a timesheet entry on a recording
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(recordingId: Long, body: CreateTimesheetEntryBody, requestOptions: RequestOptions): TimesheetEntry {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "CreateTimesheetEntry",
            resourceType = "timesheet_entry",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/timesheet/entries.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("date", kotlinx.serialization.json.JsonPrimitive(body.date))
                put("hours", kotlinx.serialization.json.JsonPrimitive(body.hours))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.personId?.let { put("person_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<TimesheetEntry>(body)
        }
    }

    /**
     * Get account-wide timesheet report
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun report(options: GetTimesheetReportOptions?, requestOptions: RequestOptions): List<TimesheetEntry> {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetTimesheetReport",
            resourceType = "timesheet_report",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "from" to options?.from,
            "to" to options?.to,
            "person_id" to options?.personId,
        )
        return request(info, requestOptions, {
            httpGet("/reports/timesheet.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<TimesheetEntry>>(body)
        }
    }

    /**
     * Get a single timesheet entry
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(entryId: Long, requestOptions: RequestOptions): TimesheetEntry {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "GetTimesheetEntry",
            resourceType = "timesheet_entry",
            isMutation = false,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpGet("/timesheet_entries/${entryId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<TimesheetEntry>(body)
        }
    }

    /**
     * Update a timesheet entry
     * @param entryId The entry ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(entryId: Long, body: UpdateTimesheetEntryBody, requestOptions: RequestOptions): TimesheetEntry {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "UpdateTimesheetEntry",
            resourceType = "timesheet_entry",
            isMutation = true,
            projectId = null,
            resourceId = entryId,
        )
        return request(info, requestOptions, {
            httpPut("/timesheet_entries/${entryId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.date?.let { put("date", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.hours?.let { put("hours", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.personId?.let { put("person_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<TimesheetEntry>(body)
        }
    }

    /**
     * Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
     * @param entryId The entry ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun destroy(entryId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Timesheets",
            operation = "DestroyTimesheetEntry",
            resourceType = "timesheet_entry",
            isMutation = true,
            projectId = null,
            resourceId = entryId,
        )
        request(info, requestOptions, {
            httpDelete("/timesheet_entries/${entryId}.json", operationName = info.operation)
        }) { Unit }
    }
}
