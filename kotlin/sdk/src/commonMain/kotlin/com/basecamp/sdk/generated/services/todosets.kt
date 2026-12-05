package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Todosets surface as an interface, for injecting a test double.
 *
 * Depend on [TodosetsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TodosetsApi {
    /**
     * Get a todoset (container for todolists in a project)
     * @param todosetId The todoset ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(todosetId: Long, requestOptions: RequestOptions = RequestOptions.Default): Todoset =
        throw NotImplementedError("TodosetsApi.get is not faked: override it in your fake")
}

/**
 * Service for Todosets operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class TodosetsService(client: AccountClient) : BaseService(client), TodosetsApi {

    /**
     * Get a todoset (container for todolists in a project)
     * @param todosetId The todoset ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(todosetId: Long, requestOptions: RequestOptions): Todoset {
        val info = OperationInfo(
            service = "Todosets",
            operation = "GetTodoset",
            resourceType = "todoset",
            isMutation = false,
            projectId = null,
            resourceId = todosetId,
        )
        return request(info, requestOptions, {
            httpGet("/todosets/${todosetId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todoset>(body)
        }
    }
}
