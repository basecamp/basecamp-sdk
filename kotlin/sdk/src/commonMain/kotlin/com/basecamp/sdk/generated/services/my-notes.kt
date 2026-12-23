package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The MyNotes surface as an interface, for injecting a test double.
 *
 * Depend on [MyNotesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface MyNotesApi {
    /**
     * Get the authenticated user's note — a per-person notebook singleton at /my/notes.json.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getMyNote(requestOptions: RequestOptions = RequestOptions.Default): MyNote =
        throw NotImplementedError("MyNotesApi.getMyNote is not faked: override it in your fake")

    /**
     * Replace the note's content, recording a new revision server-side.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateMyNote(body: UpdateMyNoteBody, requestOptions: RequestOptions = RequestOptions.Default): MyNote =
        throw NotImplementedError("MyNotesApi.updateMyNote is not faked: override it in your fake")
}

/**
 * Service for MyNotes operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class MyNotesService(client: AccountClient) : BaseService(client), MyNotesApi {

    /**
     * Get the authenticated user's note — a per-person notebook singleton at /my/notes.json.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getMyNote(requestOptions: RequestOptions): MyNote {
        val info = OperationInfo(
            service = "MyNotes",
            operation = "GetMyNote",
            resourceType = "my_note",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/notes.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<MyNote>(body)
        }
    }

    /**
     * Replace the note's content, recording a new revision server-side.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateMyNote(body: UpdateMyNoteBody, requestOptions: RequestOptions): MyNote {
        val info = OperationInfo(
            service = "MyNotes",
            operation = "UpdateMyNote",
            resourceType = "my_note",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/my/notes.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("note", body.note)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<MyNote>(body)
        }
    }
}
