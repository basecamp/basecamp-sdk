package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The People surface as an interface, for injecting a test double.
 *
 * Depend on [PeopleApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface PeopleApi {
    /**
     * List all account users who can be pinged
     * @param options Optional query parameters and pagination control
     */
    suspend fun listPingable(options: PaginationOptions? = null): ListResult<Person> =
        throw NotImplementedError("PeopleApi.listPingable is not faked: override it in your fake")

    /**
     * List all account users who can be pinged — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listPingable] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listPingablePage(continuation: String? = null): Page<Person> =
        throw NotImplementedError("PeopleApi.listPingablePage is not faked: override it in your fake")

    /**
     * Upload or replace the caller's own avatar.
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     */
    suspend fun updateMyAvatar(data: ByteArray, filename: String, contentType: String): Unit =
        throw NotImplementedError("PeopleApi.updateMyAvatar is not faked: override it in your fake")

    /**
     * Remove the caller's own avatar, leaving their initials.
     */
    suspend fun deleteMyAvatar(): Unit =
        throw NotImplementedError("PeopleApi.deleteMyAvatar is not faked: override it in your fake")

    /**
     * Get the current user's preferences
     */
    suspend fun myPreferences(): JsonElement =
        throw NotImplementedError("PeopleApi.myPreferences is not faked: override it in your fake")

    /**
     * Update the current user's preferences.
     * @param body Request body
     */
    suspend fun updateMyPreferences(body: UpdateMyPreferencesBody): JsonElement =
        throw NotImplementedError("PeopleApi.updateMyPreferences is not faked: override it in your fake")

    /**
     * Get the current authenticated user's profile
     */
    suspend fun me(): Person =
        throw NotImplementedError("PeopleApi.me is not faked: override it in your fake")

    /**
     * Update the current authenticated user's profile
     * @param body Request body
     */
    suspend fun updateMyProfile(body: UpdateMyProfileBody): Unit =
        throw NotImplementedError("PeopleApi.updateMyProfile is not faked: override it in your fake")

    /**
     * List all people visible to the current user
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(options: ListPeopleOptions): ListResult<Person> =
        throw NotImplementedError("PeopleApi.list is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListPeopleOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    suspend fun list(options: PaginationOptions? = null): ListResult<Person> =
        list(ListPeopleOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all people visible to the current user — one page.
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
    suspend fun listPage(options: ListPeoplePageOptions? = null, continuation: String? = null): Page<Person> =
        throw NotImplementedError("PeopleApi.listPage is not faked: override it in your fake")

    /**
     * Get a person by ID
     * @param personId The person ID
     */
    suspend fun get(personId: Long): Person =
        throw NotImplementedError("PeopleApi.get is not faked: override it in your fake")

    /**
     * Get the out of office status for a person
     * @param personId The person ID
     */
    suspend fun outOfOffice(personId: Long): JsonElement =
        throw NotImplementedError("PeopleApi.outOfOffice is not faked: override it in your fake")

    /**
     * Enable or replace out of office for a person.
     * @param personId The person ID
     * @param body Request body
     */
    suspend fun enableOutOfOffice(personId: Long, body: EnableOutOfOfficeBody): JsonElement =
        throw NotImplementedError("PeopleApi.enableOutOfOffice is not faked: override it in your fake")

    /**
     * Disable out of office for a person.
     * @param personId The person ID
     */
    suspend fun disableOutOfOffice(personId: Long): Unit =
        throw NotImplementedError("PeopleApi.disableOutOfOffice is not faked: override it in your fake")

    /**
     * Enable clients on a project so client users can be added to it
     * @param projectId The project ID
     */
    suspend fun enableProjectClients(projectId: Long): JsonElement =
        throw NotImplementedError("PeopleApi.enableProjectClients is not faked: override it in your fake")

    /**
     * Disable clients on a project
     * @param projectId The project ID
     */
    suspend fun disableProjectClients(projectId: Long): JsonElement =
        throw NotImplementedError("PeopleApi.disableProjectClients is not faked: override it in your fake")

    /**
     * List all active people on a project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun listForProject(projectId: Long, options: ListProjectPeopleOptions): ListResult<Person> =
        throw NotImplementedError("PeopleApi.listForProject is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListProjectPeopleOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForProject] needs an expected type to disambiguate.
     */
    suspend fun listForProject(projectId: Long, options: PaginationOptions? = null): ListResult<Person> =
        listForProject(projectId, ListProjectPeopleOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all active people on a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listForProject] walks every page instead.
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
     */
    suspend fun listForProjectPage(projectId: Long, options: ListProjectPeoplePageOptions? = null, continuation: String? = null): Page<Person> =
        throw NotImplementedError("PeopleApi.listForProjectPage is not faked: override it in your fake")

    /**
     * Update project client access (grant/revoke/create client users)
     * @param projectId The project ID
     * @param body Request body
     */
    suspend fun updateProjectClientAccess(projectId: Long, body: UpdateProjectClientAccessBody): JsonElement =
        throw NotImplementedError("PeopleApi.updateProjectClientAccess is not faked: override it in your fake")

    /**
     * Update project access (grant/revoke/create people)
     * @param projectId The project ID
     * @param body Request body
     */
    suspend fun updateProjectAccess(projectId: Long, body: UpdateProjectAccessBody): JsonElement =
        throw NotImplementedError("PeopleApi.updateProjectAccess is not faked: override it in your fake")

    /**
     * List people who can be assigned todos
     */
    suspend fun listAssignable(): List<Person> =
        throw NotImplementedError("PeopleApi.listAssignable is not faked: override it in your fake")
}

/**
 * Service for People operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class PeopleService(client: AccountClient) : BaseService(client), PeopleApi {

    /**
     * List all account users who can be pinged
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listPingable(options: PaginationOptions?): ListResult<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPingablePeople",
            resourceType = "pingable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options, {
            httpGet("/circles/people.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * List all account users who can be pinged — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listPingable] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listPingablePage(continuation: String?): Page<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPingablePeople",
            resourceType = "pingable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/circles/people.json", {
            httpGet("/circles/people.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Upload or replace the caller's own avatar.
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     */
    override suspend fun updateMyAvatar(data: ByteArray, filename: String, contentType: String): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyAvatar",
            resourceType = "my_avatar",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, {
            httpPutMultipart("/my/avatar.json", "avatar", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the caller's own avatar, leaving their initials.
     */
    override suspend fun deleteMyAvatar(): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "DeleteMyAvatar",
            resourceType = "my_avatar",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, {
            httpDelete("/my/avatar.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Get the current user's preferences
     */
    override suspend fun myPreferences(): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "GetMyPreferences",
            resourceType = "my_preference",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/my/preferences.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Update the current user's preferences.
     * @param body Request body
     */
    override suspend fun updateMyPreferences(body: UpdateMyPreferencesBody): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyPreferences",
            resourceType = "my_preference",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpPut("/my/preferences.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("person", body.person)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Get the current authenticated user's profile
     */
    override suspend fun me(): Person {
        val info = OperationInfo(
            service = "People",
            operation = "GetMyProfile",
            resourceType = "my_profile",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/my/profile.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Person>(body)
        }
    }

    /**
     * Update the current authenticated user's profile
     * @param body Request body
     */
    override suspend fun updateMyProfile(body: UpdateMyProfileBody): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyProfile",
            resourceType = "my_profile",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, {
            httpPut("/my/profile.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.emailAddress?.let { put("email_address", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.bio?.let { put("bio", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.location?.let { put("location", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.timeZoneName?.let { put("time_zone_name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.firstWeekDay?.let { put("first_week_day", it) }
                body.timeFormat?.let { put("time_format", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List all people visible to the current user
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(options: ListPeopleOptions): ListResult<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPeople",
            resourceType = "people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListPeopleOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [list] needs an expected type to disambiguate.
     */
    override suspend fun list(options: PaginationOptions?): ListResult<Person> =
        list(ListPeopleOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all people visible to the current user — one page.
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
    override suspend fun listPage(options: ListPeoplePageOptions?, continuation: String?): Page<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPeople",
            resourceType = "people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/people.json", {
            httpGet("/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Get a person by ID
     * @param personId The person ID
     */
    override suspend fun get(personId: Long): Person {
        val info = OperationInfo(
            service = "People",
            operation = "GetPerson",
            resourceType = "person",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        return request(info, {
            httpGet("/people/${personId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Person>(body)
        }
    }

    /**
     * Get the out of office status for a person
     * @param personId The person ID
     */
    override suspend fun outOfOffice(personId: Long): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "GetOutOfOffice",
            resourceType = "out_of_office",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        return request(info, {
            httpGet("/people/${personId}/out_of_office.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Enable or replace out of office for a person.
     * @param personId The person ID
     * @param body Request body
     */
    override suspend fun enableOutOfOffice(personId: Long, body: EnableOutOfOfficeBody): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "EnableOutOfOffice",
            resourceType = "out_of_office",
            isMutation = true,
            projectId = null,
            resourceId = personId,
        )
        return request(info, {
            httpPost("/people/${personId}/out_of_office.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("out_of_office", body.outOfOffice)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Disable out of office for a person.
     * @param personId The person ID
     */
    override suspend fun disableOutOfOffice(personId: Long): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "DisableOutOfOffice",
            resourceType = "out_of_office",
            isMutation = true,
            projectId = null,
            resourceId = personId,
        )
        request(info, {
            httpDelete("/people/${personId}/out_of_office.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Enable clients on a project so client users can be added to it
     * @param projectId The project ID
     */
    override suspend fun enableProjectClients(projectId: Long): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "EnableProjectClients",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpPost("/projects/${projectId}/client_enablement.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Disable clients on a project
     * @param projectId The project ID
     */
    override suspend fun disableProjectClients(projectId: Long): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "DisableProjectClients",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpDelete("/projects/${projectId}/client_enablement.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * List all active people on a project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listForProject(projectId: Long, options: ListProjectPeopleOptions): ListResult<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListProjectPeople",
            resourceType = "project_people",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), {
            httpGet("/projects/${projectId}/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListProjectPeopleOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listForProject] needs an expected type to disambiguate.
     */
    override suspend fun listForProject(projectId: Long, options: PaginationOptions?): ListResult<Person> =
        listForProject(projectId, ListProjectPeopleOptions(maxItems = options?.maxItems, page = options?.page))

    /**
     * List all active people on a project — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listForProject] walks every page instead.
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
     */
    override suspend fun listForProjectPage(projectId: Long, options: ListProjectPeoplePageOptions?, continuation: String?): Page<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListProjectPeople",
            resourceType = "project_people",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/projects/${projectId}/people.json", {
            httpGet("/projects/${projectId}/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Update project client access (grant/revoke/create client users)
     * @param projectId The project ID
     * @param body Request body
     */
    override suspend fun updateProjectClientAccess(projectId: Long, body: UpdateProjectClientAccessBody): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateProjectClientAccess",
            resourceType = "project_access",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpPut("/projects/${projectId}/people/client_users.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.grant?.let { put("grant", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.revoke?.let { put("revoke", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.create?.let { put("create", kotlinx.serialization.json.JsonArray(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * Update project access (grant/revoke/create people)
     * @param projectId The project ID
     * @param body Request body
     */
    override suspend fun updateProjectAccess(projectId: Long, body: UpdateProjectAccessBody): JsonElement {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateProjectAccess",
            resourceType = "project_access",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, {
            httpPut("/projects/${projectId}/people/users.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.grant?.let { put("grant", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.revoke?.let { put("revoke", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.create?.let { put("create", kotlinx.serialization.json.JsonArray(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }

    /**
     * List people who can be assigned todos
     */
    override suspend fun listAssignable(): List<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListAssignablePeople",
            resourceType = "assignable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/reports/todos/assigned.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }
}
