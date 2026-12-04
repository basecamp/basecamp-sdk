// @generated from OpenAPI spec — do not edit directly
import Foundation

/// The `AttachmentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any AttachmentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.attachments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol AttachmentsServiceProtocol: Sendable {
    func create(data: Data, contentType: String, name: String) async throws -> CreateAttachmentResponseContent
}

extension AttachmentsServiceProtocol where Self: BasecampFake {
    public func create(data: Data, contentType: String, name: String) async throws -> CreateAttachmentResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "create")
    }
}

public final class AttachmentsService: BaseService, @unchecked Sendable {
    public func create(data: Data, contentType: String, name: String) async throws -> CreateAttachmentResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Attachments", operation: "CreateAttachment", resourceType: "attachment", isMutation: true),
            method: "POST",
            path: "/attachments.json" + queryString(queryItems),
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "CreateAttachment")
        )
    }
}

extension AttachmentsService: AttachmentsServiceProtocol {}
