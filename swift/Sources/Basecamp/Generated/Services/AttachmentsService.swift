// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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
