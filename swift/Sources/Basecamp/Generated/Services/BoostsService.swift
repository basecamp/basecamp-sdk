// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class BoostsService: BaseService, @unchecked Sendable {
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

    public func delete(boostId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Boosts", operation: "DeleteBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "DELETE",
            path: "/boosts/\(boostId)",
            retryConfig: Metadata.retryConfig(for: "DeleteBoost"),
            requestOptions: requestOptions
        )
    }

    public func get(boostId: Int, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "GetBoost", resourceType: "boost", isMutation: false, resourceId: boostId),
            method: "GET",
            path: "/boosts/\(boostId)",
            retryConfig: Metadata.retryConfig(for: "GetBoost"),
            requestOptions: requestOptions
        )
    }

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

    public func update(boostId: Int, req: UpdateBoostRequest, requestOptions: RequestOptions = .init()) async throws -> Boost {
        return try await request(
            OperationInfo(service: "Boosts", operation: "UpdateBoost", resourceType: "boost", isMutation: true, resourceId: boostId),
            method: "PUT",
            path: "/boosts/\(boostId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateBoost"),
            requestOptions: requestOptions
        )
    }
}
