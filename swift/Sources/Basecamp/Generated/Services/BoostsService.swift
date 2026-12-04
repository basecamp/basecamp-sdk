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

public struct ListForRecordingBoostOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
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
    func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?) async throws -> ListResult<Boost>
    func update(boostId: Int, req: UpdateBoostRequest) async throws -> Boost
}

extension BoostsServiceProtocol {
    public func listForEvent(recordingId: Int, eventId: Int) async throws -> ListResult<Boost> {
        return try await listForEvent(recordingId: recordingId, eventId: eventId, options: nil)
    }
    public func listForRecording(recordingId: Int) async throws -> ListResult<Boost> {
        return try await listForRecording(recordingId: recordingId, options: nil)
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
    public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?) async throws -> ListResult<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForRecording")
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
        if let page = options?.page {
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

    public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions? = nil) async throws -> ListResult<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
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
