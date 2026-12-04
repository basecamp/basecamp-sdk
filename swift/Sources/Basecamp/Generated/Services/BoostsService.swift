// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListForEventBoostOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListForEventPageBoostOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListForRecordingBoostOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListForRecordingPageBoostOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


/// The `BoostsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any BoostsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.boosts` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol BoostsServiceProtocol: Sendable {
    func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest) async throws -> Boost
    func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest) async throws -> Boost
    func delete(boostId: Int) async throws
    func get(boostId: Int) async throws -> Boost
    func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions?) async throws -> ListResult<Boost>
    func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, continuation: String?) async throws -> Page<Boost>
    func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?) async throws -> ListResult<Boost>
    func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, continuation: String?) async throws -> Page<Boost>
    func update(boostId: Int, req: UpdateBoostRequest) async throws -> Boost
}

extension BoostsServiceProtocol {
    public func listForEvent(recordingId: Int, eventId: Int) async throws -> ListResult<Boost> {
        return try await listForEvent(recordingId: recordingId, eventId: eventId, options: nil)
    }
    public func listForEventPage(recordingId: Int, eventId: Int) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: nil)
    }
    public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: options, continuation: nil)
    }
    public func listForEventPage(recordingId: Int, eventId: Int, continuation: String?) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: continuation)
    }
    public func listForRecording(recordingId: Int) async throws -> ListResult<Boost> {
        return try await listForRecording(recordingId: recordingId, options: nil)
    }
    public func listForRecordingPage(recordingId: Int) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: nil)
    }
    public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: options, continuation: nil)
    }
    public func listForRecordingPage(recordingId: Int, continuation: String?) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: continuation)
    }
}

extension BoostsServiceProtocol where Self: BasecampFake {
    public func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "createForEvent")
    }
    public func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "createForRecording")
    }
    public func delete(boostId: Int) async throws {
        throw NotFakedError(service: "BoostsService", method: "delete")
    }
    public func get(boostId: Int) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "get")
    }
    public func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions?) async throws -> ListResult<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForEvent")
    }
    public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, continuation: String?) async throws -> Page<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForEventPage")
    }
    public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?) async throws -> ListResult<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForRecording")
    }
    public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, continuation: String?) async throws -> Page<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForRecordingPage")
    }
    public func update(boostId: Int, req: UpdateBoostRequest) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "update")
    }
}

public final class BoostsService: BaseService, @unchecked Sendable {
    public func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "CreateEventBoost", resourceType: "event_boost", isMutation: true, resourceId: eventId),
            method: "POST",
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateEventBoost")
        )
    }

    public func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "CreateRecordingBoost", resourceType: "recording_boost", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/boosts.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateRecordingBoost")
        )
    }

    public func delete(boostId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Boosts", operation: "DeleteBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "DELETE",
            path: "/boosts/\(boostId)",
            retryConfig: Metadata.retryConfig(for: "DeleteBoost")
        )
    }

    public func get(boostId: Int) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "GetBoost", resourceType: "boost", isMutation: false, resourceId: boostId),
            method: "GET",
            path: "/boosts/\(boostId)",
            retryConfig: Metadata.retryConfig(for: "GetBoost")
        )
    }

    public func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions? = nil) async throws -> ListResult<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Boosts", operation: "ListEventBoosts", resourceType: "event_boost", isMutation: false, resourceId: eventId),
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListEventBoosts")
        )
    }

    /// Reads one page of `listForEvent` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions? = nil, continuation: String? = nil) async throws -> Page<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Boosts", operation: "ListEventBoosts", resourceType: "event_boost", isMutation: false, resourceId: eventId),
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListEventBoosts")
        )
    }

    public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions? = nil) async throws -> ListResult<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Boosts", operation: "ListRecordingBoosts", resourceType: "recording_boost", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListRecordingBoosts")
        )
    }

    /// Reads one page of `listForRecording` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions? = nil, continuation: String? = nil) async throws -> Page<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Boosts", operation: "ListRecordingBoosts", resourceType: "recording_boost", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListRecordingBoosts")
        )
    }

    public func update(boostId: Int, req: UpdateBoostRequest) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "UpdateBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "PUT",
            path: "/boosts/\(boostId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateBoost")
        )
    }
}

extension BoostsService: BoostsServiceProtocol {}
