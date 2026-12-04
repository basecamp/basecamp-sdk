// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListMessageTypeOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


/// The `MessageTypesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MessageTypesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.messageTypes` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MessageTypesServiceProtocol: Sendable {
    func create(bucketId: Int, req: CreateMessageTypeRequest) async throws -> MessageType
    func delete(bucketId: Int, typeId: Int) async throws
    func get(bucketId: Int, typeId: Int) async throws -> MessageType
    func list(bucketId: Int, options: ListMessageTypeOptions?) async throws -> ListResult<MessageType>
    func listPage(bucketId: Int, continuation: String?) async throws -> Page<MessageType>
    func update(bucketId: Int, typeId: Int, req: UpdateMessageTypeRequest) async throws -> MessageType
}

extension MessageTypesServiceProtocol {
    public func list(bucketId: Int) async throws -> ListResult<MessageType> {
        return try await list(bucketId: bucketId, options: nil)
    }
    public func listPage(bucketId: Int) async throws -> Page<MessageType> {
        return try await listPage(bucketId: bucketId, continuation: nil)
    }
}

extension MessageTypesServiceProtocol where Self: BasecampFake {
    public func create(bucketId: Int, req: CreateMessageTypeRequest) async throws -> MessageType {
        throw NotFakedError(service: "MessageTypesService", method: "create")
    }
    public func delete(bucketId: Int, typeId: Int) async throws {
        throw NotFakedError(service: "MessageTypesService", method: "delete")
    }
    public func get(bucketId: Int, typeId: Int) async throws -> MessageType {
        throw NotFakedError(service: "MessageTypesService", method: "get")
    }
    public func list(bucketId: Int, options: ListMessageTypeOptions?) async throws -> ListResult<MessageType> {
        throw NotFakedError(service: "MessageTypesService", method: "list")
    }
    public func listPage(bucketId: Int, continuation: String?) async throws -> Page<MessageType> {
        throw NotFakedError(service: "MessageTypesService", method: "listPage")
    }
    public func update(bucketId: Int, typeId: Int, req: UpdateMessageTypeRequest) async throws -> MessageType {
        throw NotFakedError(service: "MessageTypesService", method: "update")
    }
}

public final class MessageTypesService: BaseService, @unchecked Sendable {
    public func create(bucketId: Int, req: CreateMessageTypeRequest) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "CreateMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId),
            method: "POST",
            path: "/buckets/\(bucketId)/categories.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateMessageType")
        )
    }

    public func delete(bucketId: Int, typeId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "MessageTypes", operation: "DeleteMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId, resourceId: typeId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            retryConfig: Metadata.retryConfig(for: "DeleteMessageType")
        )
    }

    public func get(bucketId: Int, typeId: Int) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "GetMessageType", resourceType: "message_type", isMutation: false, projectId: bucketId, resourceId: typeId),
            method: "GET",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            retryConfig: Metadata.retryConfig(for: "GetMessageType")
        )
    }

    public func list(bucketId: Int, options: ListMessageTypeOptions? = nil) async throws -> ListResult<MessageType> {
        return try await requestPaginated(
            OperationInfo(service: "MessageTypes", operation: "ListMessageTypes", resourceType: "message_type", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/categories.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListMessageTypes")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(bucketId: Int, continuation: String? = nil) async throws -> Page<MessageType> {
        return try await requestPage(
            OperationInfo(service: "MessageTypes", operation: "ListMessageTypes", resourceType: "message_type", isMutation: false, projectId: bucketId),
            path: "/buckets/\(bucketId)/categories.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMessageTypes")
        )
    }

    public func update(bucketId: Int, typeId: Int, req: UpdateMessageTypeRequest) async throws -> MessageType {
        return try await request(
            OperationInfo(service: "MessageTypes", operation: "UpdateMessageType", resourceType: "message_type", isMutation: true, projectId: bucketId, resourceId: typeId),
            method: "PUT",
            path: "/buckets/\(bucketId)/categories/\(typeId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMessageType")
        )
    }
}

extension MessageTypesService: MessageTypesServiceProtocol {}
