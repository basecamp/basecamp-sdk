// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct ListCardOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageCardOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `CardsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CardsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.cards` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CardsServiceProtocol: Sendable {
    func assign(cardId: Int, req: AssignCardRequest, requestOptions: RequestOptions) async throws -> Card
    func create(columnId: Int, req: CreateCardRequest, requestOptions: RequestOptions) async throws -> Card
    func get(cardId: Int, requestOptions: RequestOptions) async throws -> Card
    func list(columnId: Int, options: ListCardOptions?, requestOptions: RequestOptions) async throws -> ListResult<Card>
    func listPage(columnId: Int, options: ListPageCardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Card>
    func move(cardId: Int, req: MoveCardRequest, requestOptions: RequestOptions) async throws
    func updateVerbatim(cardId: Int, req: UpdateCardRequest, requestOptions: RequestOptions) async throws -> Card
}

extension CardsServiceProtocol {
    @_alwaysEmitIntoClient public func assign(cardId: Int, req: AssignCardRequest) async throws -> Card {
        return try await assign(cardId: cardId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func create(columnId: Int, req: CreateCardRequest) async throws -> Card {
        return try await create(columnId: columnId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(cardId: Int) async throws -> Card {
        return try await get(cardId: cardId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(columnId: Int) async throws -> ListResult<Card> {
        return try await list(columnId: columnId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(columnId: Int, options: ListCardOptions?) async throws -> ListResult<Card> {
        return try await list(columnId: columnId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(columnId: Int, requestOptions: RequestOptions) async throws -> ListResult<Card> {
        return try await list(columnId: columnId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, options: ListPageCardOptions?) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, continuation: String?) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, options: ListPageCardOptions?, continuation: String?) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, requestOptions: RequestOptions) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, options: ListPageCardOptions?, requestOptions: RequestOptions) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func move(cardId: Int, req: MoveCardRequest) async throws {
        try await move(cardId: cardId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateVerbatim(cardId: Int, req: UpdateCardRequest) async throws -> Card {
        return try await updateVerbatim(cardId: cardId, req: req, requestOptions: .init())
    }
}

extension CardsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func assign(cardId: Int, req: AssignCardRequest, requestOptions: RequestOptions) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "assign", requirement: "assign(cardId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func create(columnId: Int, req: CreateCardRequest, requestOptions: RequestOptions) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "create", requirement: "create(columnId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(cardId: Int, requestOptions: RequestOptions) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "get", requirement: "get(cardId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(columnId: Int, options: ListCardOptions?, requestOptions: RequestOptions) async throws -> ListResult<Card> {
        throw NotFakedError(service: "CardsService", method: "list", requirement: "list(columnId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(columnId: Int, options: ListPageCardOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Card> {
        throw NotFakedError(service: "CardsService", method: "listPage", requirement: "listPage(columnId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func move(cardId: Int, req: MoveCardRequest, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CardsService", method: "move", requirement: "move(cardId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateVerbatim(cardId: Int, req: UpdateCardRequest, requestOptions: RequestOptions) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "updateVerbatim", requirement: "updateVerbatim(cardId:req:requestOptions:)")
    }
}

public final class CardsService: BaseService, @unchecked Sendable {
    /// Assign a card to one person, replacing its assignees and notifying the new one.
    public func assign(cardId: Int, req: AssignCardRequest, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "AssignCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/assignments.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "AssignCard"),
            requestOptions: requestOptions
        )
    }

    /// Create a card in a column
    public func create(columnId: Int, req: CreateCardRequest, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "CreateCard", resourceType: "card", isMutation: true, resourceId: columnId),
            method: "POST",
            path: "/card_tables/lists/\(columnId)/cards.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCard"),
            requestOptions: requestOptions
        )
    }

    /// Get a card by ID
    public func get(cardId: Int, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "GetCard", resourceType: "card", isMutation: false, resourceId: cardId),
            method: "GET",
            path: "/card_tables/cards/\(cardId).json",
            retryConfig: Metadata.retryConfig(for: "GetCard"),
            requestOptions: requestOptions
        )
    }

    /// List cards in a column
    public func list(columnId: Int, options: ListCardOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Card> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Cards", operation: "ListCards", resourceType: "card", isMutation: false, resourceId: columnId),
            path: "/card_tables/lists/\(columnId)/cards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCards"),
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
    public func listPage(columnId: Int, options: ListPageCardOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Card> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Cards", operation: "ListCards", resourceType: "card", isMutation: false, resourceId: columnId),
            path: "/card_tables/lists/\(columnId)/cards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCards"),
            requestOptions: requestOptions
        )
    }

    /// Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
    public func move(cardId: Int, req: MoveCardRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Cards", operation: "MoveCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveCard"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing card
    public func updateVerbatim(cardId: Int, req: UpdateCardRequest, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "UpdateCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "PUT",
            path: "/card_tables/cards/\(cardId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCard"),
            requestOptions: requestOptions
        )
    }
}

extension CardsService: CardsServiceProtocol {}
