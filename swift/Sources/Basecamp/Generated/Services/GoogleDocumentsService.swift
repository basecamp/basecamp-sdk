// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `GoogleDocumentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any GoogleDocumentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.googleDocuments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol GoogleDocumentsServiceProtocol: Sendable {
    func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest) async throws -> GoogleDocument
    func googleDocument(googleDocumentId: Int) async throws -> GoogleDocument
    func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest) async throws -> GoogleDocument
}

extension GoogleDocumentsServiceProtocol where Self: BasecampFake {
    public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "createGoogleDocument")
    }
    public func googleDocument(googleDocumentId: Int) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "googleDocument")
    }
    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "updateGoogleDocument")
    }
}

public final class GoogleDocumentsService: BaseService, @unchecked Sendable {
    public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "CreateGoogleDocument", resourceType: "google_document", isMutation: true, projectId: bucketId, resourceId: vaultId),
            method: "POST",
            path: "/buckets/\(bucketId)/vaults/\(vaultId)/google_documents.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateGoogleDocument")
        )
    }

    public func googleDocument(googleDocumentId: Int) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "GetGoogleDocument", resourceType: "google_document", isMutation: false, resourceId: googleDocumentId),
            method: "GET",
            path: "/google_documents/\(googleDocumentId)",
            retryConfig: Metadata.retryConfig(for: "GetGoogleDocument")
        )
    }

    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "UpdateGoogleDocument", resourceType: "google_document", isMutation: true, resourceId: googleDocumentId),
            method: "PUT",
            path: "/google_documents/\(googleDocumentId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateGoogleDocument")
        )
    }
}

extension GoogleDocumentsService: GoogleDocumentsServiceProtocol {}
