// @generated from OpenAPI spec — do not edit directly
import Foundation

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
    func deleteMyAvatar() async throws
    func disableOutOfOffice(personId: Int) async throws
    func disableProjectClients(projectId: Int) async throws -> ProjectClientEnablement
    func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest) async throws -> OutOfOffice
    func enableProjectClients(projectId: Int) async throws -> ProjectClientEnablement
    func myPreferences() async throws -> Preferences
    func me() async throws -> Person
    func outOfOffice(personId: Int) async throws -> OutOfOffice
    func get(personId: Int) async throws -> Person
    func listAssignable() async throws -> [Person]
    func list(options: ListPeopleOptions?) async throws -> ListResult<Person>
    func listPage(options: ListPagePeopleOptions?, continuation: String?) async throws -> Page<Person>
    func listPingable(options: ListPingablePeopleOptions?) async throws -> ListResult<Person>
    func listPingablePage(continuation: String?) async throws -> Page<Person>
    func listForProject(projectId: Int, options: ListForProjectPeopleOptions?) async throws -> ListResult<Person>
    func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, continuation: String?) async throws -> Page<Person>
    func updateMyAvatar(data: Data, filename: String, contentType: String) async throws
    func updateMyPreferences(req: UpdateMyPreferencesRequest) async throws -> Preferences
    func updateMyProfile(req: UpdateMyProfileRequest) async throws
    func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest) async throws -> ProjectAccessResult
    func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest) async throws -> ProjectAccessResult
}

extension PeopleServiceProtocol {
    public func list() async throws -> ListResult<Person> {
        return try await list(options: nil)
    }
    public func listPage() async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: nil)
    }
    public func listPage(options: ListPagePeopleOptions?) async throws -> Page<Person> {
        return try await listPage(options: options, continuation: nil)
    }
    public func listPage(continuation: String?) async throws -> Page<Person> {
        return try await listPage(options: nil, continuation: continuation)
    }
    public func listPingable() async throws -> ListResult<Person> {
        return try await listPingable(options: nil)
    }
    public func listPingablePage() async throws -> Page<Person> {
        return try await listPingablePage(continuation: nil)
    }
    public func listForProject(projectId: Int) async throws -> ListResult<Person> {
        return try await listForProject(projectId: projectId, options: nil)
    }
    public func listForProjectPage(projectId: Int) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: nil)
    }
    public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: options, continuation: nil)
    }
    public func listForProjectPage(projectId: Int, continuation: String?) async throws -> Page<Person> {
        return try await listForProjectPage(projectId: projectId, options: nil, continuation: continuation)
    }
}

extension PeopleServiceProtocol where Self: BasecampFake {
    public func deleteMyAvatar() async throws {
        throw NotFakedError(service: "PeopleService", method: "deleteMyAvatar")
    }
    public func disableOutOfOffice(personId: Int) async throws {
        throw NotFakedError(service: "PeopleService", method: "disableOutOfOffice")
    }
    public func disableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        throw NotFakedError(service: "PeopleService", method: "disableProjectClients")
    }
    public func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest) async throws -> OutOfOffice {
        throw NotFakedError(service: "PeopleService", method: "enableOutOfOffice")
    }
    public func enableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        throw NotFakedError(service: "PeopleService", method: "enableProjectClients")
    }
    public func myPreferences() async throws -> Preferences {
        throw NotFakedError(service: "PeopleService", method: "myPreferences")
    }
    public func me() async throws -> Person {
        throw NotFakedError(service: "PeopleService", method: "me")
    }
    public func outOfOffice(personId: Int) async throws -> OutOfOffice {
        throw NotFakedError(service: "PeopleService", method: "outOfOffice")
    }
    public func get(personId: Int) async throws -> Person {
        throw NotFakedError(service: "PeopleService", method: "get")
    }
    public func listAssignable() async throws -> [Person] {
        throw NotFakedError(service: "PeopleService", method: "listAssignable")
    }
    public func list(options: ListPeopleOptions?) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "list")
    }
    public func listPage(options: ListPagePeopleOptions?, continuation: String?) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPage")
    }
    public func listPingable(options: ListPingablePeopleOptions?) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPingable")
    }
    public func listPingablePage(continuation: String?) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listPingablePage")
    }
    public func listForProject(projectId: Int, options: ListForProjectPeopleOptions?) async throws -> ListResult<Person> {
        throw NotFakedError(service: "PeopleService", method: "listForProject")
    }
    public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions?, continuation: String?) async throws -> Page<Person> {
        throw NotFakedError(service: "PeopleService", method: "listForProjectPage")
    }
    public func updateMyAvatar(data: Data, filename: String, contentType: String) async throws {
        throw NotFakedError(service: "PeopleService", method: "updateMyAvatar")
    }
    public func updateMyPreferences(req: UpdateMyPreferencesRequest) async throws -> Preferences {
        throw NotFakedError(service: "PeopleService", method: "updateMyPreferences")
    }
    public func updateMyProfile(req: UpdateMyProfileRequest) async throws {
        throw NotFakedError(service: "PeopleService", method: "updateMyProfile")
    }
    public func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest) async throws -> ProjectAccessResult {
        throw NotFakedError(service: "PeopleService", method: "updateProjectAccess")
    }
    public func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest) async throws -> ProjectAccessResult {
        throw NotFakedError(service: "PeopleService", method: "updateProjectClientAccess")
    }
}

public final class PeopleService: BaseService, @unchecked Sendable {
    public func deleteMyAvatar() async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DeleteMyAvatar", resourceType: "my_avatar", isMutation: true),
            method: "DELETE",
            path: "/my/avatar.json",
            retryConfig: Metadata.retryConfig(for: "DeleteMyAvatar")
        )
    }

    public func disableOutOfOffice(personId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DisableOutOfOffice", resourceType: "out_of_office", isMutation: true, resourceId: personId),
            method: "DELETE",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "DisableOutOfOffice")
        )
    }

    public func disableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "DisableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "DisableProjectClients")
        )
    }

    public func enableOutOfOffice(personId: Int, req: EnableOutOfOfficeRequest) async throws -> OutOfOffice {
        return try await request(
            OperationInfo(service: "People", operation: "EnableOutOfOffice", resourceType: "out_of_office", isMutation: true, resourceId: personId),
            method: "POST",
            path: "/people/\(personId)/out_of_office.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "EnableOutOfOffice")
        )
    }

    public func enableProjectClients(projectId: Int) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "EnableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "EnableProjectClients")
        )
    }

    public func myPreferences() async throws -> Preferences {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyPreferences", resourceType: "my_preference", isMutation: false),
            method: "GET",
            path: "/my/preferences.json",
            retryConfig: Metadata.retryConfig(for: "GetMyPreferences")
        )
    }

    public func me() async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyProfile", resourceType: "my_profile", isMutation: false),
            method: "GET",
            path: "/my/profile.json",
            retryConfig: Metadata.retryConfig(for: "GetMyProfile")
        )
    }

    public func outOfOffice(personId: Int) async throws -> OutOfOffice {
        return try await request(
            OperationInfo(service: "People", operation: "GetOutOfOffice", resourceType: "out_of_office", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "GetOutOfOffice")
        )
    }

    public func get(personId: Int) async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetPerson", resourceType: "person", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId)",
            retryConfig: Metadata.retryConfig(for: "GetPerson")
        )
    }

    public func listAssignable() async throws -> [Person] {
        return try await request(
            OperationInfo(service: "People", operation: "ListAssignablePeople", resourceType: "assignable_people", isMutation: false),
            method: "GET",
            path: "/reports/todos/assigned.json",
            retryConfig: Metadata.retryConfig(for: "ListAssignablePeople")
        )
    }

    public func list(options: ListPeopleOptions? = nil) async throws -> ListResult<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListPeople", resourceType: "people", isMutation: false),
            path: "/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListPeople")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(options: ListPagePeopleOptions? = nil, continuation: String? = nil) async throws -> Page<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListPeople", resourceType: "people", isMutation: false),
            path: "/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListPeople")
        )
    }

    public func listPingable(options: ListPingablePeopleOptions? = nil) async throws -> ListResult<Person> {
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListPingablePeople", resourceType: "pingable_people", isMutation: false),
            path: "/circles/people.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListPingablePeople")
        )
    }

    /// Reads one page of `listPingable` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPingablePage(continuation: String? = nil) async throws -> Page<Person> {
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListPingablePeople", resourceType: "pingable_people", isMutation: false),
            path: "/circles/people.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListPingablePeople")
        )
    }

    public func listForProject(projectId: Int, options: ListForProjectPeopleOptions? = nil) async throws -> ListResult<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "People", operation: "ListProjectPeople", resourceType: "project_people", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListProjectPeople")
        )
    }

    /// Reads one page of `listForProject` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForProjectPage(projectId: Int, options: ListForProjectPagePeopleOptions? = nil, continuation: String? = nil) async throws -> Page<Person> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "People", operation: "ListProjectPeople", resourceType: "project_people", isMutation: false, projectId: projectId),
            path: "/projects/\(projectId)/people.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListProjectPeople")
        )
    }

    public func updateMyAvatar(data: Data, filename: String, contentType: String) async throws {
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
            retryConfig: Metadata.retryConfig(for: "UpdateMyAvatar")
        )
    }

    public func updateMyPreferences(req: UpdateMyPreferencesRequest) async throws -> Preferences {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateMyPreferences", resourceType: "my_preference", isMutation: true),
            method: "PUT",
            path: "/my/preferences.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyPreferences")
        )
    }

    public func updateMyProfile(req: UpdateMyProfileRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "UpdateMyProfile", resourceType: "my_profile", isMutation: true),
            method: "PUT",
            path: "/my/profile.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMyProfile")
        )
    }

    public func updateProjectAccess(projectId: Int, req: UpdateProjectAccessRequest) async throws -> ProjectAccessResult {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateProjectAccess", resourceType: "project_access", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/people/users.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectAccess")
        )
    }

    public func updateProjectClientAccess(projectId: Int, req: UpdateProjectClientAccessRequest) async throws -> ProjectAccessResult {
        return try await request(
            OperationInfo(service: "People", operation: "UpdateProjectClientAccess", resourceType: "project_access", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/people/client_users.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectClientAccess")
        )
    }
}

extension PeopleService: PeopleServiceProtocol {}
