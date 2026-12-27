// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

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

public struct ListProjectsDirectoryProjectOptions: Sendable {
    /// Only projects whose name contains this fragment.
    public var nameFilter: String?
    /// Include archived and trashed projects alongside active ones. Ignored when `view` is `inactive`.
    public var showArchivedAndTrashed: Bool?
    /// `inactive` lists only archived and trashed projects, whatever `show_archived_and_trashed` says. Omit it for the default listing.
    public var view: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        nameFilter: String? = nil,
        showArchivedAndTrashed: Bool? = nil,
        view: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.nameFilter = nameFilter
        self.showArchivedAndTrashed = showArchivedAndTrashed
        self.view = view
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListProjectsDirectoryPageProjectOptions: Sendable {
    /// Only projects whose name contains this fragment.
    public var nameFilter: String?
    /// Include archived and trashed projects alongside active ones. Ignored when `view` is `inactive`.
    public var showArchivedAndTrashed: Bool?
    /// `inactive` lists only archived and trashed projects, whatever `show_archived_and_trashed` says. Omit it for the default listing.
    public var view: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(
        nameFilter: String? = nil,
        showArchivedAndTrashed: Bool? = nil,
        view: String? = nil,
        page: Int? = nil
    ) {
        self.nameFilter = nameFilter
        self.showArchivedAndTrashed = showArchivedAndTrashed
        self.view = view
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


/// The `ProjectsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any ProjectsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.projects` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol ProjectsServiceProtocol: Sendable {
    func archive(projectId: Int, requestOptions: RequestOptions) async throws
    func create(req: CreateProjectRequest, requestOptions: RequestOptions) async throws -> Project
    func home(requestOptions: RequestOptions) async throws -> GetHomeResponseContent
    func get(projectId: Int, requestOptions: RequestOptions) async throws -> Project
    func joinProject(projectId: Int, requestOptions: RequestOptions) async throws
    func list(options: ListProjectOptions?, requestOptions: RequestOptions) async throws -> ListResult<Project>
    func listPage(options: ListPageProjectOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Project>
    func listProjectsDirectory(options: ListProjectsDirectoryProjectOptions?, requestOptions: RequestOptions) async throws -> ListResult<ProjectDirectoryEntry>
    func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ProjectDirectoryEntry>
    func listRecentProjects(requestOptions: RequestOptions) async throws -> [Project]
    func recordProjectVisit(projectId: Int, requestOptions: RequestOptions) async throws
    func removeProjectLogo(projectId: Int, requestOptions: RequestOptions) async throws
    func removeProjectWallpaper(projectId: Int, requestOptions: RequestOptions) async throws
    func starBucket(bucketId: Int, requestOptions: RequestOptions) async throws
    func starBucketByLink(_ link: StarLink, requestOptions: RequestOptions) async throws
    func trash(projectId: Int, requestOptions: RequestOptions) async throws
    func unarchive(projectId: Int, requestOptions: RequestOptions) async throws
    func unstarBucket(bucketId: Int, requestOptions: RequestOptions) async throws
    func unstarBucketByLink(_ link: StarLink, requestOptions: RequestOptions) async throws
    func update(projectId: Int, req: UpdateProjectRequest, requestOptions: RequestOptions) async throws -> Project
    func updateProjectLogo(projectId: Int, data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws
    func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String, options: UpdateProjectWallpaperProjectOptions?, requestOptions: RequestOptions) async throws
}

extension ProjectsServiceProtocol {
    @_alwaysEmitIntoClient public func archive(projectId: Int) async throws {
        try await archive(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(req: CreateProjectRequest) async throws -> Project {
        return try await create(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func home() async throws -> GetHomeResponseContent {
        return try await home(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(projectId: Int) async throws -> Project {
        return try await get(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func joinProject(projectId: Int) async throws {
        try await joinProject(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list() async throws -> ListResult<Project> {
        return try await list(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(options: ListProjectOptions?) async throws -> ListResult<Project> {
        return try await list(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(requestOptions: RequestOptions) async throws -> ListResult<Project> {
        return try await list(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage() async throws -> Page<Project> {
        return try await listPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageProjectOptions?) async throws -> Page<Project> {
        return try await listPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?) async throws -> Page<Project> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageProjectOptions?, continuation: String?) async throws -> Page<Project> {
        return try await listPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(requestOptions: RequestOptions) async throws -> Page<Project> {
        return try await listPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageProjectOptions?, requestOptions: RequestOptions) async throws -> Page<Project> {
        return try await listPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Project> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listProjectsDirectory() async throws -> ListResult<ProjectDirectoryEntry> {
        return try await listProjectsDirectory(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectory(options: ListProjectsDirectoryProjectOptions?) async throws -> ListResult<ProjectDirectoryEntry> {
        return try await listProjectsDirectory(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectory(requestOptions: RequestOptions) async throws -> ListResult<ProjectDirectoryEntry> {
        return try await listProjectsDirectory(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage() async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions?) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(continuation: String?) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions?, continuation: String?) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(requestOptions: RequestOptions) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions?, requestOptions: RequestOptions) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<ProjectDirectoryEntry> {
        return try await listProjectsDirectoryPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listRecentProjects() async throws -> [Project] {
        return try await listRecentProjects(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func recordProjectVisit(projectId: Int) async throws {
        try await recordProjectVisit(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func removeProjectLogo(projectId: Int) async throws {
        try await removeProjectLogo(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func removeProjectWallpaper(projectId: Int) async throws {
        try await removeProjectWallpaper(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func starBucket(bucketId: Int) async throws {
        try await starBucket(bucketId: bucketId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func starBucketByLink(_ link: StarLink) async throws {
        try await starBucketByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func trash(projectId: Int) async throws {
        try await trash(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unarchive(projectId: Int) async throws {
        try await unarchive(projectId: projectId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unstarBucket(bucketId: Int) async throws {
        try await unstarBucket(bucketId: bucketId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unstarBucketByLink(_ link: StarLink) async throws {
        try await unstarBucketByLink(link, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(projectId: Int, req: UpdateProjectRequest) async throws -> Project {
        return try await update(projectId: projectId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectLogo(projectId: Int, data: Data, filename: String, contentType: String) async throws {
        try await updateProjectLogo(projectId: projectId, data: data, filename: filename, contentType: contentType, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String) async throws {
        try await updateProjectWallpaper(projectId: projectId, data: data, filename: filename, contentType: contentType, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String, options: UpdateProjectWallpaperProjectOptions?) async throws {
        try await updateProjectWallpaper(projectId: projectId, data: data, filename: filename, contentType: contentType, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws {
        try await updateProjectWallpaper(projectId: projectId, data: data, filename: filename, contentType: contentType, options: nil, requestOptions: requestOptions)
    }
}

extension ProjectsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func archive(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "archive", requirement: "archive(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(req: CreateProjectRequest, requestOptions: RequestOptions) async throws -> Project {
        throw NotFakedError(service: "ProjectsService", method: "create", requirement: "create(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func home(requestOptions: RequestOptions) async throws -> GetHomeResponseContent {
        throw NotFakedError(service: "ProjectsService", method: "home", requirement: "home(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(projectId: Int, requestOptions: RequestOptions) async throws -> Project {
        throw NotFakedError(service: "ProjectsService", method: "get", requirement: "get(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func joinProject(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "joinProject", requirement: "joinProject(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(options: ListProjectOptions?, requestOptions: RequestOptions) async throws -> ListResult<Project> {
        throw NotFakedError(service: "ProjectsService", method: "list", requirement: "list(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageProjectOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Project> {
        throw NotFakedError(service: "ProjectsService", method: "listPage", requirement: "listPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listProjectsDirectory(options: ListProjectsDirectoryProjectOptions?, requestOptions: RequestOptions) async throws -> ListResult<ProjectDirectoryEntry> {
        throw NotFakedError(service: "ProjectsService", method: "listProjectsDirectory", requirement: "listProjectsDirectory(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<ProjectDirectoryEntry> {
        throw NotFakedError(service: "ProjectsService", method: "listProjectsDirectoryPage", requirement: "listProjectsDirectoryPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listRecentProjects(requestOptions: RequestOptions) async throws -> [Project] {
        throw NotFakedError(service: "ProjectsService", method: "listRecentProjects", requirement: "listRecentProjects(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func recordProjectVisit(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "recordProjectVisit", requirement: "recordProjectVisit(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func removeProjectLogo(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "removeProjectLogo", requirement: "removeProjectLogo(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func removeProjectWallpaper(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "removeProjectWallpaper", requirement: "removeProjectWallpaper(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func starBucket(bucketId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "starBucket", requirement: "starBucket(bucketId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func starBucketByLink(_ link: StarLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "starBucketByLink", requirement: "starBucketByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func trash(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "trash", requirement: "trash(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unarchive(projectId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "unarchive", requirement: "unarchive(projectId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unstarBucket(bucketId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "unstarBucket", requirement: "unstarBucket(bucketId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unstarBucketByLink(_ link: StarLink, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "unstarBucketByLink", requirement: "unstarBucketByLink(_:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(projectId: Int, req: UpdateProjectRequest, requestOptions: RequestOptions) async throws -> Project {
        throw NotFakedError(service: "ProjectsService", method: "update", requirement: "update(projectId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateProjectLogo(projectId: Int, data: Data, filename: String, contentType: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "updateProjectLogo", requirement: "updateProjectLogo(projectId:data:filename:contentType:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateProjectWallpaper(projectId: Int, data: Data, filename: String, contentType: String, options: UpdateProjectWallpaperProjectOptions?, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "ProjectsService", method: "updateProjectWallpaper", requirement: "updateProjectWallpaper(projectId:data:filename:contentType:options:requestOptions:)")
    }
}

public final class ProjectsService: BaseService, @unchecked Sendable {
    /// Archive a project, removing it from the active project list (returns 204 No Content).
    public func archive(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "ArchiveProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/status/archived.json",
            retryConfig: Metadata.retryConfig(for: "ArchiveProject"),
            requestOptions: requestOptions
        )
    }

    /// Create a new project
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

    /// Get the current user's home screen: the projects on it (pinned first, then recently visited), their folders, and the order of everything at the root.
    public func home(requestOptions: RequestOptions = .init()) async throws -> GetHomeResponseContent {
        return try await request(
            OperationInfo(service: "Projects", operation: "GetHome", resourceType: "home", isMutation: false),
            method: "GET",
            path: "/home.json",
            retryConfig: Metadata.retryConfig(for: "GetHome"),
            requestOptions: requestOptions
        )
    }

    /// Get a single project by id
    public func get(projectId: Int, requestOptions: RequestOptions = .init()) async throws -> Project {
        return try await request(
            OperationInfo(service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false, projectId: projectId),
            method: "GET",
            path: "/projects/\(projectId).json",
            retryConfig: Metadata.retryConfig(for: "GetProject"),
            requestOptions: requestOptions
        )
    }

    /// Join the current person to an all-access project. A 302 error means they're already on it.
    public func joinProject(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "JoinProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/buckets/\(projectId)/admissions.json",
            retryConfig: Metadata.retryConfig(for: "JoinProject"),
            requestOptions: requestOptions
        )
    }

    /// List projects (active by default; optionally archived/trashed)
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

    /// List the project directory: every project the current user can see in the account, including all-access projects they have not joined, alphabetical by name, 100 per page.
    public func listProjectsDirectory(options: ListProjectsDirectoryProjectOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<ProjectDirectoryEntry> {
        var queryItems: [URLQueryItem] = []
        if let nameFilter = options?.nameFilter {
            queryItems.append(URLQueryItem(name: "name_filter", value: nameFilter))
        }
        if let showArchivedAndTrashed = options?.showArchivedAndTrashed {
            queryItems.append(URLQueryItem(name: "show_archived_and_trashed", value: String(showArchivedAndTrashed)))
        }
        if let view = options?.view {
            queryItems.append(URLQueryItem(name: "view", value: view))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Projects", operation: "ListProjectsDirectory", resourceType: "projects_directory", isMutation: false),
            path: "/projects/directory.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListProjectsDirectory"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listProjectsDirectory` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listProjectsDirectoryPage(options: ListProjectsDirectoryPageProjectOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<ProjectDirectoryEntry> {
        var queryItems: [URLQueryItem] = []
        if let nameFilter = options?.nameFilter {
            queryItems.append(URLQueryItem(name: "name_filter", value: nameFilter))
        }
        if let showArchivedAndTrashed = options?.showArchivedAndTrashed {
            queryItems.append(URLQueryItem(name: "show_archived_and_trashed", value: String(showArchivedAndTrashed)))
        }
        if let view = options?.view {
            queryItems.append(URLQueryItem(name: "view", value: view))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Projects", operation: "ListProjectsDirectory", resourceType: "projects_directory", isMutation: false),
            path: "/projects/directory.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListProjectsDirectory"),
            requestOptions: requestOptions
        )
    }

    /// List the projects the current user has most recently visited, most recent visit first.
    public func listRecentProjects(requestOptions: RequestOptions = .init()) async throws -> [Project] {
        return try await request(
            OperationInfo(service: "Projects", operation: "ListRecentProjects", resourceType: "project", isMutation: false),
            method: "GET",
            path: "/my/recent_projects.json",
            retryConfig: Metadata.retryConfig(for: "ListRecentProjects"),
            requestOptions: requestOptions
        )
    }

    /// Record that the current user visited a project, moving it to the front of ListRecentProjects (returns 204 No Content).
    public func recordProjectVisit(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RecordProjectVisit", resourceType: "project", isMutation: true, projectId: projectId),
            method: "POST",
            path: "/projects/\(projectId)/recent_visit.json",
            retryConfig: Metadata.retryConfig(for: "RecordProjectVisit"),
            requestOptions: requestOptions
        )
    }

    /// Remove the project's logo (returns 204 even when absent). Wallpaper is unchanged.
    public func removeProjectLogo(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RemoveProjectLogo", resourceType: "project_logo", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/logo.json",
            retryConfig: Metadata.retryConfig(for: "RemoveProjectLogo"),
            requestOptions: requestOptions
        )
    }

    /// Remove the project's wallpaper (returns 204 No Content).
    public func removeProjectWallpaper(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "RemoveProjectWallpaper", resourceType: "project_wallpaper", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId)/wallpaper.json",
            retryConfig: Metadata.retryConfig(for: "RemoveProjectWallpaper"),
            requestOptions: requestOptions
        )
    }

    /// Star a bucket (a project or a folder) on the current user's home page.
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

    /// Trash a project (returns 204 No Content)
    public func trash(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "TrashProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "DELETE",
            path: "/projects/\(projectId).json",
            retryConfig: Metadata.retryConfig(for: "TrashProject"),
            requestOptions: requestOptions
        )
    }

    /// Restore a project to active status from trash as well as from the archive (returns 204 No Content).
    public func unarchive(projectId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Projects", operation: "UnarchiveProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId)/status/active.json",
            retryConfig: Metadata.retryConfig(for: "UnarchiveProject"),
            requestOptions: requestOptions
        )
    }

    /// Remove the current user's star from a bucket (a project or a folder).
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

    /// Update an existing project
    public func update(projectId: Int, req: UpdateProjectRequest, requestOptions: RequestOptions = .init()) async throws -> Project {
        return try await request(
            OperationInfo(service: "Projects", operation: "UpdateProject", resourceType: "project", isMutation: true, projectId: projectId),
            method: "PUT",
            path: "/projects/\(projectId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateProject"),
            requestOptions: requestOptions
        )
    }

    /// Upload or replace the project's logo (returns 204 No Content).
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

    /// Upload or replace the project's wallpaper (returns 204 No Content).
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

extension ProjectsService: ProjectsServiceProtocol {}
