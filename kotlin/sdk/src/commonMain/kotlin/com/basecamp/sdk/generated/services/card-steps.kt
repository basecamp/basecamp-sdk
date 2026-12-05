package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The CardSteps surface as an interface, for injecting a test double.
 *
 * Depend on [CardStepsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CardStepsApi {
    /**
     * Reposition a step within a card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reposition(cardId: Long, body: RepositionCardStepBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("CardStepsApi.reposition is not faked: override it in your fake")

    /**
     * Create a step on a card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(cardId: Long, body: CreateCardStepBody, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("CardStepsApi.create is not faked: override it in your fake")

    /**
     * Get a step by ID
     * @param stepId The step ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(stepId: Long, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("CardStepsApi.get is not faked: override it in your fake")

    /**
     * Update an existing step
     * @param stepId The step ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(stepId: Long, body: UpdateCardStepBody, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("CardStepsApi.update is not faked: override it in your fake")

    /**
     * Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
     * @param stepId The step ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun setCompletion(stepId: Long, body: SetCardStepCompletionBody, requestOptions: RequestOptions = RequestOptions.Default): Subtask =
        throw NotImplementedError("CardStepsApi.setCompletion is not faked: override it in your fake")
}

/**
 * Service for CardSteps operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CardStepsService(client: AccountClient) : BaseService(client), CardStepsApi {

    /**
     * Reposition a step within a card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reposition(cardId: Long, body: RepositionCardStepBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "CardSteps",
            operation = "RepositionCardStep",
            resourceType = "card_step",
            isMutation = true,
            projectId = null,
            resourceId = cardId,
        )
        request(info, requestOptions, {
            httpPost("/card_tables/cards/${cardId}/positions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("source_id", kotlinx.serialization.json.JsonPrimitive(body.sourceId))
                put("position", kotlinx.serialization.json.JsonPrimitive(body.position))
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Create a step on a card
     * @param cardId The card ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(cardId: Long, body: CreateCardStepBody, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "CardSteps",
            operation = "CreateCardStep",
            resourceType = "card_step",
            isMutation = true,
            projectId = null,
            resourceId = cardId,
        )
        return request(info, requestOptions, {
            httpPost("/card_tables/cards/${cardId}/steps.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Get a step by ID
     * @param stepId The step ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(stepId: Long, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "CardSteps",
            operation = "GetCardStep",
            resourceType = "card_step",
            isMutation = false,
            projectId = null,
            resourceId = stepId,
        )
        return request(info, requestOptions, {
            httpGet("/card_tables/steps/${stepId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Update an existing step
     * @param stepId The step ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(stepId: Long, body: UpdateCardStepBody, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "CardSteps",
            operation = "UpdateCardStep",
            resourceType = "card_step",
            isMutation = true,
            projectId = null,
            resourceId = stepId,
        )
        return request(info, requestOptions, {
            httpPut("/card_tables/steps/${stepId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.dueOn?.let { put("due_on", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.assigneeIds?.let { put("assignee_ids", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }

    /**
     * Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
     * @param stepId The step ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun setCompletion(stepId: Long, body: SetCardStepCompletionBody, requestOptions: RequestOptions): Subtask {
        val info = OperationInfo(
            service = "CardSteps",
            operation = "SetCardStepCompletion",
            resourceType = "card_step_completion",
            isMutation = true,
            projectId = null,
            resourceId = stepId,
        )
        return request(info, requestOptions, {
            httpPut("/card_tables/steps/${stepId}/completions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("completion", kotlinx.serialization.json.JsonPrimitive(body.completion))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Subtask>(body)
        }
    }
}
