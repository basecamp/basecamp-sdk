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
     * List the people, and optionally the groups, who can be mentioned or assigned work on a project: the list behind Basecamp's mention and assignee pickers.
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listProjectAutocompletables(projectId: Long, options: ListProjectAutocompletablesOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): List<PingAutocompletable> =
        throw NotImplementedError("PeopleApi.listProjectAutocompletables is not faked: override it in your fake")

    /**
     * List all account users who can be pinged
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listPingable(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPingablePage(continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Person> =
        throw NotImplementedError("PeopleApi.listPingablePage is not faked: override it in your fake")

    /**
     * Upload or replace the caller's own avatar.
     * @param data Raw bytes of the file to upload
     * @param filename Display name for the uploaded file
     * @param contentType MIME type of the file (e.g., "image/png")
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateMyAvatar(data: ByteArray, filename: String, contentType: String, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("PeopleApi.updateMyAvatar is not faked: override it in your fake")

    /**
     * Remove the caller's own avatar, leaving their initials.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun deleteMyAvatar(requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("PeopleApi.deleteMyAvatar is not faked: override it in your fake")

    /**
     * Get the current user's preferences
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun myPreferences(requestOptions: RequestOptions = RequestOptions.Default): Preferences =
        throw NotImplementedError("PeopleApi.myPreferences is not faked: override it in your fake")

    /**
     * Update the current user's preferences.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateMyPreferences(body: UpdateMyPreferencesBody, requestOptions: RequestOptions = RequestOptions.Default): Preferences =
        throw NotImplementedError("PeopleApi.updateMyPreferences is not faked: override it in your fake")

    /**
     * Get the current authenticated user's profile
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun me(requestOptions: RequestOptions = RequestOptions.Default): Person =
        throw NotImplementedError("PeopleApi.me is not faked: override it in your fake")

    /**
     * Update the current authenticated user's profile
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateMyProfile(body: UpdateMyProfileBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("PeopleApi.updateMyProfile is not faked: override it in your fake")

    /**
     * List all people visible to the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(options: ListPeopleOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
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
    suspend fun list(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
        list(ListPeopleOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listPage(options: ListPeoplePageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Person> =
        throw NotImplementedError("PeopleApi.listPage is not faked: override it in your fake")

    /**
     * Get a person by ID
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(personId: Long, requestOptions: RequestOptions = RequestOptions.Default): Person =
        throw NotImplementedError("PeopleApi.get is not faked: override it in your fake")

    /**
     * Get the out of office status for a person
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun outOfOffice(personId: Long, requestOptions: RequestOptions = RequestOptions.Default): OutOfOffice =
        throw NotImplementedError("PeopleApi.outOfOffice is not faked: override it in your fake")

    /**
     * Enable or replace out of office for a person.
     * @param personId The person ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun enableOutOfOffice(personId: Long, body: EnableOutOfOfficeBody, requestOptions: RequestOptions = RequestOptions.Default): OutOfOffice =
        throw NotImplementedError("PeopleApi.enableOutOfOffice is not faked: override it in your fake")

    /**
     * Disable out of office for a person.
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun disableOutOfOffice(personId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("PeopleApi.disableOutOfOffice is not faked: override it in your fake")

    /**
     * Enable clients on a project so client users can be added to it
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun enableProjectClients(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): ProjectClientEnablement =
        throw NotImplementedError("PeopleApi.enableProjectClients is not faked: override it in your fake")

    /**
     * Disable clients on a project
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun disableProjectClients(projectId: Long, requestOptions: RequestOptions = RequestOptions.Default): ProjectClientEnablement =
        throw NotImplementedError("PeopleApi.disableProjectClients is not faked: override it in your fake")

    /**
     * List all active people on a project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listForProject(projectId: Long, options: ListProjectPeopleOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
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
    suspend fun listForProject(projectId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
        listForProject(projectId, ListProjectPeopleOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listForProjectPage(projectId: Long, options: ListProjectPeoplePageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Person> =
        throw NotImplementedError("PeopleApi.listForProjectPage is not faked: override it in your fake")

    /**
     * Update project client access (grant/revoke/create client users)
     * @param projectId The project ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateProjectClientAccess(projectId: Long, body: UpdateProjectClientAccessBody, requestOptions: RequestOptions = RequestOptions.Default): ProjectAccessResult =
        throw NotImplementedError("PeopleApi.updateProjectClientAccess is not faked: override it in your fake")

    /**
     * Update project access (grant/revoke/create people)
     * @param projectId The project ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateProjectAccess(projectId: Long, body: UpdateProjectAccessBody, requestOptions: RequestOptions = RequestOptions.Default): ProjectAccessResult =
        throw NotImplementedError("PeopleApi.updateProjectAccess is not faked: override it in your fake")

    /**
     * List people who can be assigned todos
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listAssignable(requestOptions: RequestOptions = RequestOptions.Default): List<Person> =
        throw NotImplementedError("PeopleApi.listAssignable is not faked: override it in your fake")
}

/**
 * Service for People operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class PeopleService(client: AccountClient) : BaseService(client), PeopleApi {

    /**
     * List the people, and optionally the groups, who can be mentioned or assigned work on a project: the list behind Basecamp's mention and assignee pickers.
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listProjectAutocompletables(projectId: Long, options: ListProjectAutocompletablesOptions?, requestOptions: RequestOptions): List<PingAutocompletable> {
        val info = OperationInfo(
            service = "People",
            operation = "ListProjectAutocompletables",
            resourceType = "project_autocompletable",
            isMutation = false,
            projectId = projectId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "people_scope" to options?.peopleScope,
            "include_groups" to options?.includeGroups,
            "exclude_agents" to options?.excludeAgents,
            "mentionable" to options?.mentionable,
        )
        return request(info, requestOptions, {
            httpGet("/autocompletables/buckets/${projectId}/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<PingAutocompletable>>(body)
        }
    }

    /**
     * List all account users who can be pinged
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listPingable(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPingablePeople",
            resourceType = "pingable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPaginated(info, options?.let { PaginationOptions(maxItems = it.maxItems) }, requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPingablePage(continuation: String?, requestOptions: RequestOptions): Page<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListPingablePeople",
            resourceType = "pingable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return requestPage(info, continuation, "/circles/people.json", requestOptions, {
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
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateMyAvatar(data: ByteArray, filename: String, contentType: String, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyAvatar",
            resourceType = "my_avatar",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPutMultipart("/my/avatar.json", "avatar", data, filename, contentType, operationName = info.operation)
        }) { Unit }
    }

    /**
     * Remove the caller's own avatar, leaving their initials.
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun deleteMyAvatar(requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "DeleteMyAvatar",
            resourceType = "my_avatar",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpDelete("/my/avatar.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Get the current user's preferences
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun myPreferences(requestOptions: RequestOptions): Preferences {
        val info = OperationInfo(
            service = "People",
            operation = "GetMyPreferences",
            resourceType = "my_preference",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/preferences.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Preferences>(body)
        }
    }

    /**
     * Update the current user's preferences.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateMyPreferences(body: UpdateMyPreferencesBody, requestOptions: RequestOptions): Preferences {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyPreferences",
            resourceType = "my_preference",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/my/preferences.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("person", body.person)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Preferences>(body)
        }
    }

    /**
     * Get the current authenticated user's profile
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun me(requestOptions: RequestOptions): Person {
        val info = OperationInfo(
            service = "People",
            operation = "GetMyProfile",
            resourceType = "my_profile",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/my/profile.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Person>(body)
        }
    }

    /**
     * Update the current authenticated user's profile
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateMyProfile(body: UpdateMyProfileBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateMyProfile",
            resourceType = "my_profile",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        request(info, requestOptions, {
            httpPut("/my/profile.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.emailAddress?.let { put("email_address", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.bio?.let { put("bio", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.location?.let { put("location", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.timeZoneName?.let { put("time_zone_name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.firstWeekDay?.let { put("first_week_day", kotlinx.serialization.json.JsonPrimitive(it.value)) }
                body.timeFormat?.let { put("time_format", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * List all people visible to the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(options: ListPeopleOptions, requestOptions: RequestOptions): ListResult<Person> {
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
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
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
    override suspend fun list(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Person> =
        list(ListPeopleOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listPage(options: ListPeoplePageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Person> {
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
        return requestPage(info, continuation, "/people.json", requestOptions, {
            httpGet("/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Get a person by ID
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(personId: Long, requestOptions: RequestOptions): Person {
        val info = OperationInfo(
            service = "People",
            operation = "GetPerson",
            resourceType = "person",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        return request(info, requestOptions, {
            httpGet("/people/${personId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Person>(body)
        }
    }

    /**
     * Get the out of office status for a person
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun outOfOffice(personId: Long, requestOptions: RequestOptions): OutOfOffice {
        val info = OperationInfo(
            service = "People",
            operation = "GetOutOfOffice",
            resourceType = "out_of_office",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        return request(info, requestOptions, {
            httpGet("/people/${personId}/out_of_office.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<OutOfOffice>(body)
        }
    }

    /**
     * Enable or replace out of office for a person.
     * @param personId The person ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun enableOutOfOffice(personId: Long, body: EnableOutOfOfficeBody, requestOptions: RequestOptions): OutOfOffice {
        val info = OperationInfo(
            service = "People",
            operation = "EnableOutOfOffice",
            resourceType = "out_of_office",
            isMutation = true,
            projectId = null,
            resourceId = personId,
        )
        return request(info, requestOptions, {
            httpPost("/people/${personId}/out_of_office.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("out_of_office", body.outOfOffice)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<OutOfOffice>(body)
        }
    }

    /**
     * Disable out of office for a person.
     * @param personId The person ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun disableOutOfOffice(personId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "People",
            operation = "DisableOutOfOffice",
            resourceType = "out_of_office",
            isMutation = true,
            projectId = null,
            resourceId = personId,
        )
        request(info, requestOptions, {
            httpDelete("/people/${personId}/out_of_office.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Enable clients on a project so client users can be added to it
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun enableProjectClients(projectId: Long, requestOptions: RequestOptions): ProjectClientEnablement {
        val info = OperationInfo(
            service = "People",
            operation = "EnableProjectClients",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/projects/${projectId}/client_enablement.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectClientEnablement>(body)
        }
    }

    /**
     * Disable clients on a project
     * @param projectId The project ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun disableProjectClients(projectId: Long, requestOptions: RequestOptions): ProjectClientEnablement {
        val info = OperationInfo(
            service = "People",
            operation = "DisableProjectClients",
            resourceType = "project",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpDelete("/projects/${projectId}/client_enablement.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectClientEnablement>(body)
        }
    }

    /**
     * List all active people on a project
     * @param projectId The project ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listForProject(projectId: Long, options: ListProjectPeopleOptions, requestOptions: RequestOptions): ListResult<Person> {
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
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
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
    override suspend fun listForProject(projectId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Person> =
        listForProject(projectId, ListProjectPeopleOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listForProjectPage(projectId: Long, options: ListProjectPeoplePageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Person> {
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
        return requestPage(info, continuation, "/projects/${projectId}/people.json", requestOptions, {
            httpGet("/projects/${projectId}/people.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Update project client access (grant/revoke/create client users)
     * @param projectId The project ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateProjectClientAccess(projectId: Long, body: UpdateProjectClientAccessBody, requestOptions: RequestOptions): ProjectAccessResult {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateProjectClientAccess",
            resourceType = "project_access",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/projects/${projectId}/people/client_users.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.grant?.let { put("grant", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.revoke?.let { put("revoke", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.create?.let { put("create", kotlinx.serialization.json.JsonArray(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectAccessResult>(body)
        }
    }

    /**
     * Update project access (grant/revoke/create people)
     * @param projectId The project ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateProjectAccess(projectId: Long, body: UpdateProjectAccessBody, requestOptions: RequestOptions): ProjectAccessResult {
        val info = OperationInfo(
            service = "People",
            operation = "UpdateProjectAccess",
            resourceType = "project_access",
            isMutation = true,
            projectId = projectId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPut("/projects/${projectId}/people/users.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.grant?.let { put("grant", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.revoke?.let { put("revoke", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.create?.let { put("create", kotlinx.serialization.json.JsonArray(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<ProjectAccessResult>(body)
        }
    }

    /**
     * List people who can be assigned todos
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listAssignable(requestOptions: RequestOptions): List<Person> {
        val info = OperationInfo(
            service = "People",
            operation = "ListAssignablePeople",
            resourceType = "assignable_people",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/reports/todos/assigned.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }
}
