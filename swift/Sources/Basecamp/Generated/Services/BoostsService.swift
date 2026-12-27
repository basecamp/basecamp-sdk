// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedBoost
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingType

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
    func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest, requestOptions: RequestOptions) async throws -> Boost
    func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest, requestOptions: RequestOptions) async throws -> Boost
    func delete(boostId: Int, requestOptions: RequestOptions) async throws
    func get(boostId: Int, requestOptions: RequestOptions) async throws -> Boost
    func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions?, requestOptions: RequestOptions) async throws -> ListResult<Boost>
    func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost>
    func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?, requestOptions: RequestOptions) async throws -> ListResult<Boost>
    func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost>
    func update(boostId: Int, req: UpdateBoostRequest, requestOptions: RequestOptions) async throws -> Boost
}

extension BoostsServiceProtocol {
    @_alwaysEmitIntoClient public func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest) async throws -> Boost {
        return try await createForEvent(recordingId: recordingId, eventId: eventId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest) async throws -> Boost {
        return try await createForRecording(recordingId: recordingId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func delete(boostId: Int) async throws {
        try await delete(boostId: boostId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(boostId: Int) async throws -> Boost {
        return try await get(boostId: boostId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEvent(recordingId: Int, eventId: Int) async throws -> ListResult<Boost> {
        return try await listForEvent(recordingId: recordingId, eventId: eventId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions?) async throws -> ListResult<Boost> {
        return try await listForEvent(recordingId: recordingId, eventId: eventId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEvent(recordingId: Int, eventId: Int, requestOptions: RequestOptions) async throws -> ListResult<Boost> {
        return try await listForEvent(recordingId: recordingId, eventId: eventId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, continuation: String?) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, continuation: String?) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForEventPage(recordingId: recordingId, eventId: eventId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForRecording(recordingId: Int) async throws -> ListResult<Boost> {
        return try await listForRecording(recordingId: recordingId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?) async throws -> ListResult<Boost> {
        return try await listForRecording(recordingId: recordingId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecording(recordingId: Int, requestOptions: RequestOptions) async throws -> ListResult<Boost> {
        return try await listForRecording(recordingId: recordingId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, continuation: String?) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, continuation: String?) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        return try await listForRecordingPage(recordingId: recordingId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func update(boostId: Int, req: UpdateBoostRequest) async throws -> Boost {
        return try await update(boostId: boostId, req: req, requestOptions: .init())
    }
}

extension BoostsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest, requestOptions: RequestOptions) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "createForEvent", requirement: "createForEvent(recordingId:eventId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest, requestOptions: RequestOptions) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "createForRecording", requirement: "createForRecording(recordingId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func delete(boostId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "BoostsService", method: "delete", requirement: "delete(boostId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(boostId: Int, requestOptions: RequestOptions) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "get", requirement: "get(boostId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions?, requestOptions: RequestOptions) async throws -> ListResult<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForEvent", requirement: "listForEvent(recordingId:eventId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForEventPage", requirement: "listForEventPage(recordingId:eventId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions?, requestOptions: RequestOptions) async throws -> ListResult<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForRecording", requirement: "listForRecording(recordingId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Boost> {
        throw NotFakedError(service: "BoostsService", method: "listForRecordingPage", requirement: "listForRecordingPage(recordingId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func update(boostId: Int, req: UpdateBoostRequest, requestOptions: RequestOptions) async throws -> Boost {
        throw NotFakedError(service: "BoostsService", method: "update", requirement: "update(boostId:req:requestOptions:)")
    }
}

public final class BoostsService: BaseService, @unchecked Sendable {
    /// Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
    public func createForEvent(recordingId: Int, eventId: Int, req: CreateEventBoostRequest, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "CreateEventBoost", resourceType: "event_boost", isMutation: true, resourceId: eventId),
            method: "POST",
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateEventBoost"),
            requestOptions: requestOptions
        )
    }

    /// Create a boost on a recording
    public func createForRecording(recordingId: Int, req: CreateRecordingBoostRequest, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "CreateRecordingBoost", resourceType: "recording_boost", isMutation: true, resourceId: recordingId),
            method: "POST",
            path: "/recordings/\(recordingId)/boosts.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateRecordingBoost"),
            requestOptions: requestOptions
        )
    }

    /// Delete a boost
    public func delete(boostId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Boosts", operation: "DeleteBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "DELETE",
            path: "/boosts/\(boostId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteBoost"),
            requestOptions: requestOptions
        )
    }

    /// Get a single boost
    public func get(boostId: Int, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "GetBoost", resourceType: "boost", isMutation: false, resourceId: boostId),
            method: "GET",
            path: "/boosts/\(boostId).json",
            retryConfig: Metadata.retryConfig(for: "GetBoost"),
            requestOptions: requestOptions
        )
    }

    /// List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
    public func listForEvent(recordingId: Int, eventId: Int, options: ListForEventBoostOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Boosts", operation: "ListEventBoosts", resourceType: "event_boost", isMutation: false, resourceId: eventId),
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListEventBoosts"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listForEvent` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForEventPage(recordingId: Int, eventId: Int, options: ListForEventPageBoostOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Boosts", operation: "ListEventBoosts", resourceType: "event_boost", isMutation: false, resourceId: eventId),
            path: "/recordings/\(recordingId)/events/\(eventId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListEventBoosts"),
            requestOptions: requestOptions
        )
    }

    /// List boosts on a recording
    public func listForRecording(recordingId: Int, options: ListForRecordingBoostOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Boosts", operation: "ListRecordingBoosts", resourceType: "recording_boost", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListRecordingBoosts"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listForRecording` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listForRecordingPage(recordingId: Int, options: ListForRecordingPageBoostOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Boost> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Boosts", operation: "ListRecordingBoosts", resourceType: "recording_boost", isMutation: false, resourceId: recordingId),
            path: "/recordings/\(recordingId)/boosts.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListRecordingBoosts"),
            requestOptions: requestOptions
        )
    }

    /// Replace the content of a boost.
    public func update(boostId: Int, req: UpdateBoostRequest, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "UpdateBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "PUT",
            path: "/boosts/\(boostId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateBoost"),
            requestOptions: requestOptions
        )
    }
}

extension BoostsService: BoostsServiceProtocol {}
