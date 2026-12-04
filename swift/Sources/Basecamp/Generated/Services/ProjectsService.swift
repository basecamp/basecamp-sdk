// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListProjectOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(status: String? = nil, page: Int? = nil, maxItems: Int? = nil) {
        self.status = status
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageProjectOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, page: Int? = nil) {
        self.status = status
        self.page = page
    }
}

public struct UpdateProjectWallpaperProjectOptions: Sendable {
    /// How the wallpaper is laid out. Omitted, the project's current mode is kept.
    public var mode: String?

    public init(mode: String? = nil) {
        self.mode = mode
    }
}


public final class ProjectsService: BaseService, @unchecked Sendable {
    public func archive(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "ArchiveProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/status/archived.json",
            retryConfig: Metadata.retryConfig(for: "ArchiveProject"),
            requestOptions: requestOptions
        )
    }

    public func create(req: CreateProjectRequest, requestOptions: RequestOptions = .init()) async throws -> Project {
        return try await request(
            OperationInfo(service: "Projects", operation: "CreateProject", resourceType: "project", isMutation: true),
            method: "POST",
            path: "/projects.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateProject"),
            requestOptions: requestOptions
        )
    }

    public func get(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> Project {
        return try await request(
            OperationInfo(service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false, projectId: projectId),
            method: "GET",
            path: "/projects/\(projectId)",
            retryConfig: Metadata.retryConfig(for: "GetProject"),
            requestOptions: requestOptions
        )
    }

    public func list(options: ListProjectOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Project> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Projects", operation: "ListProjects", resourceType: "project", isMutation: false),
            path: "/projects.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListProjects"),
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
    public func listPage(options: ListPageProjectOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Project> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Projects", operation: "ListProjects", resourceType: "project", isMutation: false),
            path: "/projects.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListProjects"),
            requestOptions: requestOptions
        )
    }

    public func listRecentProjects(requestOptions: RequestOptions = .init()) async throws -> [Project] {
        return try await request(
            OperationInfo(service: "Projects", operation: "ListRecentProjects", resourceType: "project", isMutation: false),
            method: "GET",
            path: "/my/recent_projects.json",
            retryConfig: Metadata.retryConfig(for: "ListRecentProjects"),
            requestOptions: requestOptions
        )
    }

    public func recordProjectVisit(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RecordProjectVisit", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/recent_visit.json",
            retryConfig: Metadata.retryConfig(for: "RecordProjectVisit"),
            requestOptions: requestOptions
        )
    }

    public func removeProjectLogo(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RemoveProjectLogo", resourceType: "project_logo", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/logo.json",
            retryConfig: Metadata.retryConfig(for: "RemoveProjectLogo"),
            requestOptions: requestOptions
        )
    }

    public func removeProjectWallpaper(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RemoveProjectWallpaper", resourceType: "project_wallpaper", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/wallpaper.json",
            retryConfig: Metadata.retryConfig(for: "RemoveProjectWallpaper"),
            requestOptions: requestOptions
        )
    }

    public func starBucket(bucketId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "StarBucket", resourceType: "resource", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/stars.json",
            retryConfig: Metadata.retryConfig(for: "StarBucket"),
            requestOptions: requestOptions
        )
    }

    /// `StarBucket` sent to a server-provided `StarLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func starBucketByLink(_ link: StarLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "StarBucket", resourceType: "resource", isMutation: true),
            method: "POST",
            path: url,
            retryConfig: Metadata.retryConfig(for: "StarBucket"),
            requestOptions: requestOptions
        )
    }

    public func trash(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "TrashProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)",
            retryConfig: Metadata.retryConfig(for: "TrashProject"),
            requestOptions: requestOptions
        )
    }

    public func unarchive(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UnarchiveProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/status/active.json",
            retryConfig: Metadata.retryConfig(for: "UnarchiveProject"),
            requestOptions: requestOptions
        )
    }

    public func unstarBucket(bucketId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UnstarBucket", resourceType: "resource", isMutation: true, projectId: bucketId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/stars.json",
            retryConfig: Metadata.retryConfig(for: "UnstarBucket"),
            requestOptions: requestOptions
        )
    }

    /// `UnstarBucket` sent to a server-provided `StarLink` (SPEC §24).
    /// The link is validated before any hook fires or the request executor is reached,
    /// then sent as given, with the call's request options (SPEC §13).
    public func unstarBucketByLink(_ link: StarLink, requestOptions: RequestOptions = .init()) async throws {
        let url = try linkTarget(link)
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UnstarBucket", resourceType: "resource", isMutation: true),
            method: "DELETE",
            path: url,
            retryConfig: Metadata.retryConfig(for: "UnstarBucket"),
            requestOptions: requestOptions
        )
    }

    public func update(projectId: Int, req: UpdateProjectRequest, requestOptions: RequestOptions = .init()) async throws -> Project {
        return try await request(
            OperationInfo(service: "Projects", operation: "UpdateProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProject"),
            requestOptions: requestOptions
        )
    }

    public func updateProjectLogo(projectId: Int, data: Data, filename: String, contentType: String, requestOptions: RequestOptions = .init()) async throws {
        let boundary = UUID().uuidString
        let multipartContentType = "multipart/form-data; boundary=\(boundary)"
        // Sanitize user-provided values to prevent CRLF injection / quote breakout
        let safeFilename = filename.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let safeContentType = contentType.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data()
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"logo\"; filename=\"\(safeFilename)\"\r\n".utf8)
        body.append(contentsOf: "Content-Type: \(safeContentType)\r\n\r\n".utf8)
        body.append(data)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        let multipartBody = body
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UpdateProjectLogo", resourceType: "project_logo", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/logo.json",
            body: multipartBody,
            contentType: multipartContentType,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectLogo"),
            requestOptions: requestOptions
        )
    }

    public func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String, options: UpdateProjectWallpaperProjectOptions? = nil, requestOptions: RequestOptions = .init()) async throws {
        var queryItems: [URLQueryItem] = []
        if let mode = options?.mode {
            queryItems.append(URLQueryItem(name: "mode", value: mode))
        }
        let boundary = UUID().uuidString
        let multipartContentType = "multipart/form-data; boundary=\(boundary)"
        // Sanitize user-provided values to prevent CRLF injection / quote breakout
        let safeFilename = filename.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let safeContentType = contentType.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data()
        body.append(contentsOf: "--\(boundary)\r\n".utf8)
        body.append(contentsOf: "Content-Disposition: form-data; name=\"wallpaper\"; filename=\"\(safeFilename)\"\r\n".utf8)
        body.append(contentsOf: "Content-Type: \(safeContentType)\r\n\r\n".utf8)
        body.append(data)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        let multipartBody = body
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UpdateProjectWallpaper", resourceType: "project_wallpaper", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/wallpaper.json" + queryString(queryItems),
            body: multipartBody,
            contentType: multipartContentType,
            retryConfig: Metadata.retryConfig(for: "UpdateProjectWallpaper"),
            requestOptions: requestOptions
        )
    }
}
