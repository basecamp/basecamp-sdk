package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Recordings surface as an interface, for injecting a test double.
 *
 * Depend on [RecordingsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface RecordingsApi {
    /**
     * Get the state of a move or copy started by MoveRecording or CopyRecording.
     * @param filingId The filing ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getFiling(filingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Filing =
        throw NotImplementedError("RecordingsApi.getFiling is not faked: override it in your fake")

    /**
     * List recordings of a given type across projects
     * @param type Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(type: String, options: ListRecordingsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Recording> =
        throw NotImplementedError("RecordingsApi.list is not faked: override it in your fake")

    /**
     * List recordings of a given type across projects — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param type Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault. Required unless a
     *   [continuation] is given: it carries the query. Missing with none, a [BasecampException.Usage].
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(type: String? = null, options: ListRecordingsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Recording> =
        throw NotImplementedError("RecordingsApi.listPage is not faked: override it in your fake")

    /**
     * Get any recording by its id, without knowing its type.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Recording =
        throw NotImplementedError("RecordingsApi.get is not faked: override it in your fake")

    /**
     * List the recordings that link to a recording, newest first, up to 20.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listBacklinks(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): List<Recording> =
        throw NotImplementedError("RecordingsApi.listBacklinks is not faked: override it in your fake")

    /**
     * Start copying a recording into another project; poll GetFiling for the result.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun copy(recordingId: Long, body: CopyRecordingBody, requestOptions: RequestOptions = RequestOptions.Default): Filing =
        throw NotImplementedError("RecordingsApi.copy is not faked: override it in your fake")

    /**
     * Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun moveToVault(recordingId: Long, body: MoveRecordingToVaultBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("RecordingsApi.moveToVault is not faked: override it in your fake")

    /**
     * Start moving a recording into another project; poll GetFiling for the result.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun move(recordingId: Long, body: MoveRecordingBody, requestOptions: RequestOptions = RequestOptions.Default): Filing =
        throw NotImplementedError("RecordingsApi.move is not faked: override it in your fake")

    /**
     * Put a recording's card in the spotlight area on its project or template home page.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun spotlight(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Recording =
        throw NotImplementedError("RecordingsApi.spotlight is not faked: override it in your fake")

    /**
     * Remove a recording from the spotlight area.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unspotlight(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("RecordingsApi.unspotlight is not faked: override it in your fake")

    /**
     * Unarchive a recording (restore to active status)
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unarchive(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("RecordingsApi.unarchive is not faked: override it in your fake")

    /**
     * Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun archive(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("RecordingsApi.archive is not faked: override it in your fake")

    /**
     * Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently). Trashed items can be recovered.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun trash(recordingId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("RecordingsApi.trash is not faked: override it in your fake")
}

/**
 * Service for Recordings operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
open class RecordingsService(client: AccountClient) : BaseService(client), RecordingsApi {

    /**
     * Get the state of a move or copy started by MoveRecording or CopyRecording.
     * @param filingId The filing ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun getFiling(filingId: Long, requestOptions: RequestOptions): Filing {
        val info = OperationInfo(
            service = "Recordings",
            operation = "GetFiling",
            resourceType = "filing",
            isMutation = false,
            projectId = null,
            resourceId = filingId,
        )
        return request(info, requestOptions, {
            httpGet("/filings/${filingId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Filing>(body)
        }
    }

    /**
     * List recordings of a given type across projects
     * @param type Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun list(type: String, options: ListRecordingsOptions?, requestOptions: RequestOptions): ListResult<Recording> {
        val info = OperationInfo(
            service = "Recordings",
            operation = "ListRecordings",
            resourceType = "recording",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "type" to type,
            "bucket" to options?.bucket,
            "status" to options?.status,
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/projects/recordings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * List recordings of a given type across projects — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [list] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param type Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault. Required unless a
     *   [continuation] is given: it carries the query. Missing with none, a [BasecampException.Usage].
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    final override suspend fun listPage(type: String?, options: ListRecordingsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Recording> {
        requireUnlessContinuation(continuation, "type", type)
        val info = OperationInfo(
            service = "Recordings",
            operation = "ListRecordings",
            resourceType = "recording",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "type" to type,
            "bucket" to options?.bucket,
            "status" to options?.status,
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects/recordings.json", requestOptions, {
            httpGet("/projects/recordings.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Get any recording by its id, without knowing its type.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun get(recordingId: Long, requestOptions: RequestOptions): Recording {
        val info = OperationInfo(
            service = "Recordings",
            operation = "GetRecording",
            resourceType = "recording",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpGet("/recordings/${recordingId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Recording>(body)
        }
    }

    /**
     * List the recordings that link to a recording, newest first, up to 20.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun listBacklinks(recordingId: Long, requestOptions: RequestOptions): List<Recording> {
        val info = OperationInfo(
            service = "Recordings",
            operation = "ListBacklinks",
            resourceType = "backlink",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpGet("/recordings/${recordingId}/backlinks.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Recording>>(body)
        }
    }

    /**
     * Start copying a recording into another project; poll GetFiling for the result.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun copy(recordingId: Long, body: CopyRecordingBody, requestOptions: RequestOptions): Filing {
        val info = OperationInfo(
            service = "Recordings",
            operation = "CopyRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/copies.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.filingDestinationId?.let { put("filing_destination_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.destinationProjectId?.let { put("destination_project_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.includeComments?.let { put("include_comments", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Filing>(body)
        }
    }

    /**
     * Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun moveToVault(recordingId: Long, body: MoveRecordingToVaultBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Recordings",
            operation = "MoveRecordingToVault",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/filing.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("parent_id", kotlinx.serialization.json.JsonPrimitive(body.parentId))
                body.position?.let { put("position", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Start moving a recording into another project; poll GetFiling for the result.
     * @param recordingId The recording ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun move(recordingId: Long, body: MoveRecordingBody, requestOptions: RequestOptions): Filing {
        val info = OperationInfo(
            service = "Recordings",
            operation = "MoveRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/moves.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.filingDestinationId?.let { put("filing_destination_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.destinationProjectId?.let { put("destination_project_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.parentId?.let { put("parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Filing>(body)
        }
    }

    /**
     * Put a recording's card in the spotlight area on its project or template home page.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun spotlight(recordingId: Long, requestOptions: RequestOptions): Recording {
        val info = OperationInfo(
            service = "Recordings",
            operation = "SpotlightRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/recordings/${recordingId}/spotlight.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Recording>(body)
        }
    }

    /**
     * Remove a recording from the spotlight area.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun unspotlight(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Recordings",
            operation = "UnspotlightRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpDelete("/recordings/${recordingId}/spotlight.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Unarchive a recording (restore to active status)
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun unarchive(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Recordings",
            operation = "UnarchiveRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPut("/recordings/${recordingId}/status/active.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun archive(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Recordings",
            operation = "ArchiveRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPut("/recordings/${recordingId}/status/archived.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently). Trashed items can be recovered.
     * @param recordingId The recording ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    final override suspend fun trash(recordingId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Recordings",
            operation = "TrashRecording",
            resourceType = "recording",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, requestOptions, {
            httpPut("/recordings/${recordingId}/status/trashed.json", operationName = info.operation)
        }) { Unit }
    }
}
