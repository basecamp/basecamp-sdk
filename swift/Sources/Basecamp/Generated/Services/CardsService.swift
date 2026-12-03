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


public final class CardsService: BaseService, @unchecked Sendable {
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

    public func get(cardId: Int, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "GetCard", resourceType: "card", isMutation: false, resourceId: cardId),
            method: "GET",
            path: "/card_tables/cards/\(cardId)",
            retryConfig: Metadata.retryConfig(for: "GetCard"),
            requestOptions: requestOptions
        )
    }

    public func list(columnId: Int, options: ListCardOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Card> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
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

    public func updateVerbatim(cardId: Int, req: UpdateCardRequest, requestOptions: RequestOptions = .init()) async throws -> Card {
        return try await request(
            OperationInfo(service: "Cards", operation: "UpdateCard", resourceType: "card", isMutation: true, resourceId: cardId),
            method: "PUT",
            path: "/card_tables/cards/\(cardId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCard"),
            requestOptions: requestOptions
        )
    }
}
