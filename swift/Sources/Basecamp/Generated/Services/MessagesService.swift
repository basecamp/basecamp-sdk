// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct ListMessageOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageMessageOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}


/// The `MessagesService` surface as a protocol, for injecting a test double.
///
/// Depend on `any MessagesServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.messages` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol MessagesServiceProtocol: Sendable {
    func create(boardId: Int, req: CreateMessageRequest, requestOptions: RequestOptions) async throws -> Message
    func get(messageId: Int, requestOptions: RequestOptions) async throws -> Message
    func list(boardId: Int, options: ListMessageOptions?, requestOptions: RequestOptions) async throws -> ListResult<Message>
    func listPage(boardId: Int, options: ListPageMessageOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Message>
    func pin(messageId: Int, requestOptions: RequestOptions) async throws
    func unpin(messageId: Int, requestOptions: RequestOptions) async throws
    func update(messageId: Int, req: UpdateMessageRequest, requestOptions: RequestOptions) async throws -> Message
}

extension MessagesServiceProtocol {
    @_alwaysEmitIntoClient public func create(boardId: Int, req: CreateMessageRequest) async throws -> Message {
        return try await create(boardId: boardId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(messageId: Int) async throws -> Message {
        return try await get(messageId: messageId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(boardId: Int) async throws -> ListResult<Message> {
        return try await list(boardId: boardId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(boardId: Int, options: ListMessageOptions?) async throws -> ListResult<Message> {
        return try await list(boardId: boardId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(boardId: Int, requestOptions: RequestOptions) async throws -> ListResult<Message> {
        return try await list(boardId: boardId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, options: ListPageMessageOptions?) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, continuation: String?) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, options: ListPageMessageOptions?, continuation: String?) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, requestOptions: RequestOptions) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, options: ListPageMessageOptions?, requestOptions: RequestOptions) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Message> {
        return try await listPage(boardId: boardId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func pin(messageId: Int) async throws {
        try await pin(messageId: messageId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func unpin(messageId: Int) async throws {
        try await unpin(messageId: messageId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func update(messageId: Int, req: UpdateMessageRequest) async throws -> Message {
        return try await update(messageId: messageId, req: req, requestOptions: .init())
    }
}

extension MessagesServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func create(boardId: Int, req: CreateMessageRequest, requestOptions: RequestOptions) async throws -> Message {
        throw NotFakedError(service: "MessagesService", method: "create", requirement: "create(boardId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(messageId: Int, requestOptions: RequestOptions) async throws -> Message {
        throw NotFakedError(service: "MessagesService", method: "get", requirement: "get(messageId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(boardId: Int, options: ListMessageOptions?, requestOptions: RequestOptions) async throws -> ListResult<Message> {
        throw NotFakedError(service: "MessagesService", method: "list", requirement: "list(boardId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(boardId: Int, options: ListPageMessageOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Message> {
        throw NotFakedError(service: "MessagesService", method: "listPage", requirement: "listPage(boardId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func pin(messageId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MessagesService", method: "pin", requirement: "pin(messageId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func unpin(messageId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "MessagesService", method: "unpin", requirement: "unpin(messageId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(messageId: Int, req: UpdateMessageRequest, requestOptions: RequestOptions) async throws -> Message {
        throw NotFakedError(service: "MessagesService", method: "update", requirement: "update(messageId:req:requestOptions:)")
    }
}

public final class MessagesService: BaseService, @unchecked Sendable {
    /// Create a new message on a message board
    public func create(boardId: Int, req: CreateMessageRequest, requestOptions: RequestOptions = .init()) async throws -> Message {
        return try await request(
            OperationInfo(service: "Messages", operation: "CreateMessage", resourceType: "message", isMutation: true, resourceId: boardId),
            method: "POST",
            path: "/message_boards/\(boardId)/messages.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateMessage"),
            requestOptions: requestOptions
        )
    }

    /// Get a single message by id
    public func get(messageId: Int, requestOptions: RequestOptions = .init()) async throws -> Message {
        return try await request(
            OperationInfo(service: "Messages", operation: "GetMessage", resourceType: "message", isMutation: false, resourceId: messageId),
            method: "GET",
            path: "/messages/\(messageId).json",
            retryConfig: Metadata.retryConfig(for: "GetMessage"),
            requestOptions: requestOptions
        )
    }

    /// List messages on a message board
    public func list(boardId: Int, options: ListMessageOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Message> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Messages", operation: "ListMessages", resourceType: "message", isMutation: false, resourceId: boardId),
            path: "/message_boards/\(boardId)/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMessages"),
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
    public func listPage(boardId: Int, options: ListPageMessageOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Message> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Messages", operation: "ListMessages", resourceType: "message", isMutation: false, resourceId: boardId),
            path: "/message_boards/\(boardId)/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListMessages"),
            requestOptions: requestOptions
        )
    }

    /// Pin a message to the top of the message board
    public func pin(messageId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Messages", operation: "PinMessage", resourceType: "message", isMutation: true, resourceId: messageId),
            method: "POST",
            path: "/recordings/\(messageId)/pin.json",
            retryConfig: Metadata.retryConfig(for: "PinMessage"),
            requestOptions: requestOptions
        )
    }

    /// Unpin a message from the message board
    public func unpin(messageId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Messages", operation: "UnpinMessage", resourceType: "message", isMutation: true, resourceId: messageId),
            method: "DELETE",
            path: "/recordings/\(messageId)/pin.json",
            retryConfig: Metadata.retryConfig(for: "UnpinMessage"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing message
    public func update(messageId: Int, req: UpdateMessageRequest, requestOptions: RequestOptions = .init()) async throws -> Message {
        return try await request(
            OperationInfo(service: "Messages", operation: "UpdateMessage", resourceType: "message", isMutation: true, resourceId: messageId),
            method: "PUT",
            path: "/messages/\(messageId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateMessage"),
            requestOptions: requestOptions
        )
    }
}

extension MessagesService: MessagesServiceProtocol {}
