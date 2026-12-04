package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Projects surface as an interface, for injecting a test double.
 *
 * Depend on [ProjectsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ProjectsApi {
    /**
     * List the projects the current user has most recently visited, most recent visit first.
     */
    suspend fun listRecentProjects(): List<Project> =
        throw NotImplementedError("ProjectsApi.listRecentProjects is not faked: override it in your fake")

    /**
     * List projects (active by default; optionally archived/trashed)
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(options: ListProjectsOptions? = null): ListResult<Project> =
        throw NotImplementedError("ProjectsApi.list is not faked: override it in your fake")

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
     */
    suspend fun listPage(options: ListProjectsPageOptions? = null, continuation: String? = null): Page<Project> =
        throw NotImplementedError("ProjectsApi.listPage is not faked: override it in your fake")

    /**
     * Create a new project
     * @param body Request body
     */
    suspend fun create(body: CreateProjectBody): Project =
        throw NotImplementedError("ProjectsApi.create is not faked: override it in your fake")

    /**
     * Get a single project by id
     * @param projectId The project ID
     */
    suspend fun get(projectId: Long): Project =
        throw NotImplementedError("ProjectsApi.get is not faked: override it in your fake")

    /**
     * Update an existing project
     * @param projectId The project ID
     * @param body Request body
     */
    suspend fun update(projectId: Long, body: UpdateProjectBody): Project =
        throw NotImplementedError("ProjectsApi.update is not faked: override it in your fake")

    /**
     * Trash a project. Trashed items can be recovered.
     * @param projectId The project ID
     */
    suspend fun trash(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.trash is not faked: override it in your fake")

    /**
     * Upload or replace the project's logo.
     * @param projectId The project ID
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     */
    suspend fun updateProjectLogo(projectId: Long, data: ByteArray, filename: String, contentType: String): Unit =
        throw NotImplementedError("ProjectsApi.updateProjectLogo is not faked: override it in your fake")

    /**
     * Remove the project's logo. Wallpaper is unchanged.
     * @param projectId The project ID
     */
    suspend fun removeProjectLogo(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.removeProjectLogo is not faked: override it in your fake")

    /**
     * Record that the current user visited a project, moving it to the front of ListRecentProjects.
     * @param projectId The project ID
     */
    suspend fun recordProjectVisit(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.recordProjectVisit is not faked: override it in your fake")

    /**
     * Restore a project to active status from trash as well as from the archive.
     * @param projectId The project ID
     */
    suspend fun unarchive(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.unarchive is not faked: override it in your fake")

    /**
     * Archive a project, removing it from the active project list.
     * @param projectId The project ID
     */
    suspend fun archive(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.archive is not faked: override it in your fake")

    /**
     * Upload or replace the project's wallpaper.
     * @param projectId The project ID
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     * @param options Optional query parameters and pagination control
     */
    suspend fun updateProjectWallpaper(projectId: Long, data: ByteArray, filename: String, contentType: String, options: UpdateProjectWallpaperOptions? = null): Unit =
        throw NotImplementedError("ProjectsApi.updateProjectWallpaper is not faked: override it in your fake")

    /**
     * Remove the project's wallpaper.
     * @param projectId The project ID
     */
    suspend fun removeProjectWallpaper(projectId: Long): Unit =
        throw NotImplementedError("ProjectsApi.removeProjectWallpaper is not faked: override it in your fake")
}

/**
 * Service for Projects operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ProjectsService(client: AccountClient) : BaseService(client), ProjectsApi {

    /**
     * List the projects the current user has most recently visited, most recent visit first.
     */
    override suspend fun listRecentProjects(): List<Project> {
        val info = OperationInfo(
            service = "Projects",
            operation = "ListRecentProjects",
            resourceType = "project",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/my/recent_projects.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Project>>(body)
        }
    }

    /**
     * List projects (active by default; optionally archived/trashed)
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(options: ListProjectsOptions?): ListResult<Project> {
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
        return requestPaginated(info, options?.toPaginationOptions(), {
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
     */
    override suspend fun listPage(options: ListProjectsPageOptions?, continuation: String?): Page<Project> {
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
        return requestPage(info, continuation, "/projects.json", {
            httpGet("/projects.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Project>>(body)
        }
    }

    /**
     * Create a new project
     * @param body Request body
     */
    override suspend fun create(body: CreateProjectBody): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "CreateProject",
            resourceType = "project",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpPost("/projects.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.color?.let { put("color", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.purpose?.let { put("purpose", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.admissions?.let { put("admissions", kotlinx.serialization.json.JsonPrimitive(it)) }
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
     */
    override suspend fun get(projectId: Long): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "GetProject",
            resourceType = "project",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpGet("/projects/${projectId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Project>(body)
        }
    }

    /**
     * Update an existing project
     * @param projectId The project ID
     * @param body Request body
     */
    override suspend fun update(projectId: Long, body: UpdateProjectBody): Project {
        val info = OperationInfo(
            service = "Projects",
            operation = "UpdateProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpPut("/projects/${projectId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.admissions?.let { put("admissions", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.scheduleAttributes?.let { put("schedule_attributes", it) }
                body.wallpaperMode?.let { put("wallpaper_mode", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.color?.let { put("color", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.purpose?.let { put("purpose", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.timesheetEnabled?.let { put("timesheet_enabled", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Project>(body)
        }
    }

    /**
     * Trash a project. Trashed items can be recovered.
     * @param projectId The project ID
     */
    override suspend fun trash(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "TrashProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpDelete("/projects/${projectId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Upload or replace the project's logo.
     * @param projectId The project ID
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     */
    override suspend fun updateProjectLogo(projectId: Long, data: ByteArray, filename: String, contentType: String): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UpdateProjectLogo",
            resourceType = "project_logo",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpPutMultipart("/projects/${projectId}/logo.json", "logo", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the project's logo. Wallpaper is unchanged.
     * @param projectId The project ID
     */
    override suspend fun removeProjectLogo(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RemoveProjectLogo",
            resourceType = "project_logo",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpDelete("/projects/${projectId}/logo.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Record that the current user visited a project, moving it to the front of ListRecentProjects.
     * @param projectId The project ID
     */
    override suspend fun recordProjectVisit(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RecordProjectVisit",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpPost("/projects/${projectId}/recent_visit.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Restore a project to active status from trash as well as from the archive.
     * @param projectId The project ID
     */
    override suspend fun unarchive(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "UnarchiveProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpPut("/projects/${projectId}/status/active.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Archive a project, removing it from the active project list.
     * @param projectId The project ID
     */
    override suspend fun archive(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "ArchiveProject",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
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
     */
    override suspend fun updateProjectWallpaper(projectId: Long, data: ByteArray, filename: String, contentType: String, options: UpdateProjectWallpaperOptions?): Unit {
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
        request(info, {
            httpPutMultipart("/projects/${projectId}/wallpaper.json" + qs, "wallpaper", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the project's wallpaper.
     * @param projectId The project ID
     */
    override suspend fun removeProjectWallpaper(projectId: Long): Unit {
        val info = OperationInfo(
            service = "Projects",
            operation = "RemoveProjectWallpaper",
            resourceType = "project_wallpaper",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        request(info, {
            httpDelete("/projects/${projectId}/wallpaper.json", operationName = info.operation)
        }) { Unit }
    }
}
