// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct ListDocumentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageDocumentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `DocumentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any DocumentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.documents` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol DocumentsServiceProtocol: Sendable {
    func create(vaultId: Int, req: CreateDocumentRequest, requestOptions: RequestOptions) async throws -> Document
    func get(documentId: Int, requestOptions: RequestOptions) async throws -> Document
    func list(vaultId: Int, options: ListDocumentOptions?, requestOptions: RequestOptions) async throws -> ListResult<Document>
    func listPage(vaultId: Int, options: ListPageDocumentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Document>
    func replace(documentId: Int, req: ReplaceDocumentRequest, requestOptions: RequestOptions) async throws -> Document
}

extension DocumentsServiceProtocol {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateDocumentRequest) async throws -> Document {
        return try await create(vaultId: vaultId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(documentId: Int) async throws -> Document {
        return try await get(documentId: documentId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int) async throws -> ListResult<Document> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListDocumentOptions?) async throws -> ListResult<Document> {
        return try await list(vaultId: vaultId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, requestOptions: RequestOptions) async throws -> ListResult<Document> {
        return try await list(vaultId: vaultId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageDocumentOptions?) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageDocumentOptions?, continuation: String?) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, requestOptions: RequestOptions) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageDocumentOptions?, requestOptions: RequestOptions) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func replace(documentId: Int, req: ReplaceDocumentRequest) async throws -> Document {
        return try await replace(documentId: documentId, req: req, requestOptions: .init())
    }
}

extension DocumentsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(vaultId: Int, req: CreateDocumentRequest, requestOptions: RequestOptions) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "create", requirement: "create(vaultId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(documentId: Int, requestOptions: RequestOptions) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "get", requirement: "get(documentId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(vaultId: Int, options: ListDocumentOptions?, requestOptions: RequestOptions) async throws -> ListResult<Document> {
        throw NotFakedError(service: "DocumentsService", method: "list", requirement: "list(vaultId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(vaultId: Int, options: ListPageDocumentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Document> {
        throw NotFakedError(service: "DocumentsService", method: "listPage", requirement: "listPage(vaultId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func replace(documentId: Int, req: ReplaceDocumentRequest, requestOptions: RequestOptions) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "replace", requirement: "replace(documentId:req:requestOptions:)")
    }
}

public final class DocumentsService: BaseService, @unchecked Sendable {
    /// Create a new document in a vault
    public func create(vaultId: Int, req: CreateDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "CreateDocument", resourceType: "document", isMutation: true, resourceId: vaultId),
            method: "POST",
            path: "/vaults/\(vaultId)/documents.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDocument"),
            requestOptions: requestOptions
        )
    }

    /// Get a single document by id
    public func get(documentId: Int, requestOptions: RequestOptions = .init()) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "GetDocument", resourceType: "document", isMutation: false, resourceId: documentId),
            method: "GET",
            path: "/documents/\(documentId).json",
            retryConfig: Metadata.retryConfig(for: "GetDocument"),
            requestOptions: requestOptions
        )
    }

    /// List documents in a vault
    public func list(vaultId: Int, options: ListDocumentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Document> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Documents", operation: "ListDocuments", resourceType: "document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListDocuments"),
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
    public func listPage(vaultId: Int, options: ListPageDocumentOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Document> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Documents", operation: "ListDocuments", resourceType: "document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListDocuments"),
            requestOptions: requestOptions
        )
    }

    /// Replace a document with a new complete representation.
    ///
    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `title` as `""`, `content` as `""`.
    /// A request with no member set is sent as is.
    public func replace(documentId: Int, req: ReplaceDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> Document {
        // Explicit clears (SPEC §18): an unset `title`, `content`
        // is sent cleared, never left off the wire.
        var body = req
        if req.content != nil || req.title != nil {
            if body.title == nil { body.title = "" }
            if body.content == nil { body.content = "" }
        }
        return try await request(
            OperationInfo(service: "Documents", operation: "ReplaceDocument", resourceType: "document", isMutation: true, resourceId: documentId),
            method: "PUT",
            path: "/documents/\(documentId).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "ReplaceDocument"),
            requestOptions: requestOptions
        )
    }

    /// `replace` sending exactly the members `req` sets: no explicit
    /// clears and no required member (SPEC §18, Explicit Clears). Basecamp keeps
    /// what the body leaves out. Internal: the service's composites send through it.
    func replacePartial(documentId: Int, req: ReplaceDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "ReplaceDocument", resourceType: "document", isMutation: true, resourceId: documentId),
            method: "PUT",
            path: "/documents/\(documentId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceDocument"),
            requestOptions: requestOptions
        )
    }
}

extension DocumentsService: DocumentsServiceProtocol {}
