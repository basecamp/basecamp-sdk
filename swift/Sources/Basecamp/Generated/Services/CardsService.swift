// @generated from OpenAPI spec — do not edit directly
import Foundation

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
    func create(columnId: Int, req: CreateCardRequest) async throws -> Card
    func get(cardId: Int) async throws -> Card
    func list(columnId: Int, options: ListCardOptions?) async throws -> ListResult<Card>
    func listPage(columnId: Int, options: ListPageCardOptions?, continuation: String?) async throws -> Page<Card>
    func move(cardId: Int, req: MoveCardRequest) async throws
    func updateVerbatim(cardId: Int, req: UpdateCardRequest) async throws -> Card
}

extension CardsServiceProtocol {
    public func list(columnId: Int) async throws -> ListResult<Card> {
        return try await list(columnId: columnId, options: nil)
    }
    public func listPage(columnId: Int) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: nil)
    }
    public func listPage(columnId: Int, options: ListPageCardOptions?) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: options, continuation: nil)
    }
    public func listPage(columnId: Int, continuation: String?) async throws -> Page<Card> {
        return try await listPage(columnId: columnId, options: nil, continuation: continuation)
    }
}

extension CardsServiceProtocol where Self: BasecampFake {
    public func create(columnId: Int, req: CreateCardRequest) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "create")
    }
    public func get(cardId: Int) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "get")
    }
    public func list(columnId: Int, options: ListCardOptions?) async throws -> ListResult<Card> {
        throw NotFakedError(service: "CardsService", method: "list")
    }
    public func listPage(columnId: Int, options: ListPageCardOptions?, continuation: String?) async throws -> Page<Card> {
        throw NotFakedError(service: "CardsService", method: "listPage")
    }
    public func move(cardId: Int, req: MoveCardRequest) async throws {
        throw NotFakedError(service: "CardsService", method: "move")
    }
    public func updateVerbatim(cardId: Int, req: UpdateCardRequest) async throws -> Card {
        throw NotFakedError(service: "CardsService", method: "updateVerbatim")
    }
}

public final class CardsService: BaseService, @unchecked Sendable {
    public func create(columnId: Int, req: CreateCardRequest) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "CreateCard", resourceType: "card", isMutation: true, resourceId: columnId),
            method: "POST",
            path: "/card_tables/lists/\(columnId)/cards.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCard")
        )
    }

    public func get(cardId: Int) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "GetCard", resourceType: "card", isMutation: false, resourceId: cardId),
            method: "GET",
            path: "/card_tables/cards/\(cardId)",
            retryConfig: Metadata.retryConfig(for: "GetCard")
        )
    }

    public func list(columnId: Int, options: ListCardOptions? = nil) async throws -> ListResult<Card> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Cards", operation: "ListCards", resourceType: "card", isMutation: false, resourceId: columnId),
            path: "/card_tables/lists/\(columnId)/cards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCards")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(columnId: Int, options: ListPageCardOptions? = nil, continuation: String? = nil) async throws -> Page<Card> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Cards", operation: "ListCards", resourceType: "card", isMutation: false, resourceId: columnId),
            path: "/card_tables/lists/\(columnId)/cards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCards")
        )
    }

    public func move(cardId: Int, req: MoveCardRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Cards", operation: "MoveCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "POST",
            path: "/card_tables/cards/\(cardId)/moves.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "MoveCard")
        )
    }

    public func updateVerbatim(cardId: Int, req: UpdateCardRequest) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "UpdateCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "PUT",
            path: "/card_tables/cards/\(cardId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCard")
        )
    }
}

extension CardsService: CardsServiceProtocol {}
