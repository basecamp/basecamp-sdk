// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

/// The `AttachmentsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any AttachmentsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.attachments` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol AttachmentsServiceProtocol: Sendable {
    func create(data: Data, contentType: String, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent
    func create(body: RequestBody, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent
}

extension AttachmentsServiceProtocol {
    public func create(data: Data, contentType: String, name: String) async throws -> CreateAttachmentResponseContent {
        return try await create(data: data, contentType: contentType, name: name, requestOptions: .init())
    }
    public func create(body: RequestBody, name: String) async throws -> CreateAttachmentResponseContent {
        return try await create(body: body, name: name, requestOptions: .init())
    }
}

extension AttachmentsServiceProtocol where Self: BasecampFake {
    public func create(data: Data, contentType: String, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "create", requirement: "create(data:contentType:name:requestOptions:)")
    }
    public func create(body: RequestBody, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "create", requirement: "create(body:name:requestOptions:)")
    }
}

public final class AttachmentsService: BaseService, @unchecked Sendable {
    public func create(data: Data, contentType: String, name: String, requestOptions: RequestOptions = .init()) async throws -> CreateAttachmentResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Attachments", operation: "CreateAttachment", resourceType: "attachment", isMutation: true),
            method: "POST",
            path: "/attachments.json" + queryString(queryItems),
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "CreateAttachment"),
            requestOptions: requestOptions
        )
    }

    /// Streams the upload from `body` (a file or a stream, opened once per attempt) and reports its progress.
    public func create(body: RequestBody, name: String, requestOptions: RequestOptions = .init()) async throws -> CreateAttachmentResponseContent {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Attachments", operation: "CreateAttachment", resourceType: "attachment", isMutation: true),
            method: "POST",
            path: "/attachments.json" + queryString(queryItems),
            requestBody: body,
            retryConfig: Metadata.retryConfig(for: "CreateAttachment"),
            requestOptions: requestOptions
        )
    }
}

extension AttachmentsService: AttachmentsServiceProtocol {}
