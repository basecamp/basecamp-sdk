// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListMyDraftsDraftOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}


/// The `DraftsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any DraftsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.drafts` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol DraftsServiceProtocol: Sendable {
    func listMyDrafts(options: ListMyDraftsDraftOptions?) async throws -> ListResult<Draft>
}

extension DraftsServiceProtocol {
    public func listMyDrafts() async throws -> ListResult<Draft> {
        return try await listMyDrafts(options: nil)
    }
}

extension DraftsServiceProtocol where Self: BasecampFake {
    public func listMyDrafts(options: ListMyDraftsDraftOptions?) async throws -> ListResult<Draft> {
        throw NotFakedError(service: "DraftsService", method: "listMyDrafts")
    }
}

public final class DraftsService: BaseService, @unchecked Sendable {
    public func listMyDrafts(options: ListMyDraftsDraftOptions? = nil) async throws -> ListResult<Draft> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Drafts", operation: "ListMyDrafts", resourceType: "my_draft", isMutation: false),
            path: "/my/drafts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListMyDrafts")
        )
    }
}

extension DraftsService: DraftsServiceProtocol {}
