// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListEventOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageEventOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `EventsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any EventsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.events` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol EventsServiceProtocol: Sendable {
    func list(recordingId: Int, options: ListEventOptions?) async throws -> ListResult<Event>
    func listPage(recordingId: Int, options: ListPageEventOptions?, continuation: String?) async throws -> Page<Event>
}

extension EventsServiceProtocol {
    public func list(recordingId: Int) async throws -> ListResult<Event> {
        return try await list(recordingId: recordingId, options: nil)
    }
    public func listPage(recordingId: Int) async throws -> Page<Event> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: nil)
    }
    public func listPage(recordingId: Int, options: ListPageEventOptions?) async throws -> Page<Event> {
        return try await listPage(recordingId: recordingId, options: options, continuation: nil)
    }
    public func listPage(recordingId: Int, continuation: String?) async throws -> Page<Event> {
        return try await listPage(recordingId: recordingId, options: nil, continuation: continuation)
    }
}

extension EventsServiceProtocol where Self: BasecampFake {
    public func list(recordingId: Int, options: ListEventOptions?) async throws -> ListResult<Event> {
        throw NotFakedError(service: "EventsService", method: "list")
    }
    public func listPage(recordingId: Int, options: ListPageEventOptions?, continuation: String?) async throws -> Page<Event> {
        throw NotFakedError(service: "EventsService", method: "listPage")
    }
}

public final class EventsService: BaseService, @unchecked Sendable {
    public func list(recordingId: Int, options: ListEventOptions? = nil) async throws -> ListResult<Event> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Events", operation: "ListEvents", resourceType: "event", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/events.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListEvents")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(recordingId: Int, options: ListPageEventOptions? = nil, continuation: String? = nil) async throws -> Page<Event> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Events", operation: "ListEvents", resourceType: "event", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/events.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListEvents")
        )
    }
}

extension EventsService: EventsServiceProtocol {}
