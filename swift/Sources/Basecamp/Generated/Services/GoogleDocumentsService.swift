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
    func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument
}

extension GoogleDocumentsServiceProtocol {
    public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await createGoogleDocument(bucketId: bucketId, vaultId: vaultId, req: req, requestOptions: .init())
    }
    public func googleDocument(googleDocumentId: Int) async throws -> GoogleDocument {
        return try await googleDocument(googleDocumentId: googleDocumentId, requestOptions: .init())
    }
    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest) async throws -> GoogleDocument {
        return try await updateGoogleDocument(googleDocumentId: googleDocumentId, req: req, requestOptions: .init())
    }
}

extension GoogleDocumentsServiceProtocol where Self: BasecampFake {
    public func createGoogleDocument(bucketId: Int, vaultId: Int, req: CreateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "createGoogleDocument", requirement: "createGoogleDocument(bucketId:vaultId:req:requestOptions:)")
    }
    public func googleDocument(googleDocumentId: Int, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "googleDocument", requirement: "googleDocument(googleDocumentId:requestOptions:)")
    }
    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions) async throws -> GoogleDocument {
        throw NotFakedError(service: "GoogleDocumentsService", method: "updateGoogleDocument", requirement: "updateGoogleDocument(googleDocumentId:req:requestOptions:)")
    }
}

public final class GoogleDocumentsService: BaseService, @unchecked Sendable {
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

    public func googleDocument(googleDocumentId: Int, requestOptions: RequestOptions = .init()) async throws -> GoogleDocument {
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "GetGoogleDocument", resourceType: "google_document", isMutation: false, resourceId: googleDocumentId),
            method: "GET",
            path: "/google_documents/\(googleDocumentId).json",
            retryConfig: Metadata.retryConfig(for: "GetGoogleDocument"),
            requestOptions: requestOptions
        )
    }

    /// A full replace. Each of these left unset is sent cleared, so the write
    /// clears it on any server (SPEC §18, Explicit Clears): `title` as `""`, `description` as `""`.
    public func updateGoogleDocument(googleDocumentId: Int, req: UpdateGoogleDocumentRequest, requestOptions: RequestOptions = .init()) async throws -> GoogleDocument {
        // Explicit clears (SPEC §18): an unset `title`, `description`
        // is sent cleared, never left off the wire.
        var body = req
        if body.title == nil { body.title = "" }
        if body.description == nil { body.description = "" }
        return try await request(
            OperationInfo(service: "GoogleDocuments", operation: "UpdateGoogleDocument", resourceType: "google_document", isMutation: true, resourceId: googleDocumentId),
            method: "PUT",
            path: "/google_documents/\(googleDocumentId).json",
            body: body,
            retryConfig: Metadata.retryConfig(for: "UpdateGoogleDocument"),
            requestOptions: requestOptions
        )
    }
}

extension GoogleDocumentsService: GoogleDocumentsServiceProtocol {}
