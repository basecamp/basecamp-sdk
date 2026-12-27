// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct ListPeopleOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPagePeopleOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListPingablePeopleOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListProjectAutocompletablesPeopleOptions: Sendable {
    /// `users` for everyone, clients included, or `team_users` to leave out clients. Omitted or unrecognized, `users`.
    public var peopleScope: String?
    /// Follow the people with the account's groups that have someone among them.
    public var includeGroups: Bool?
    /// Leave out agents.
    public var excludeAgents: Bool?
    /// Picking people to mention: a project template, where mentions aren't allowed, answers an empty list.
    public var mentionable: Bool?

    public init(
        peopleScope: String? = nil,
        includeGroups: Bool? = nil,
        excludeAgents: Bool? = nil,
        mentionable: Bool? = nil
    ) {
        self.peopleScope = peopleScope
        self.includeGroups = includeGroups
        self.excludeAgents = excludeAgents
        self.mentionable = mentionable
    }
}

public struct ListForProjectPeopleOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListForProjectPagePeopleOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `PeopleService` surface as a protocol, for injecting a test double.
///
/// Depend on `any PeopleServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.people` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol PeopleServiceProtocol: Sendable {
    func deleteMyAvatar(requestOptions: RequestOptions) async throws
    func disableOutOfOffice(personId: Int, requestOptions: RequestOptions) async throws
    func disableProjectClients(projectId: Int, requestOptions: RequestOptions) async throws -> ProjectClientEnablement
    func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest, requestOptions: RequestOptions) async throws -> OutOfOffice
    func enableProjectClients(projectId: Int, requestOptions: RequestOptions) async throws -> ProjectClientEnablement
    func myPreferences(requestOptions: RequestOptions) async throws -> Preferences
    func me(requestOptions: RequestOptions) async throws -> Person
    func outOfOffice(personId: Int, requestOptions: RequestOptions) async throws -> OutOfOffice
    func get(personId: Int, requestOptions: RequestOptions) async throws -> Person
    func listAssignable(requestOptions: RequestOptions) async throws -> [Person]
    func list(options: ListPeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person>
    func listPage(options: ListPagePeopleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person>
    func listPingable(options: ListPingablePeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person>
    func listPingablePage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person>
    func listProjectAutocompletables(projectId: Int, options: ListProjectAutocompletablesPeopleOptions?, requestOptions: RequestOptions) async throws -> [PingAutocompletable]
    func listForProject(projectId: Int, options: ListForProjectPeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person>
    func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person>
    func updateMyAvatar(data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws
    func updateMyPreferences(req: UpdateMyPreferencesRequest, requestOptions: RequestOptions) async throws -> Preferences
    func updateMyProfile(req: UpdateMyProfileRequest, requestOptions: RequestOptions) async throws
    func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest, requestOptions: RequestOptions) async throws -> ProjectAccessResult
    func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest, requestOptions: RequestOptions) async throws -> ProjectAccessResult
}

extension PeopleServiceProtocol {
    @_alwaysEmitIntoClient public func deleteMyAvatar() async throws {
        try await deleteMyAvatar(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func disableOutOfOffice(personId: Int) async throws {
        try await disableOutOfOffice(personId: personId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func disableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        return try await disableProjectClients(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest) async throws -> OutOfOffice {
        return try await enableOutOfOffice(personId: personId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func enableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        return try await enableProjectClients(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func myPreferences() async throws -> Preferences {
        return try await myPreferences(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func me() async throws -> Person {
        return try await me(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func outOfOffice(personId: Int) async throws -> OutOfOffice {
        return try await outOfOffice(personId: personId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(personId: Int) async throws -> Person {
        return try await get(personId: personId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAssignable() async throws -> [Person] {
        return try await listAssignable(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list() async throws -> ListResult<Person> {
        return try await list(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(options: ListPeopleOptions?) async throws -> ListResult<Person> {
        return try await list(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(requestOptions: RequestOptions) async throws -> ListResult<Person> {
        return try await list(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage() async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPagePeopleOptions?) async throws -> Page<Person> {
        return try await listPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?) async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPagePeopleOptions?, continuation: String?) async throws -> Page<Person> {
        return try await listPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPagePeopleOptions?, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPingable() async throws -> ListResult<Person> {
        return try await listPingable(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingable(options: ListPingablePeopleOptions?) async throws -> ListResult<Person> {
        return try await listPingable(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingable(requestOptions: RequestOptions) async throws -> ListResult<Person> {
        return try await listPingable(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPingablePage() async throws -> Page<Person> {
        return try await listPingablePage(continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingablePage(continuation: String?) async throws -> Page<Person> {
        return try await listPingablePage(continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPingablePage(requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listPingablePage(continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listProjectAutocompletables(projectId: Int) async throws -> [PingAutocompletable] {
        return try await listProjectAutocompletables(projectId: projectId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectAutocompletables(projectId: Int, options: ListProjectAutocompletablesPeopleOptions?) async throws -> [PingAutocompletable] {
        return try await listProjectAutocompletables(projectId: projectId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectAutocompletables(projectId: Int, requestOptions: RequestOptions) async throws -> [PingAutocompletable] {
        return try await listProjectAutocompletables(projectId: projectId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForProject(projectId: Int) async throws -> ListResult<Person> {
        return try await listForProject(projectId: projectId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProject(projectId: Int, options: ListForProjectPeopleOptions?) async throws -> ListResult<Person> {
        return try await listForProject(projectId: projectId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProject(projectId: Int, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        return try await listForProject(projectId: projectId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, continuation: String?) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, continuation: String?) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func updateMyAvatar(data: Data, filename: String, contentType: String) async throws {
        try await updateMyAvatar(data: data, filename: filename, contentType: contentType, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateMyPreferences(req: UpdateMyPreferencesRequest) async throws -> Preferences {
        return try await updateMyPreferences(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateMyProfile(req: UpdateMyProfileRequest) async throws {
        try await updateMyProfile(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest) async throws -> ProjectAccessResult {
        return try await updateProjectAccess(projectId: projectId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest) async throws -> ProjectAccessResult {
        return try await updateProjectClientAccess(projectId: projectId, req: req, requestOptions: .init())
    }
}

extension PeopleServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func deleteMyAvatar(requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "PeopleService", method: "deleteMyAvatar", requirement: "deleteMyAvatar(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func disableOutOfOffice(personId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "PeopleService", method: "disableOutOfOffice", requirement: "disableOutOfOffice(personId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func disableProjectClients(projectId: Int, requestOptions: RequestOptions) async throws -> ProjectClientEnablement {
        throw NotFakedError(service: "PeopleService", method: "disableProjectClients", requirement: "disableProjectClients(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest, requestOptions: RequestOptions) async throws -> OutOfOffice {
        throw NotFakedError(service: "PeopleService", method: "enableOutOfOffice", requirement: "enableOutOfOffice(personId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func enableProjectClients(projectId: Int, requestOptions: RequestOptions) async throws -> ProjectClientEnablement {
        throw NotFakedError(service: "PeopleService", method: "enableProjectClients", requirement: "enableProjectClients(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func myPreferences(requestOptions: RequestOptions) async throws -> Preferences {
        throw NotFakedError(service: "PeopleService", method: "myPreferences", requirement: "myPreferences(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func me(requestOptions: RequestOptions) async throws -> Person {
        throw NotFakedError(service: "PeopleService", method: "me", requirement: "me(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func outOfOffice(personId: Int, requestOptions: RequestOptions) async throws -> OutOfOffice {
        throw NotFakedError(service: "PeopleService", method: "outOfOffice", requirement: "outOfOffice(personId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(personId: Int, requestOptions: RequestOptions) async throws -> Person {
        throw NotFakedError(service: "PeopleService", method: "get", requirement: "get(personId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listAssignable(requestOptions: RequestOptions) async throws -> [Person] {
        throw NotFakedError(service: "PeopleService", method: "listAssignable", requirement: "listAssignable(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(options: ListPeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "list", requirement: "list(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPagePeopleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPage", requirement: "listPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPingable(options: ListPingablePeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPingable", requirement: "listPingable(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPingablePage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPingablePage", requirement: "listPingablePage(continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listProjectAutocompletables(projectId: Int, options: ListProjectAutocompletablesPeopleOptions?, requestOptions: RequestOptions) async throws -> [PingAutocompletable] {
        throw NotFakedError(service: "PeopleService", method: "listProjectAutocompletables", requirement: "listProjectAutocompletables(projectId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForProject(projectId: Int, options: ListForProjectPeopleOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "listForProject", requirement: "listForProject(projectId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listForProjectPage", requirement: "listForProjectPage(projectId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateMyAvatar(data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "PeopleService", method: "updateMyAvatar", requirement: "updateMyAvatar(data:filename:contentType:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateMyPreferences(req: UpdateMyPreferencesRequest, requestOptions: RequestOptions) async throws -> Preferences {
        throw NotFakedError(service: "PeopleService", method: "updateMyPreferences", requirement: "updateMyPreferences(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateMyProfile(req: UpdateMyProfileRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "PeopleService", method: "updateMyProfile", requirement: "updateMyProfile(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest, requestOptions: RequestOptions) async throws -> ProjectAccessResult {
        throw NotFakedError(service: "PeopleService", method: "updateProjectAccess", requirement: "updateProjectAccess(projectId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest, requestOptions: RequestOptions) async throws -> ProjectAccessResult {
        throw NotFakedError(service: "PeopleService", method: "updateProjectClientAccess", requirement: "updateProjectClientAccess(projectId:req:requestOptions:)")
    }
}

public final class PeopleService: BaseService, @unchecked Sendable {
    /// Remove the caller's own avatar, leaving their initials (returns 204 No Content).
    public func deleteMyAvatar(requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DeleteMyAvatar", resourceType: "my_avatar", isMutation: true),
            method: "DELETE",
            path: "/my/avatar.json",
            retryConfig: Metadata.retryConfig(for: "DeleteMyAvatar"),
            requestOptions: requestOptions
        )
    }

    /// Disable out of office for a person.
    public func disableOutOfOffice(personId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DisableOutOfOffice", resourceType: "out_of_office", isMutation: true, resourceId: personId),
            method: "DELETE",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "DisableOutOfOffice"),
            requestOptions: requestOptions
        )
    }

    /// Disable clients on a project
    public func disableProjectClients(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "DisableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "DisableProjectClients"),
            requestOptions: requestOptions
        )
    }

    /// Enable or replace out of office for a person.
    public func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest, requestOptions: RequestOptions = .init()) async throws -> OutOfOffice {
        return try await request(
            OperationInfo(service: "People", operation: "EnableOutOfOffice", resourceType: "out_of_office", isMutation: true, resourceId: personId),
            method: "POST",
            path: "/people/\(personId)/out_of_office.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "EnableOutOfOffice"),
            requestOptions: requestOptions
        )
    }

    /// Enable clients on a project so client users can be added to it
    public func enableProjectClients(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "EnableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "EnableProjectClients"),
            requestOptions: requestOptions
        )
    }

    /// Get the current user's preferences
    public func myPreferences(requestOptions: RequestOptions = .init()) async throws -> Preferences {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyPreferences", resourceType: "my_preference", isMutation: false),
            method: "GET",
            path: "/my/preferences.json",
            retryConfig: Metadata.retryConfig(for: "GetMyPreferences"),
            requestOptions: requestOptions
        )
    }

    /// Get the current authenticated user's profile
    public func me(requestOptions: RequestOptions = .init()) async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyProfile", resourceType: "my_profile", isMutation: false),
            method: "GET",
            path: "/my/profile.json",
            retryConfig: Metadata.retryConfig(for: "GetMyProfile"),
            requestOptions: requestOptions
        )
    }

    /// Get the out of office status for a person
    public func outOfOffice(personId: Int, requestOptions: RequestOptions = .init()) async throws -> OutOfOffice {
        return try await request(
            OperationInfo(service: "People", operation: "GetOutOfOffice", resourceType: "out_of_office", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "GetOutOfOffice"),
            requestOptions: requestOptions
        )
    }

    /// Get a person by ID
    public func get(personId: Int, requestOptions: RequestOptions = .init()) async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetPerson", resourceType: "person", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId).json",
            retryConfig: Metadata.retryConfig(for: "GetPerson"),
            requestOptions: requestOptions
        )
    }

    /// List people who can be assigned todos
    public func listAssignable(requestOptions: RequestOptions = .init()) async throws -> [Person] {
        return try await request(
            OperationInfo(service: "People", operation: "ListAssignablePeople", resourceType: "assignable_people", isMutation: false),
            method: "GET",
            path: "/reports/todos/assigned.json",
            retryConfig: Metadata.retryConfig(for: "ListAssignablePeople"),
            requestOptions: requestOptions
        )
    }

    /// List all people visible to the current user
    public func list(options: ListPeopleOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListPeople", resourceType: "people", isMutation: false),
            path: "/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListPeople"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(options: ListPagePeopleOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListPeople", resourceType: "people", isMutation: false),
            path: "/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListPeople"),
            requestOptions: requestOptions
        )
    }

    /// List all account users who can be pinged
    public func listPingable(options: ListPingablePeopleOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Person> {
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListPingablePeople", resourceType: "pingable_people", isMutation: false),
            path: "/circles/people.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListPingablePeople"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listPingable` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPingablePage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Person> {
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListPingablePeople", resourceType: "pingable_people", isMutation: false),
            path: "/circles/people.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListPingablePeople"),
            requestOptions: requestOptions
        )
    }

    /// List the people, and optionally the groups, who can be mentioned or assigned work on a project: the list behind Basecamp's mention and assignee pickers.
    public func listProjectAutocompletables(projectId: Int, options: ListProjectAutocompletablesPeopleOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [PingAutocompletable] {
        var queryItems: [URLQueryItem] = []
        if let peopleScope = options?.peopleScope {
            queryItems.append(URLQueryItem(name: "people_scope", value: peopleScope))
        }
        if let includeGroups = options?.includeGroups {
            queryItems.append(URLQueryItem(name: "include_groups", value: String(includeGroups)))
        }
        if let excludeAgents = options?.excludeAgents {
            queryItems.append(URLQueryItem(name: "exclude_agents", value: String(excludeAgents)))
        }
        if let mentionable = options?.mentionable {
            queryItems.append(URLQueryItem(name: "mentionable", value: String(mentionable)))
        }
        return try await request(
            OperationInfo(service: "People", operation: "ListProjectAutocompletables", resourceType: "project_autocompletable", isMutation: false, projectId: projectId),
            method: "GET",
            path: "/autocompletables/buckets/\(projectId)/people.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "ListProjectAutocompletables"),
            requestOptions: requestOptions
        )
    }

    /// List all active people on a project
    public func listForProject(projectId: Int, options: ListForProjectPeopleOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListProjectPeople", resourceType: "project_people", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListProjectPeople"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listForProject` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListProjectPeople", resourceType: "project_people", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListProjectPeople"),
            requestOptions: requestOptions
        )
    }

    /// Upload or replace the caller's own avatar (returns 204 No Content).
    public func updateMyAvatar(data: Data, filename: String, contentType: String, requestOptions: RequestOptions = .init()) async throws {
        let boundary = UUID().uuidString
        let multipartContentType = "multipart/form-data; boundary=\(boundary)"
        // Sanitize user-provided values to prevent CRLF injection / quote breakout
        let safeFilename = filename.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let safeContentType = contentType.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data()
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"avatar\"; filename=\"\(safeFilename)\"\r\n".utf8)
        body.append(contentsOf: "Content-Type: \(safeContentType)\r\n\r\n".utf8)
        body.append(data)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        let multipartBody = body
        try await requestVoid(
            OperationInfo(service: "People", operation: "UpdateMyAvatar", resourceType: "my_avatar", isMutation: true),
            method: "PUT",
            path: "/my/avatar.json",
            body: multipartBody,
            contentType: multipartContentType,
            retryConfig: Metadata.retryConfig(for: "UpdateMyAvatar"),
            requestOptions: requestOptions
        )
    }

    /// Update the current user's preferences.
    public func updateMyPreferences(req: UpdateMyPreferencesRequest, requestOptions: RequestOptions = .init()) async throws -> Preferences {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateMyPreferences", resourceType: "my_preference", isMutation: true),
            method: "PUT",
            path: "/my/preferences.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyPreferences"),
            requestOptions: requestOptions
        )
    }

    /// Update the current authenticated user's profile (returns 204 No Content)
    public func updateMyProfile(req: UpdateMyProfileRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "UpdateMyProfile", resourceType: "my_profile", isMutation: true),
            method: "PUT",
            path: "/my/profile.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyProfile"),
            requestOptions: requestOptions
        )
    }

    /// Update project access (grant/revoke/create people)
    public func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest, requestOptions: RequestOptions = .init()) async throws -> ProjectAccessResult {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateProjectAccess", resourceType: "project_access", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/people/users.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectAccess"),
            requestOptions: requestOptions
        )
    }

    /// Update project client access (grant/revoke/create client users)
    public func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest, requestOptions: RequestOptions = .init()) async throws -> ProjectAccessResult {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateProjectClientAccess", resourceType: "project_access", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/people/client_users.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectClientAccess"),
            requestOptions: requestOptions
        )
    }
}

extension PeopleService: PeopleServiceProtocol {}
