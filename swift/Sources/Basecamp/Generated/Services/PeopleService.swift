// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class PeopleService: BaseService, @unchecked Sendable {
    public func deleteMyAvatar(requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DeleteMyAvatar", resourceType: "my_avatar", isMutation: true),
            method: "DELETE",
            path: "/my/avatar.json",
            retryConfig: Metadata.retryConfig(for: "DeleteMyAvatar"),
            requestOptions: requestOptions
        )
    }

    public func disableOutOfOffice(personId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "People", operation: "DisableOutOfOffice", resourceType: "out_of_office", isMutation: true, resourceId: personId),
            method: "DELETE",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "DisableOutOfOffice"),
            requestOptions: requestOptions
        )
    }

    public func disableProjectClients(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "DisableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "DisableProjectClients"),
            requestOptions: requestOptions
        )
    }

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

    public func enableProjectClients(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> ProjectClientEnablement {
        return try await request(
            OperationInfo(service: "People", operation: "EnableProjectClients", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/client_enablement.json",
            retryConfig: Metadata.retryConfig(for: "EnableProjectClients"),
            requestOptions: requestOptions
        )
    }

    public func myPreferences(requestOptions: RequestOptions = .init()) async throws -> Preferences {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyPreferences", resourceType: "my_preference", isMutation: false),
            method: "GET",
            path: "/my/preferences.json",
            retryConfig: Metadata.retryConfig(for: "GetMyPreferences"),
            requestOptions: requestOptions
        )
    }

    public func me(requestOptions: RequestOptions = .init()) async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetMyProfile", resourceType: "my_profile", isMutation: false),
            method: "GET",
            path: "/my/profile.json",
            retryConfig: Metadata.retryConfig(for: "GetMyProfile"),
            requestOptions: requestOptions
        )
    }

    public func outOfOffice(personId: Int, requestOptions: RequestOptions = .init()) async throws -> OutOfOffice {
        return try await request(
            OperationInfo(service: "People", operation: "GetOutOfOffice", resourceType: "out_of_office", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId)/out_of_office.json",
            retryConfig: Metadata.retryConfig(for: "GetOutOfOffice"),
            requestOptions: requestOptions
        )
    }

    public func get(personId: Int, requestOptions: RequestOptions = .init()) async throws -> Person {
        return try await request(
            OperationInfo(service: "People", operation: "GetPerson", resourceType: "person", isMutation: false, resourceId: personId),
            method: "GET",
            path: "/people/\(personId)",
            retryConfig: Metadata.retryConfig(for: "GetPerson"),
            requestOptions: requestOptions
        )
    }

    public func listAssignable(requestOptions: RequestOptions = .init()) async throws -> [Person] {
        return try await request(
            OperationInfo(service: "People", operation: "ListAssignablePeople", resourceType: "assignable_people", isMutation: false),
            method: "GET",
            path: "/reports/todos/assigned.json",
            retryConfig: Metadata.retryConfig(for: "ListAssignablePeople"),
            requestOptions: requestOptions
        )
    }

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
