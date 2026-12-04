package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Tools surface as an interface, for injecting a test double.
 *
 * Depend on [ToolsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ToolsApi {
    /**
     * Create a tool in a project dock
     * @param bucketId The bucket ID
     * @param body Request body
     */
    suspend fun create(bucketId: Long, body: CreateToolBody): Tool =
        throw NotImplementedError("ToolsApi.create is not faked: override it in your fake")

    /**
     * Get a dock tool by id
     * @param toolId The tool ID
     */
    suspend fun get(toolId: Long): Tool =
        throw NotImplementedError("ToolsApi.get is not faked: override it in your fake")

    /**
     * Update (rename) an existing tool
     * @param toolId The tool ID
     * @param body Request body
     */
    suspend fun update(toolId: Long, body: UpdateToolBody): Tool =
        throw NotImplementedError("ToolsApi.update is not faked: override it in your fake")

    /**
     * Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool.
     * @param toolId The tool ID
     */
    suspend fun delete(toolId: Long): Unit =
        throw NotImplementedError("ToolsApi.delete is not faked: override it in your fake")

    /**
     * Enable a tool (show it on the project dock)
     * @param toolId The tool ID
     */
    suspend fun enable(toolId: Long): Unit =
        throw NotImplementedError("ToolsApi.enable is not faked: override it in your fake")

    /**
     * Reposition a tool on the project dock
     * @param toolId The tool ID
     * @param body Request body
     */
    suspend fun reposition(toolId: Long, body: RepositionToolBody): Unit =
        throw NotImplementedError("ToolsApi.reposition is not faked: override it in your fake")

    /**
     * Disable a tool (hide it from the project dock)
     * @param toolId The tool ID
     */
    suspend fun disable(toolId: Long): Unit =
        throw NotImplementedError("ToolsApi.disable is not faked: override it in your fake")
}

/**
 * Service for Tools operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ToolsService(client: AccountClient) : BaseService(client), ToolsApi {

    /**
     * Create a tool in a project dock
     * @param bucketId The bucket ID
     * @param body Request body
     */
    override suspend fun create(bucketId: Long, body: CreateToolBody): Tool {
        val info = OperationInfo(
            service = "Tools",
            operation = "CreateTool",
            resourceType = "tool",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        return request(info, {
            httpPost("/buckets/${bucketId}/dock/tools.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("tool_type", kotlinx.serialization.json.JsonPrimitive(body.toolType))
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Tool>(body)
        }
    }

    /**
     * Get a dock tool by id
     * @param toolId The tool ID
     */
    override suspend fun get(toolId: Long): Tool {
        val info = OperationInfo(
            service = "Tools",
            operation = "GetTool",
            resourceType = "tool",
            isMutation = false,
            projectId = null,
            resourceId = toolId,
        )
        return request(info, {
            httpGet("/dock/tools/${toolId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Tool>(body)
        }
    }

    /**
     * Update (rename) an existing tool
     * @param toolId The tool ID
     * @param body Request body
     */
    override suspend fun update(toolId: Long, body: UpdateToolBody): Tool {
        val info = OperationInfo(
            service = "Tools",
            operation = "UpdateTool",
            resourceType = "tool",
            isMutation = true,
            projectId = null,
            resourceId = toolId,
        )
        return request(info, {
            httpPut("/dock/tools/${toolId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Tool>(body)
        }
    }

    /**
     * Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool.
     * @param toolId The tool ID
     */
    override suspend fun delete(toolId: Long): Unit {
        val info = OperationInfo(
            service = "Tools",
            operation = "DeleteTool",
            resourceType = "tool",
            isMutation = true,
            projectId = null,
            resourceId = toolId,
        )
        request(info, {
            httpDelete("/dock/tools/${toolId}", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Enable a tool (show it on the project dock)
     * @param toolId The tool ID
     */
    override suspend fun enable(toolId: Long): Unit {
        val info = OperationInfo(
            service = "Tools",
            operation = "EnableTool",
            resourceType = "tool",
            isMutation = true,
            projectId = null,
            resourceId = toolId,
        )
        request(info, {
            httpPost("/recordings/${toolId}/position.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Reposition a tool on the project dock
     * @param toolId The tool ID
     * @param body Request body
     */
    override suspend fun reposition(toolId: Long, body: RepositionToolBody): Unit {
        val info = OperationInfo(
            service = "Tools",
            operation = "RepositionTool",
            resourceType = "tool",
            isMutation = true,
            projectId = null,
            resourceId = toolId,
        )
        request(info, {
            httpPut("/recordings/${toolId}/position.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Disable a tool (hide it from the project dock)
     * @param toolId The tool ID
     */
    override suspend fun disable(toolId: Long): Unit {
        val info = OperationInfo(
            service = "Tools",
            operation = "DisableTool",
            resourceType = "tool",
            isMutation = true,
            projectId = null,
            resourceId = toolId,
        )
        request(info, {
            httpDelete("/recordings/${toolId}/position.json", operationName = info.operation)
        }) { Unit }
    }
}
