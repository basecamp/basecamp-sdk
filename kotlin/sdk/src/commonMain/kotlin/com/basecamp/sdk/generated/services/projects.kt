package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Projects operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ProjectsService(client: AccountClient) : BaseService(client) {

    /**
     * Star a bucket (a project or a folder) on the current user's home page.
     * @param bucketId The bucket ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun starBucket(bucketId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "StarBucket",
            resourceType = "resource",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/stars.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Star a bucket (a project or a folder) on the current user's home page.
     *
     * Sent to a server-provided [StarLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Star link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun starBucketByLink(link: StarLink, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val target = linkTarget(link.url, "Star", "stars")
        val info = OperationInfo(
            service = "Projects",
            operation = "StarBucket",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the current user's star from a bucket (a project or a folder).
     * @param bucketId The bucket ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unstarBucket(bucketId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UnstarBucket",
            resourceType = "resource",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/buckets/${bucketId}/stars.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the current user's star from a bucket (a project or a folder).
     *
     * Sent to a server-provided [StarLink] rather than an id-built path (SPEC.md §24).
     * The link must be on the configured origin (or its app host), for this account,
     * and end in this kind's path; otherwise a usage error is thrown before anything is sent.
     * @param link The Star link, as read from a model or persisted
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unstarBucketByLink(link: StarLink, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val target = linkTarget(link.url, "Star", "stars")
        val info = OperationInfo(
            service = "Projects",
            operation = "UnstarBucket",
            resourceType = "resource",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete(target, operationName = info.operation)
        }) { Unit }
    }

    /**
     * List the projects the current user has most recently visited, most recent visit first.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listRecentProjects(requestOptions: RequestOptions = RequestOptions.Default): List<Project> {
        val info = OperationInfo(
            service = "Projects",
            operation = "ListRecentProjects",
            resourceType = "project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/recent_projects.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Project>>(body)
        }
    }

    /**
     * List projects (active by default; optionally archived/trashed)
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(options: ListProjectsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Project> {
        val info = OperationInfo(
            service = "Projects",
            operation = "ListProjects",
            resourceType = "project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/projects.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Project>>(body)
        }
    }

    /**
     * List projects (active by default; optionally archived/trashed) — one page.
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(options: ListProjectsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Project> {
        val info = OperationInfo(
            service = "Projects",
            operation = "ListProjects",
            resourceType = "project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects.json", requestOptions, {
            httpGet("/projects.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Project>>(body)
        }
    }

    /**
     * Create a new project
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: CreateProjectBody, requestOptions: RequestOptions = RequestOptions.Default): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "CreateProject",
            resourceType = "project",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/projects.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.color?.let { put("color", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.purpose?.let { put("purpose", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.admissions?.let { put("admissions", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.timesheetEnabled?.let { put("timesheet_enabled", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.wallpaperMode?.let { put("wallpaper_mode", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Project>(body)
        }
    }

    /**
     * Get a single project by id
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "GetProject",
            resourceType = "project",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/projects/${projectId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Project>(body)
        }
    }

    /**
     * Update an existing project
     * @param projectId The project ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(projectId: Long, body: UpdateProjectBody, requestOptions: RequestOptions = RequestOptions.Default): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "UpdateProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/projects/${projectId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.admissions?.let { put("admissions", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.scheduleAttributes?.let { put("schedule_attributes", it) }
                body.wallpaperMode?.let { put("wallpaper_mode", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.color?.let { put("color", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.purpose?.let { put("purpose", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.timesheetEnabled?.let { put("timesheet_enabled", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Project>(body)
        }
    }

    /**
     * Trash a project. Trashed items can be recovered.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun trash(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "TrashProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/projects/${projectId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Upload or replace the project's logo.
     * @param projectId The project ID
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateProjectLogo(projectId: Long, data: ByteArray, filename: String, contentType: String, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UpdateProjectLogo",
            resourceType = "project_logo",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPutMultipart("/projects/${projectId}/logo.json", "logo", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the project's logo. Wallpaper is unchanged.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun removeProjectLogo(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RemoveProjectLogo",
            resourceType = "project_logo",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/projects/${projectId}/logo.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Record that the current user visited a project, moving it to the front of ListRecentProjects.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun recordProjectVisit(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RecordProjectVisit",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPost("/projects/${projectId}/recent_visit.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Restore a project to active status from trash as well as from the archive.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun unarchive(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UnarchiveProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPut("/projects/${projectId}/status/active.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Archive a project, removing it from the active project list.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun archive(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "ArchiveProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPut("/projects/${projectId}/status/archived.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Upload or replace the project's wallpaper.
     * @param projectId The project ID
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateProjectWallpaper(projectId: Long, data: ByteArray, filename: String, contentType: String, options: UpdateProjectWallpaperOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UpdateProjectWallpaper",
            resourceType = "project_wallpaper",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "mode" to options?.mode,
        )
        request(info, requestOptions, {
            httpPutMultipart("/projects/${projectId}/wallpaper.json" + qs, "wallpaper", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the project's wallpaper.
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun removeProjectWallpaper(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RemoveProjectWallpaper",
            resourceType = "project_wallpaper",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/projects/${projectId}/wallpaper.json", operationName = info.operation)
        }) { Unit }
    }
}
