// @generated from OpenAPI spec — do not edit directly
import Foundation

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
    func create(vaultId: Int, req: CreateDocumentRequest) async throws -> Document
    func get(documentId: Int) async throws -> Document
    func list(vaultId: Int, options: ListDocumentOptions?) async throws -> ListResult<Document>
    func listPage(vaultId: Int, options: ListPageDocumentOptions?, continuation: String?) async throws -> Page<Document>
    func replace(documentId: Int, req: ReplaceDocumentRequest) async throws -> Document
}

extension DocumentsServiceProtocol {
    public func list(vaultId: Int) async throws -> ListResult<Document> {
        return try await list(vaultId: vaultId, options: nil)
    }
    public func listPage(vaultId: Int) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: nil)
    }
    public func listPage(vaultId: Int, options: ListPageDocumentOptions?) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: options, continuation: nil)
    }
    public func listPage(vaultId: Int, continuation: String?) async throws -> Page<Document> {
        return try await listPage(vaultId: vaultId, options: nil, continuation: continuation)
    }
}

extension DocumentsServiceProtocol where Self: BasecampFake {
    public func create(vaultId: Int, req: CreateDocumentRequest) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "create")
    }
    public func get(documentId: Int) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "get")
    }
    public func list(vaultId: Int, options: ListDocumentOptions?) async throws -> ListResult<Document> {
        throw NotFakedError(service: "DocumentsService", method: "list")
    }
    public func listPage(vaultId: Int, options: ListPageDocumentOptions?, continuation: String?) async throws -> Page<Document> {
        throw NotFakedError(service: "DocumentsService", method: "listPage")
    }
    public func replace(documentId: Int, req: ReplaceDocumentRequest) async throws -> Document {
        throw NotFakedError(service: "DocumentsService", method: "replace")
    }
}

public final class DocumentsService: BaseService, @unchecked Sendable {
    public func create(vaultId: Int, req: CreateDocumentRequest) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "CreateDocument", resourceType: "document", isMutation: true, resourceId: vaultId),
            method: "POST",
            path: "/vaults/\(vaultId)/documents.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDocument")
        )
    }

    public func get(documentId: Int) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "GetDocument", resourceType: "document", isMutation: false, resourceId: documentId),
            method: "GET",
            path: "/documents/\(documentId)",
            retryConfig: Metadata.retryConfig(for: "GetDocument")
        )
    }

    public func list(vaultId: Int, options: ListDocumentOptions? = nil) async throws -> ListResult<Document> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Documents", operation: "ListDocuments", resourceType: "document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListDocuments")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(vaultId: Int, options: ListPageDocumentOptions? = nil, continuation: String? = nil) async throws -> Page<Document> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Documents", operation: "ListDocuments", resourceType: "document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListDocuments")
        )
    }

    public func replace(documentId: Int, req: ReplaceDocumentRequest) async throws -> Document {
        return try await request(
            OperationInfo(service: "Documents", operation: "ReplaceDocument", resourceType: "document", isMutation: true, resourceId: documentId),
            method: "PUT",
            path: "/documents/\(documentId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "ReplaceDocument")
        )
    }
}

extension DocumentsService: DocumentsServiceProtocol {}
