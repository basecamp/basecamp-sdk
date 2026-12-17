package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Templates surface as an interface, for injecting a test double.
 *
 * Depend on [TemplatesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface TemplatesApi {
    /**
     * Templatify a to-do list or card table
     * @param bucketId The bucket ID
     * @param recordingId The to-do list or card table to templatify. Anything else is a 403.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createTemplatification(bucketId: Long, recordingId: Long, body: CreateTemplatificationBody, requestOptions: RequestOptions = RequestOptions.Default): Templatification =
        throw NotImplementedError("TemplatesApi.createTemplatification is not faked: override it in your fake")

    /**
     * Get a templatification
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param templatificationId The templatification ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getTemplatification(bucketId: Long, recordingId: Long, templatificationId: Long, requestOptions: RequestOptions = RequestOptions.Default): Templatification =
        throw NotImplementedError("TemplatesApi.getTemplatification is not faked: override it in your fake")

    /**
     * Get the account's card table templates
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getLibraryCardTables(requestOptions: RequestOptions = RequestOptions.Default): TemplateLibraryCardTables =
        throw NotImplementedError("TemplatesApi.getLibraryCardTables is not faked: override it in your fake")

    /**
     * Create a card table template with the default columns
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createLibraryCardTable(body: CreateTemplateLibraryCardTableBody, requestOptions: RequestOptions = RequestOptions.Default): CardTable =
        throw NotImplementedError("TemplatesApi.createLibraryCardTable is not faked: override it in your fake")

    /**
     * Start copying a to-do list or card table template into a project
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createLibraryCopy(body: CreateTemplateLibraryCopyBody, requestOptions: RequestOptions = RequestOptions.Default): TemplateLibraryCopy =
        throw NotImplementedError("TemplatesApi.createLibraryCopy is not faked: override it in your fake")

    /**
     * Get the current status of a to-do list template copy
     * @param copyId The copy ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getLibraryCopy(copyId: Long, requestOptions: RequestOptions = RequestOptions.Default): TemplateLibraryCopy =
        throw NotImplementedError("TemplatesApi.getLibraryCopy is not faked: override it in your fake")

    /**
     * Get the account's to-do list templates
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getLibraryTodolists(requestOptions: RequestOptions = RequestOptions.Default): TemplateLibraryTodolists =
        throw NotImplementedError("TemplatesApi.getLibraryTodolists is not faked: override it in your fake")

    /**
     * Create an empty to-do list template
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createLibraryTodolist(body: CreateTemplateLibraryTodolistBody, requestOptions: RequestOptions = RequestOptions.Default): Todolist =
        throw NotImplementedError("TemplatesApi.createLibraryTodolist is not faked: override it in your fake")

    /**
     * List all templates visible to the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(options: ListTemplatesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Template> =
        throw NotImplementedError("TemplatesApi.list is not faked: override it in your fake")

    /**
     * List all templates visible to the current user — one page.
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
    suspend fun listPage(options: ListTemplatesPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Template> =
        throw NotImplementedError("TemplatesApi.listPage is not faked: override it in your fake")

    /**
     * Create a new template
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: CreateTemplateBody, requestOptions: RequestOptions = RequestOptions.Default): Template =
        throw NotImplementedError("TemplatesApi.create is not faked: override it in your fake")

    /**
     * Get a single template by id
     * @param templateId The template ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(templateId: Long, requestOptions: RequestOptions = RequestOptions.Default): Template =
        throw NotImplementedError("TemplatesApi.get is not faked: override it in your fake")

    /**
     * Update an existing template
     * @param templateId The template ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(templateId: Long, body: UpdateTemplateBody, requestOptions: RequestOptions = RequestOptions.Default): Template =
        throw NotImplementedError("TemplatesApi.update is not faked: override it in your fake")

    /**
     * Delete a template (trash it)
     * @param templateId The template ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(templateId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("TemplatesApi.delete is not faked: override it in your fake")

    /**
     * Create a project from a template (asynchronous)
     * @param templateId The template ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createProject(templateId: Long, body: CreateProjectFromTemplateBody, requestOptions: RequestOptions = RequestOptions.Default): ProjectConstruction =
        throw NotImplementedError("TemplatesApi.createProject is not faked: override it in your fake")

    /**
     * Get the status of a project construction
     * @param templateId The template ID
     * @param constructionId The construction ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getConstruction(templateId: Long, constructionId: Long, requestOptions: RequestOptions = RequestOptions.Default): ProjectConstruction =
        throw NotImplementedError("TemplatesApi.getConstruction is not faked: override it in your fake")
}

/**
 * Service for Templates operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class TemplatesService(client: AccountClient) : BaseService(client), TemplatesApi {

    /**
     * Templatify a to-do list or card table
     * @param bucketId The bucket ID
     * @param recordingId The to-do list or card table to templatify. Anything else is a 403.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createTemplatification(bucketId: Long, recordingId: Long, body: CreateTemplatificationBody, requestOptions: RequestOptions): Templatification {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateTemplatification",
            resourceType = "templatification",
            isMutation = true,
            projectId = bucketId,
            resourceId = recordingId,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/recordings/${recordingId}/templatifications.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.templateName?.let { put("template_name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.copyComments?.let { put("copy_comments", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.copyAssignments?.let { put("copy_assignments", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.moveCardsToTriage?.let { put("move_cards_to_triage", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Templatification>(body)
        }
    }

    /**
     * Get a templatification
     * @param bucketId The bucket ID
     * @param recordingId The recording ID
     * @param templatificationId The templatification ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getTemplatification(bucketId: Long, recordingId: Long, templatificationId: Long, requestOptions: RequestOptions): Templatification {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetTemplatification",
            resourceType = "templatification",
            isMutation = false,
            projectId = bucketId,
            resourceId = templatificationId,
        )
        return request(info, requestOptions, {
            httpGet("/buckets/${bucketId}/recordings/${recordingId}/templatifications/${templatificationId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Templatification>(body)
        }
    }

    /**
     * Get the account's card table templates
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getLibraryCardTables(requestOptions: RequestOptions): TemplateLibraryCardTables {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetTemplateLibraryCardTables",
            resourceType = "template_library_card_table",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/template_library/card_tables.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<TemplateLibraryCardTables>(body)
        }
    }

    /**
     * Create a card table template with the default columns
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createLibraryCardTable(body: CreateTemplateLibraryCardTableBody, requestOptions: RequestOptions): CardTable {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateTemplateLibraryCardTable",
            resourceType = "template_library_card_table",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/template_library/card_tables.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<CardTable>(body)
        }
    }

    /**
     * Start copying a to-do list or card table template into a project
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createLibraryCopy(body: CreateTemplateLibraryCopyBody, requestOptions: RequestOptions): TemplateLibraryCopy {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateTemplateLibraryCopy",
            resourceType = "template_library_copy",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/template_library/copies.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("template_recording_id", kotlinx.serialization.json.JsonPrimitive(body.templateRecordingId))
                body.destinationProjectId?.let { put("destination_project_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.destinationParentId?.let { put("destination_parent_id", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.addingPeopleConfirmed?.let { put("adding_people_confirmed", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<TemplateLibraryCopy>(body)
        }
    }

    /**
     * Get the current status of a to-do list template copy
     * @param copyId The copy ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getLibraryCopy(copyId: Long, requestOptions: RequestOptions): TemplateLibraryCopy {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetTemplateLibraryCopy",
            resourceType = "template_library_copy",
            isMutation = false,
            projectId = null,
            resourceId = copyId,
        )
        return request(info, requestOptions, {
            httpGet("/template_library/copies/${copyId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<TemplateLibraryCopy>(body)
        }
    }

    /**
     * Get the account's to-do list templates
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getLibraryTodolists(requestOptions: RequestOptions): TemplateLibraryTodolists {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetTemplateLibraryTodolists",
            resourceType = "template_library_todolist",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/template_library/todolists.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<TemplateLibraryTodolists>(body)
        }
    }

    /**
     * Create an empty to-do list template
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createLibraryTodolist(body: CreateTemplateLibraryTodolistBody, requestOptions: RequestOptions): Todolist {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateTemplateLibraryTodolist",
            resourceType = "template_library_todolist",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/template_library/todolists.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Todolist>(body)
        }
    }

    /**
     * List all templates visible to the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(options: ListTemplatesOptions?, requestOptions: RequestOptions): ListResult<Template> {
        val info = OperationInfo(
            service = "Templates",
            operation = "ListTemplates",
            resourceType = "template",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/templates.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Template>>(body)
        }
    }

    /**
     * List all templates visible to the current user — one page.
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
    override suspend fun listPage(options: ListTemplatesPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Template> {
        val info = OperationInfo(
            service = "Templates",
            operation = "ListTemplates",
            resourceType = "template",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "status" to options?.status,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/templates.json", requestOptions, {
            httpGet("/templates.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Template>>(body)
        }
    }

    /**
     * Create a new template
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(body: CreateTemplateBody, requestOptions: RequestOptions): Template {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateTemplate",
            resourceType = "template",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/templates.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.anchorKind?.let { put("anchor_kind", kotlinx.serialization.json.JsonPrimitive(it.value)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Template>(body)
        }
    }

    /**
     * Get a single template by id
     * @param templateId The template ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(templateId: Long, requestOptions: RequestOptions): Template {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetTemplate",
            resourceType = "template",
            isMutation = false,
            projectId = null,
            resourceId = templateId,
        )
        return request(info, requestOptions, {
            httpGet("/templates/${templateId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Template>(body)
        }
    }

    /**
     * Update an existing template
     * @param templateId The template ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(templateId: Long, body: UpdateTemplateBody, requestOptions: RequestOptions): Template {
        val info = OperationInfo(
            service = "Templates",
            operation = "UpdateTemplate",
            resourceType = "template",
            isMutation = true,
            projectId = null,
            resourceId = templateId,
        )
        return request(info, requestOptions, {
            httpPut("/templates/${templateId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.anchorKind?.let { put("anchor_kind", kotlinx.serialization.json.JsonPrimitive(it.value)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Template>(body)
        }
    }

    /**
     * Delete a template (trash it)
     * @param templateId The template ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(templateId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Templates",
            operation = "DeleteTemplate",
            resourceType = "template",
            isMutation = true,
            projectId = null,
            resourceId = templateId,
        )
        request(info, requestOptions, {
            httpDelete("/templates/${templateId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Create a project from a template (asynchronous)
     * @param templateId The template ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createProject(templateId: Long, body: CreateProjectFromTemplateBody, requestOptions: RequestOptions): ProjectConstruction {
        val info = OperationInfo(
            service = "Templates",
            operation = "CreateProjectFromTemplate",
            resourceType = "project_from_template",
            isMutation = true,
            projectId = null,
            resourceId = templateId,
        )
        return request(info, requestOptions, {
            httpPost("/templates/${templateId}/project_constructions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("project", body.project)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectConstruction>(body)
        }
    }

    /**
     * Get the status of a project construction
     * @param templateId The template ID
     * @param constructionId The construction ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getConstruction(templateId: Long, constructionId: Long, requestOptions: RequestOptions): ProjectConstruction {
        val info = OperationInfo(
            service = "Templates",
            operation = "GetProjectConstruction",
            resourceType = "project_construction",
            isMutation = false,
            projectId = null,
            resourceId = constructionId,
        )
        return request(info, requestOptions, {
            httpGet("/templates/${templateId}/project_constructions/${constructionId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectConstruction>(body)
        }
    }
}
