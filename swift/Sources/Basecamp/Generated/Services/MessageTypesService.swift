// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ListMessageTypeOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


public final class MessageTypesService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateMessageTypeRequest, requestOptions: RequestOptions = .init()) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "CreateMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/categories.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateMessageType"),
            requestOptions: requestOptions
        )
    }

    public func delete(bucketId: Int, typeId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "MessageTypes", operation: "DeleteMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId, resourceId: typeId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            retryConfig: Metadata.retryConfig(for: "DeleteMessageType"),
            requestOptions: requestOptions
        )
    }

    public func get(bucketId: Int, typeId: Int, requestOptions: RequestOptions = .init()) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "GetMessageType", resourceType: "message_type", isMutation: false, projectId: bucketId, resourceId: typeId),
            method: "GET",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            retryConfig: Metadata.retryConfig(for: "GetMessageType"),
            requestOptions: requestOptions
        )
    }

    public func list(bucketId: Int, options: ListMessageTypeOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<MessageType> {
        return try await requestPaginated(
            OperationInfo(service: "MessageTypes", operation: "ListMessageTypes", resourceType: "message_type", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/categories.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMessageTypes"),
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
    public func listPage(bucketId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<MessageType> {
        return try await requestPage(
            OperationInfo(service: "MessageTypes", operation: "ListMessageTypes", resourceType: "message_type", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/categories.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMessageTypes"),
            requestOptions: requestOptions
        )
    }

    public func update(bucketId: Int, typeId: Int, req: UpdateMessageTypeRequest, requestOptions: RequestOptions = .init()) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "UpdateMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId, resourceId: typeId),
            method: "PUT",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMessageType"),
            requestOptions: requestOptions
        )
    }
}
