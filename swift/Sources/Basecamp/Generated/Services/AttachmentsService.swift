// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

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
    func createDirectUpload(req: CreateDirectUploadRequest, requestOptions: RequestOptions) async throws -> CreateDirectUploadResponseContent
    func uploadDirectUpload(attachableSgid: String, data: Data, contentType: String, requestOptions: RequestOptions) async throws
    func uploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions) async throws
}

extension AttachmentsServiceProtocol {
    @_alwaysEmitIntoClient public func create(data: Data, contentType: String, name: String) async throws -> CreateAttachmentResponseContent {
        return try await create(data: data, contentType: contentType, name: name, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(body: RequestBody, name: String) async throws -> CreateAttachmentResponseContent {
        return try await create(body: body, name: name, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createDirectUpload(req: CreateDirectUploadRequest) async throws -> CreateDirectUploadResponseContent {
        return try await createDirectUpload(req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uploadDirectUpload(attachableSgid: String, data: Data, contentType: String) async throws {
        try await uploadDirectUpload(attachableSgid: attachableSgid, data: data, contentType: contentType, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func uploadDirectUpload(attachableSgid: String, body: RequestBody) async throws {
        try await uploadDirectUpload(attachableSgid: attachableSgid, body: body, requestOptions: .init())
    }
}

extension AttachmentsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(data: Data, contentType: String, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "create", requirement: "create(data:contentType:name:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(body: RequestBody, name: String, requestOptions: RequestOptions) async throws -> CreateAttachmentResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "create", requirement: "create(body:name:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createDirectUpload(req: CreateDirectUploadRequest, requestOptions: RequestOptions) async throws -> CreateDirectUploadResponseContent {
        throw NotFakedError(service: "AttachmentsService", method: "createDirectUpload", requirement: "createDirectUpload(req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uploadDirectUpload(attachableSgid: String, data: Data, contentType: String, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "AttachmentsService", method: "uploadDirectUpload", requirement: "uploadDirectUpload(attachableSgid:data:contentType:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func uploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "AttachmentsService", method: "uploadDirectUpload", requirement: "uploadDirectUpload(attachableSgid:body:requestOptions:)")
    }
}

public final class AttachmentsService: BaseService, @unchecked Sendable {
    /// Create an attachment (upload a file for embedding).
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

    /// Create an attachment (upload a file for embedding).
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

    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    public func prepareCreate(body: RequestBody, name: String, requestOptions: RequestOptions = .init()) async throws -> PreparedRequest<CreateAttachmentResponseContent> {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await prepare(
            OperationInfo(service: "Attachments", operation: "CreateAttachment", resourceType: "attachment", isMutation: true),
            method: "POST",
            path: "/attachments.json" + queryString(queryItems),
            requestBody: body,
            requestOptions: requestOptions
        )
    }

    /// Create a direct upload: an attachment awaiting its file, with where to send it.
    public func createDirectUpload(req: CreateDirectUploadRequest, requestOptions: RequestOptions = .init()) async throws -> CreateDirectUploadResponseContent {
        return try await request(
            OperationInfo(service: "Attachments", operation: "CreateDirectUpload", resourceType: "direct_upload", isMutation: true),
            method: "POST",
            path: "/attachments/direct_uploads.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateDirectUpload"),
            requestOptions: requestOptions
        )
    }

    /// Upload a direct upload's file.
    public func uploadDirectUpload(attachableSgid: String, data: Data, contentType: String, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Attachments", operation: "UploadDirectUpload", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/attachments/direct_uploads/\(pathSegment(attachableSgid)).json",
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "UploadDirectUpload"),
            requestOptions: requestOptions
        )
    }

    /// Upload a direct upload's file.
    /// Streams the upload from `body` (a file or a stream, opened once per attempt) and reports its progress.
    public func uploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Attachments", operation: "UploadDirectUpload", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/attachments/direct_uploads/\(pathSegment(attachableSgid)).json",
            requestBody: body,
            retryConfig: Metadata.retryConfig(for: "UploadDirectUpload"),
            requestOptions: requestOptions
        )
    }

    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    public func prepareUploadDirectUpload(attachableSgid: String, body: RequestBody, requestOptions: RequestOptions = .init()) async throws -> PreparedRequest<Void> {
        return try await prepareVoid(
            OperationInfo(service: "Attachments", operation: "UploadDirectUpload", resourceType: "resource", isMutation: true),
            method: "PUT",
            path: "/attachments/direct_uploads/\(pathSegment(attachableSgid)).json",
            requestBody: body,
            requestOptions: requestOptions
        )
    }
}

extension AttachmentsService: AttachmentsServiceProtocol {}
