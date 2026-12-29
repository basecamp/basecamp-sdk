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

public struct ListGoogleDocumentsGoogleDocumentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListGoogleDocumentsPageGoogleDocumentOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `GoogleDocumentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any GoogleDocumentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.googleDocuments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol GoogleDocumentsServiceProtocol: Sendable {
    func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument
    func googleDocument(googleDocumentId: Int, requestOptions: RequestOptions) async throws -> GoogleDocument
    func listGoogleDocuments(vaultId: Int, options: ListGoogleDocumentsGoogleDocumentOptions?, requestOptions: RequestOptions) async throws -> ListResult<GoogleDocument>
    func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GoogleDocument>
    func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument
}

extension GoogleDocumentsServiceProtocol {
    @_alwaysEmitIntoClient public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await createGoogleDocument(bucketId: bucketId, vaultId: vaultId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func googleDocument(googleDocumentId: Int) async throws -> GoogleDocument {
        return try await googleDocument(googleDocumentId: googleDocumentId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocuments(vaultId: Int) async throws -> ListResult<GoogleDocument> {
        return try await listGoogleDocuments(vaultId: vaultId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocuments(vaultId: Int, options: ListGoogleDocumentsGoogleDocumentOptions?) async throws -> ListResult<GoogleDocument> {
        return try await listGoogleDocuments(vaultId: vaultId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocuments(vaultId: Int, requestOptions: RequestOptions) async throws -> ListResult<GoogleDocument> {
        return try await listGoogleDocuments(vaultId: vaultId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions?) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, continuation: String?) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions?, continuation: String?) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, requestOptions: RequestOptions) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions?, requestOptions: RequestOptions) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GoogleDocument> {
        return try await listGoogleDocumentsPage(vaultId: vaultId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await updateGoogleDocument(googleDocumentId: googleDocumentId, req: req, requestOptions: .init())
    }
}

extension GoogleDocumentsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "createGoogleDocument", requirement: "createGoogleDocument(bucketId:vaultId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func googleDocument(googleDocumentId: Int, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "googleDocument", requirement: "googleDocument(googleDocumentId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGoogleDocuments(vaultId: Int, options: ListGoogleDocumentsGoogleDocumentOptions?, requestOptions: RequestOptions) async throws -> ListResult<GoogleDocument> {
        throw NotFakedError(service: "GoogleDocumentsService", method: "listGoogleDocuments", requirement: "listGoogleDocuments(vaultId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<GoogleDocument> {
        throw NotFakedError(service: "GoogleDocumentsService", method: "listGoogleDocumentsPage", requirement: "listGoogleDocumentsPage(vaultId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "updateGoogleDocument", requirement: "updateGoogleDocument(googleDocumentId:req:requestOptions:)")
    }
}

public final class GoogleDocumentsService: BaseService, @unchecked Sendable {
    /// Create a new Google document in a vault.
    public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "CreateGoogleDocument", resourceType: "google_document", isMutation: true, projectId: bucketId, resourceId: vaultId),
            method: "POST",
            path: "/buckets/\(bucketId)/vaults/\(vaultId)/google_documents.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateGoogleDocument"),
            requestOptions: requestOptions
        )
    }

    /// Get a single Google document by id
    public func googleDocument(googleDocumentId: Int, requestOptions: RequestOptions = .init()) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "GetGoogleDocument", resourceType: "google_document", isMutation: false, resourceId: googleDocumentId),
            method: "GET",
            path: "/google_documents/\(googleDocumentId).json",
            retryConfig: Metadata.retryConfig(for: "GetGoogleDocument"),
            requestOptions: requestOptions
        )
    }

    /// List Google documents in a vault
    public func listGoogleDocuments(vaultId: Int, options: ListGoogleDocumentsGoogleDocumentOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<GoogleDocument> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "GoogleDocuments", operation: "ListGoogleDocuments", resourceType: "google_document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/google_documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListGoogleDocuments"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listGoogleDocuments` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listGoogleDocumentsPage(vaultId: Int, options: ListGoogleDocumentsPageGoogleDocumentOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<GoogleDocument> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "GoogleDocuments", operation: "ListGoogleDocuments", resourceType: "google_document", isMutation: false, resourceId: vaultId),
            path: "/vaults/\(vaultId)/google_documents.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListGoogleDocuments"),
            requestOptions: requestOptions
        )
    }

    /// Update a Google document.
    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "UpdateGoogleDocument", resourceType: "google_document", isMutation: true, resourceId: googleDocumentId),
            method: "PUT",
            path: "/google_documents/\(googleDocumentId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateGoogleDocument"),
            requestOptions: requestOptions
        )
    }
}

extension GoogleDocumentsService: GoogleDocumentsServiceProtocol {}
