package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Folders surface as an interface, for injecting a test double.
 *
 * Depend on [FoldersApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface FoldersApi {
    /**
     * List the authenticated user's folders in home-screen order.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listFolders(requestOptions: RequestOptions = RequestOptions.Default): List<Folder> =
        throw NotImplementedError("FoldersApi.listFolders is not faked: override it in your fake")

    /**
     * Create a folder for the authenticated user and file the given projects into it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createFolder(body: CreateFolderBody, requestOptions: RequestOptions = RequestOptions.Default): FolderWithProjects =
        throw NotImplementedError("FoldersApi.createFolder is not faked: override it in your fake")

    /**
     * Get one folder, with the projects grouped inside it expanded under `projects`.
     * @param folderId The folder ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getFolder(folderId: Long, requestOptions: RequestOptions = RequestOptions.Default): FolderWithProjects =
        throw NotImplementedError("FoldersApi.getFolder is not faked: override it in your fake")

    /**
     * Rename a folder.
     * @param folderId The folder ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateFolder(folderId: Long, body: UpdateFolderBody, requestOptions: RequestOptions = RequestOptions.Default): FolderWithProjects =
        throw NotImplementedError("FoldersApi.updateFolder is not faked: override it in your fake")

    /**
     * Delete a folder and unpin its projects from the home screen.
     * @param folderId The folder ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteFolder(folderId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("FoldersApi.deleteFolder is not faked: override it in your fake")
}

/**
 * Service for Folders operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class FoldersService(client: AccountClient) : BaseService(client), FoldersApi {

    /**
     * List the authenticated user's folders in home-screen order.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listFolders(requestOptions: RequestOptions): List<Folder> {
        val info = OperationInfo(
            service = "Folders",
            operation = "ListFolders",
            resourceType = "folder",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/stacks.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Folder>>(body)
        }
    }

    /**
     * Create a folder for the authenticated user and file the given projects into it.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createFolder(body: CreateFolderBody, requestOptions: RequestOptions): FolderWithProjects {
        val info = OperationInfo(
            service = "Folders",
            operation = "CreateFolder",
            resourceType = "folder",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/stacks.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.projectIds?.let { put("project_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<FolderWithProjects>(body)
        }
    }

    /**
     * Get one folder, with the projects grouped inside it expanded under `projects`.
     * @param folderId The folder ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getFolder(folderId: Long, requestOptions: RequestOptions): FolderWithProjects {
        val info = OperationInfo(
            service = "Folders",
            operation = "GetFolder",
            resourceType = "folder",
            isMutation = false,
            projectId = null,
            resourceId = folderId,
        )
        return request(info, requestOptions, {
            httpGet("/stacks/${folderId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<FolderWithProjects>(body)
        }
    }

    /**
     * Rename a folder.
     * @param folderId The folder ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateFolder(folderId: Long, body: UpdateFolderBody, requestOptions: RequestOptions): FolderWithProjects {
        val info = OperationInfo(
            service = "Folders",
            operation = "UpdateFolder",
            resourceType = "folder",
            isMutation = true,
            projectId = null,
            resourceId = folderId,
        )
        return request(info, requestOptions, {
            httpPut("/stacks/${folderId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<FolderWithProjects>(body)
        }
    }

    /**
     * Delete a folder and unpin its projects from the home screen.
     * @param folderId The folder ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun deleteFolder(folderId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Folders",
            operation = "DeleteFolder",
            resourceType = "folder",
            isMutation = true,
            projectId = null,
            resourceId = folderId,
        )
        request(info, requestOptions, {
            httpDelete("/stacks/${folderId}.json", operationName = info.operation)
        }) { Unit }
    }
}
