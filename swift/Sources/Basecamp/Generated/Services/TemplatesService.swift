// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedAdmissionsPolicy
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedCardTable
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedProject
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket
import BasecampSharedTodolist
import BasecampSharedWormhole

public struct ListTemplateOptions: Sendable {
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

public struct ListPageTemplateOptions: Sendable {
    /// active|archived|trashed
    public var status: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(status: String? = nil, page: Int? = nil) {
        self.status = status
        self.page = page
    }
}


/// The `TemplatesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any TemplatesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.templates` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol TemplatesServiceProtocol: Sendable {
    func createProject(templateId: Int, req: CreateProjectFromTemplateRequest, requestOptions: RequestOptions) async throws -> ProjectConstruction
    func create(req: CreateTemplateRequest, requestOptions: RequestOptions) async throws -> Template
    func createLibraryCardTable(req: CreateTemplateLibraryCardTableRequest, requestOptions: RequestOptions) async throws -> CardTable
    func createLibraryCopy(req: CreateTemplateLibraryCopyRequest, requestOptions: RequestOptions) async throws -> TemplateLibraryCopy
    func createLibraryTodolist(req: CreateTemplateLibraryTodolistRequest, requestOptions: RequestOptions) async throws -> Todolist
    func createTemplatification(bucketId: Int, recordingId: Int, req: CreateTemplatificationRequest, requestOptions: RequestOptions) async throws -> Templatification
    func delete(templateId: Int, requestOptions: RequestOptions) async throws
    func getConstruction(templateId: Int, constructionId: Int, requestOptions: RequestOptions) async throws -> ProjectConstruction
    func get(templateId: Int, requestOptions: RequestOptions) async throws -> Template
    func getLibraryCardTables(requestOptions: RequestOptions) async throws -> TemplateLibraryCardTables
    func getLibraryCopy(copyId: Int, requestOptions: RequestOptions) async throws -> TemplateLibraryCopy
    func getLibraryTodolists(requestOptions: RequestOptions) async throws -> TemplateLibraryTodolists
    func getTemplatification(bucketId: Int, recordingId: Int, templatificationId: Int, requestOptions: RequestOptions) async throws -> Templatification
    func list(options: ListTemplateOptions?, requestOptions: RequestOptions) async throws -> ListResult<Template>
    func listPage(options: ListPageTemplateOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Template>
    func update(templateId: Int, req: UpdateTemplateRequest, requestOptions: RequestOptions) async throws -> Template
}

extension TemplatesServiceProtocol {
    @_alwaysEmitIntoClient public func createProject(templateId: Int, req: CreateProjectFromTemplateRequest) async throws -> ProjectConstruction {
        return try await createProject(templateId: templateId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(req: CreateTemplateRequest) async throws -> Template {
        return try await create(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createLibraryCardTable(req: CreateTemplateLibraryCardTableRequest) async throws -> CardTable {
        return try await createLibraryCardTable(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createLibraryCopy(req: CreateTemplateLibraryCopyRequest) async throws -> TemplateLibraryCopy {
        return try await createLibraryCopy(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createLibraryTodolist(req: CreateTemplateLibraryTodolistRequest) async throws -> Todolist {
        return try await createLibraryTodolist(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createTemplatification(bucketId: Int, recordingId: Int, req: CreateTemplatificationRequest) async throws -> Templatification {
        return try await createTemplatification(bucketId: bucketId, recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(templateId: Int) async throws {
        try await delete(templateId: templateId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getConstruction(templateId: Int, constructionId: Int) async throws -> ProjectConstruction {
        return try await getConstruction(templateId: templateId, constructionId: constructionId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(templateId: Int) async throws -> Template {
        return try await get(templateId: templateId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getLibraryCardTables() async throws -> TemplateLibraryCardTables {
        return try await getLibraryCardTables(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getLibraryCopy(copyId: Int) async throws -> TemplateLibraryCopy {
        return try await getLibraryCopy(copyId: copyId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getLibraryTodolists() async throws -> TemplateLibraryTodolists {
        return try await getLibraryTodolists(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getTemplatification(bucketId: Int, recordingId: Int, templatificationId: Int) async throws -> Templatification {
        return try await getTemplatification(bucketId: bucketId, recordingId: recordingId, templatificationId: templatificationId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list() async throws -> ListResult<Template> {
        return try await list(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(options: ListTemplateOptions?) async throws -> ListResult<Template> {
        return try await list(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(requestOptions: RequestOptions) async throws -> ListResult<Template> {
        return try await list(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage() async throws -> Page<Template> {
        return try await listPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageTemplateOptions?) async throws -> Page<Template> {
        return try await listPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?) async throws -> Page<Template> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageTemplateOptions?, continuation: String?) async throws -> Page<Template> {
        return try await listPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(requestOptions: RequestOptions) async throws -> Page<Template> {
        return try await listPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageTemplateOptions?, requestOptions: RequestOptions) async throws -> Page<Template> {
        return try await listPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Template> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(templateId: Int, req: UpdateTemplateRequest) async throws -> Template {
        return try await update(templateId: templateId, req: req, requestOptions: .init())
    }
}

extension TemplatesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createProject(templateId: Int, req: CreateProjectFromTemplateRequest, requestOptions: RequestOptions) async throws -> ProjectConstruction {
        throw NotFakedError(service: "TemplatesService", method: "createProject", requirement: "createProject(templateId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(req: CreateTemplateRequest, requestOptions: RequestOptions) async throws -> Template {
        throw NotFakedError(service: "TemplatesService", method: "create", requirement: "create(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createLibraryCardTable(req: CreateTemplateLibraryCardTableRequest, requestOptions: RequestOptions) async throws -> CardTable {
        throw NotFakedError(service: "TemplatesService", method: "createLibraryCardTable", requirement: "createLibraryCardTable(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createLibraryCopy(req: CreateTemplateLibraryCopyRequest, requestOptions: RequestOptions) async throws -> TemplateLibraryCopy {
        throw NotFakedError(service: "TemplatesService", method: "createLibraryCopy", requirement: "createLibraryCopy(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createLibraryTodolist(req: CreateTemplateLibraryTodolistRequest, requestOptions: RequestOptions) async throws -> Todolist {
        throw NotFakedError(service: "TemplatesService", method: "createLibraryTodolist", requirement: "createLibraryTodolist(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createTemplatification(bucketId: Int, recordingId: Int, req: CreateTemplatificationRequest, requestOptions: RequestOptions) async throws -> Templatification {
        throw NotFakedError(service: "TemplatesService", method: "createTemplatification", requirement: "createTemplatification(bucketId:recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(templateId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "TemplatesService", method: "delete", requirement: "delete(templateId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getConstruction(templateId: Int, constructionId: Int, requestOptions: RequestOptions) async throws -> ProjectConstruction {
        throw NotFakedError(service: "TemplatesService", method: "getConstruction", requirement: "getConstruction(templateId:constructionId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(templateId: Int, requestOptions: RequestOptions) async throws -> Template {
        throw NotFakedError(service: "TemplatesService", method: "get", requirement: "get(templateId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getLibraryCardTables(requestOptions: RequestOptions) async throws -> TemplateLibraryCardTables {
        throw NotFakedError(service: "TemplatesService", method: "getLibraryCardTables", requirement: "getLibraryCardTables(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getLibraryCopy(copyId: Int, requestOptions: RequestOptions) async throws -> TemplateLibraryCopy {
        throw NotFakedError(service: "TemplatesService", method: "getLibraryCopy", requirement: "getLibraryCopy(copyId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getLibraryTodolists(requestOptions: RequestOptions) async throws -> TemplateLibraryTodolists {
        throw NotFakedError(service: "TemplatesService", method: "getLibraryTodolists", requirement: "getLibraryTodolists(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getTemplatification(bucketId: Int, recordingId: Int, templatificationId: Int, requestOptions: RequestOptions) async throws -> Templatification {
        throw NotFakedError(service: "TemplatesService", method: "getTemplatification", requirement: "getTemplatification(bucketId:recordingId:templatificationId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(options: ListTemplateOptions?, requestOptions: RequestOptions) async throws -> ListResult<Template> {
        throw NotFakedError(service: "TemplatesService", method: "list", requirement: "list(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageTemplateOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Template> {
        throw NotFakedError(service: "TemplatesService", method: "listPage", requirement: "listPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(templateId: Int, req: UpdateTemplateRequest, requestOptions: RequestOptions) async throws -> Template {
        throw NotFakedError(service: "TemplatesService", method: "update", requirement: "update(templateId:req:requestOptions:)")
    }
}

public final class TemplatesService: BaseService, @unchecked Sendable {
    /// Create a project from a template (asynchronous)
    public func createProject(templateId: Int, req: CreateProjectFromTemplateRequest, requestOptions: RequestOptions = .init()) async throws -> ProjectConstruction {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateProjectFromTemplate", resourceType: "project_from_template", isMutation: true, resourceId: templateId),
            method: "POST",
            path: "/templates/\(templateId)/project_constructions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateProjectFromTemplate"),
            requestOptions: requestOptions
        )
    }

    /// Create a new template
    public func create(req: CreateTemplateRequest, requestOptions: RequestOptions = .init()) async throws -> Template {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateTemplate", resourceType: "template", isMutation: true),
            method: "POST",
            path: "/templates.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTemplate"),
            requestOptions: requestOptions
        )
    }

    /// Create a card table template with the default columns
    public func createLibraryCardTable(req: CreateTemplateLibraryCardTableRequest, requestOptions: RequestOptions = .init()) async throws -> CardTable {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateTemplateLibraryCardTable", resourceType: "template_library_card_table", isMutation: true),
            method: "POST",
            path: "/template_library/card_tables.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTemplateLibraryCardTable"),
            requestOptions: requestOptions
        )
    }

    /// Start copying a to-do list or card table template into a project
    public func createLibraryCopy(req: CreateTemplateLibraryCopyRequest, requestOptions: RequestOptions = .init()) async throws -> TemplateLibraryCopy {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateTemplateLibraryCopy", resourceType: "template_library_copy", isMutation: true),
            method: "POST",
            path: "/template_library/copies.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTemplateLibraryCopy"),
            requestOptions: requestOptions
        )
    }

    /// Create an empty to-do list template
    public func createLibraryTodolist(req: CreateTemplateLibraryTodolistRequest, requestOptions: RequestOptions = .init()) async throws -> Todolist {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateTemplateLibraryTodolist", resourceType: "template_library_todolist", isMutation: true),
            method: "POST",
            path: "/template_library/todolists.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTemplateLibraryTodolist"),
            requestOptions: requestOptions
        )
    }

    /// Templatify a to-do list or card table
    public func createTemplatification(bucketId: Int, recordingId: Int, req: CreateTemplatificationRequest, requestOptions: RequestOptions = .init()) async throws -> Templatification {
        return try await request(
            OperationInfo(service: "Templates", operation: "CreateTemplatification", resourceType: "templatification", isMutation: true, projectId: bucketId, resourceId: recordingId),
            method: "POST",
            path: "/buckets/\(bucketId)/recordings/\(recordingId)/templatifications.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateTemplatification"),
            requestOptions: requestOptions
        )
    }

    /// Delete a template (trash it)
    public func delete(templateId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Templates", operation: "DeleteTemplate", resourceType: "template", isMutation: true, resourceId: templateId),
            method: "DELETE",
            path: "/templates/\(templateId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteTemplate"),
            requestOptions: requestOptions
        )
    }

    /// Get the status of a project construction
    public func getConstruction(templateId: Int, constructionId: Int, requestOptions: RequestOptions = .init()) async throws -> ProjectConstruction {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetProjectConstruction", resourceType: "project_construction", isMutation: false, resourceId: constructionId),
            method: "GET",
            path: "/templates/\(templateId)/project_constructions/\(constructionId).json",
            retryConfig: Metadata.retryConfig(for: "GetProjectConstruction"),
            requestOptions: requestOptions
        )
    }

    /// Get a single template by id
    public func get(templateId: Int, requestOptions: RequestOptions = .init()) async throws -> Template {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetTemplate", resourceType: "template", isMutation: false, resourceId: templateId),
            method: "GET",
            path: "/templates/\(templateId).json",
            retryConfig: Metadata.retryConfig(for: "GetTemplate"),
            requestOptions: requestOptions
        )
    }

    /// Get the account's card table templates
    public func getLibraryCardTables(requestOptions: RequestOptions = .init()) async throws -> TemplateLibraryCardTables {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetTemplateLibraryCardTables", resourceType: "template_library_card_table", isMutation: false),
            method: "GET",
            path: "/template_library/card_tables.json",
            retryConfig: Metadata.retryConfig(for: "GetTemplateLibraryCardTables"),
            requestOptions: requestOptions
        )
    }

    /// Get the current status of a to-do list template copy
    public func getLibraryCopy(copyId: Int, requestOptions: RequestOptions = .init()) async throws -> TemplateLibraryCopy {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetTemplateLibraryCopy", resourceType: "template_library_copy", isMutation: false, resourceId: copyId),
            method: "GET",
            path: "/template_library/copies/\(copyId).json",
            retryConfig: Metadata.retryConfig(for: "GetTemplateLibraryCopy"),
            requestOptions: requestOptions
        )
    }

    /// Get the account's to-do list templates
    public func getLibraryTodolists(requestOptions: RequestOptions = .init()) async throws -> TemplateLibraryTodolists {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetTemplateLibraryTodolists", resourceType: "template_library_todolist", isMutation: false),
            method: "GET",
            path: "/template_library/todolists.json",
            retryConfig: Metadata.retryConfig(for: "GetTemplateLibraryTodolists"),
            requestOptions: requestOptions
        )
    }

    /// Get a templatification
    public func getTemplatification(bucketId: Int, recordingId: Int, templatificationId: Int, requestOptions: RequestOptions = .init()) async throws -> Templatification {
        return try await request(
            OperationInfo(service: "Templates", operation: "GetTemplatification", resourceType: "templatification", isMutation: false, projectId: bucketId, resourceId: templatificationId),
            method: "GET",
            path: "/buckets/\(bucketId)/recordings/\(recordingId)/templatifications/\(templatificationId).json",
            retryConfig: Metadata.retryConfig(for: "GetTemplatification"),
            requestOptions: requestOptions
        )
    }

    /// List all templates visible to the current user
    public func list(options: ListTemplateOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Template> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Templates", operation: "ListTemplates", resourceType: "template", isMutation: false),
            path: "/templates.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListTemplates"),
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
    public func listPage(options: ListPageTemplateOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Template> {
        var queryItems: [URLQueryItem] = []
        if let status = options?.status {
            queryItems.append(URLQueryItem(name: "status", value: status))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Templates", operation: "ListTemplates", resourceType: "template", isMutation: false),
            path: "/templates.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListTemplates"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing template
    public func update(templateId: Int, req: UpdateTemplateRequest, requestOptions: RequestOptions = .init()) async throws -> Template {
        return try await request(
            OperationInfo(service: "Templates", operation: "UpdateTemplate", resourceType: "template", isMutation: true, resourceId: templateId),
            method: "PUT",
            path: "/templates/\(templateId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateTemplate"),
            requestOptions: requestOptions
        )
    }
}

extension TemplatesService: TemplatesServiceProtocol {}
