// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct PollEventsEventFeedOptions: Sendable {
    /// Entry point: a decimal event id (start after it; `0` replays served history back to the epoch), or the literal `now` (skip history). Mutually exclusive with `position` in practice; omit both to enter at the present.
    public var since: String?
    /// Resume token from a previous page's `position`. Opaque and signed; never constructed or parsed client-side.
    public var position: String?
    /// Comma-separated event types from the catalog (e.g. `message.created,comment.created`).
    public var types: String?
    /// Comma-separated bucket (project) ids, at most 100.
    public var buckets: String?
    /// Comma-separated creator person ids, at most 100.
    public var creators: String?
    /// Comma-separated effective-performer ids (the agent on a delegated action, else the creator), at most 100. The literal `self` means the request's own effective actor and is resolved server-side before filtering.
    public var performers: String?
    /// Comma-separated effective-performer ids to exclude, at most 100; `self` as on `performers`. `exclude_performers=self` is the loop guard for an agent that acts on what it hears.
    public var excludePerformers: String?
    /// Comma-separated actor kinds: `agent`, `person`, or both. A filter, not a default — agent activity is real account activity.
    public var actorTypes: String?

    public init(
        since: String? = nil,
        position: String? = nil,
        types: String? = nil,
        buckets: String? = nil,
        creators: String? = nil,
        performers: String? = nil,
        excludePerformers: String? = nil,
        actorTypes: String? = nil
    ) {
        self.since = since
        self.position = position
        self.types = types
        self.buckets = buckets
        self.creators = creators
        self.performers = performers
        self.excludePerformers = excludePerformers
        self.actorTypes = actorTypes
    }
}

public struct PollInboxEventFeedOptions: Sendable {
    /// Entry point: `0` (earliest retained), `now` (present), or a decimal item id to start after.
    public var since: String?
    /// Resume token from a previous inbox page's `position`.
    public var position: String?
    /// Comma-separated addressing reasons: `mentioned`, `assigned`, `subscribed`, `watched`, `pinged`, `boosted`.
    public var reasons: String?
    /// Comma-separated event types, as a narrowing filter.
    public var types: String?
    /// Comma-separated bucket ids, as a narrowing filter (at most 100).
    public var buckets: String?

    public init(
        since: String? = nil,
        position: String? = nil,
        reasons: String? = nil,
        types: String? = nil,
        buckets: String? = nil
    ) {
        self.since = since
        self.position = position
        self.reasons = reasons
        self.types = types
        self.buckets = buckets
    }
}


/// The `EventFeedService` surface as a protocol, for injecting a test double.
///
/// Depend on `any EventFeedServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.eventFeed` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol EventFeedServiceProtocol: Sendable {
    func createStreamTicket(requestOptions: RequestOptions) async throws -> CreateStreamTicketResponseContent
    func pollEvents(options: PollEventsEventFeedOptions?, requestOptions: RequestOptions) async throws -> PollEventsResponseContent
    func pollInbox(options: PollInboxEventFeedOptions?, requestOptions: RequestOptions) async throws -> PollInboxResponseContent
}

extension EventFeedServiceProtocol {
    @_alwaysEmitIntoClient public func createStreamTicket() async throws -> CreateStreamTicketResponseContent {
        return try await createStreamTicket(requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func pollEvents() async throws -> PollEventsResponseContent {
        return try await pollEvents(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func pollEvents(options: PollEventsEventFeedOptions?) async throws -> PollEventsResponseContent {
        return try await pollEvents(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func pollEvents(requestOptions: RequestOptions) async throws -> PollEventsResponseContent {
        return try await pollEvents(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func pollInbox() async throws -> PollInboxResponseContent {
        return try await pollInbox(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func pollInbox(options: PollInboxEventFeedOptions?) async throws -> PollInboxResponseContent {
        return try await pollInbox(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func pollInbox(requestOptions: RequestOptions) async throws -> PollInboxResponseContent {
        return try await pollInbox(options: nil, requestOptions: requestOptions)
    }
}

extension EventFeedServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createStreamTicket(requestOptions: RequestOptions) async throws -> CreateStreamTicketResponseContent {
        throw NotFakedError(service: "EventFeedService", method: "createStreamTicket", requirement: "createStreamTicket(requestOptions:)")
    }
    @_alwaysEmitIntoClient public func pollEvents(options: PollEventsEventFeedOptions?, requestOptions: RequestOptions) async throws -> PollEventsResponseContent {
        throw NotFakedError(service: "EventFeedService", method: "pollEvents", requirement: "pollEvents(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func pollInbox(options: PollInboxEventFeedOptions?, requestOptions: RequestOptions) async throws -> PollInboxResponseContent {
        throw NotFakedError(service: "EventFeedService", method: "pollInbox", requirement: "pollInbox(options:requestOptions:)")
    }
}

public final class EventFeedService: BaseService, @unchecked Sendable {
    /// Mint a short-lived stream ticket and the exact WebSocket URL to open a live event stream with.
    public func createStreamTicket(requestOptions: RequestOptions = .init()) async throws -> CreateStreamTicketResponseContent {
        return try await request(
            OperationInfo(service: "EventFeed", operation: "CreateStreamTicket", resourceType: "stream_ticket", isMutation: true),
            method: "POST",
            path: "/events/stream_ticket.json",
            retryConfig: Metadata.retryConfig(for: "CreateStreamTicket"),
            requestOptions: requestOptions
        )
    }

    /// Poll the account event feed for events after a position (oldest first, strict event-id order, up to 100 per page).
    public func pollEvents(options: PollEventsEventFeedOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> PollEventsResponseContent {
        var queryItems: [URLQueryItem] = []
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let position = options?.position {
            queryItems.append(URLQueryItem(name: "position", value: position))
        }
        if let types = options?.types {
            queryItems.append(URLQueryItem(name: "types", value: types))
        }
        if let buckets = options?.buckets {
            queryItems.append(URLQueryItem(name: "buckets", value: buckets))
        }
        if let creators = options?.creators {
            queryItems.append(URLQueryItem(name: "creators", value: creators))
        }
        if let performers = options?.performers {
            queryItems.append(URLQueryItem(name: "performers", value: performers))
        }
        if let excludePerformers = options?.excludePerformers {
            queryItems.append(URLQueryItem(name: "exclude_performers", value: excludePerformers))
        }
        if let actorTypes = options?.actorTypes {
            queryItems.append(URLQueryItem(name: "actor_types", value: actorTypes))
        }
        return try await request(
            OperationInfo(service: "EventFeed", operation: "PollEvents", resourceType: "feed_event", isMutation: false),
            method: "GET",
            path: "/events.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "PollEvents"),
            requestOptions: requestOptions
        )
    }

    /// Poll the authenticated agent's inbox for the items that addressed it (oldest first, strict item-id order); people receive 403.
    public func pollInbox(options: PollInboxEventFeedOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> PollInboxResponseContent {
        var queryItems: [URLQueryItem] = []
        if let since = options?.since {
            queryItems.append(URLQueryItem(name: "since", value: since))
        }
        if let position = options?.position {
            queryItems.append(URLQueryItem(name: "position", value: position))
        }
        if let reasons = options?.reasons {
            queryItems.append(URLQueryItem(name: "reasons", value: reasons))
        }
        if let types = options?.types {
            queryItems.append(URLQueryItem(name: "types", value: types))
        }
        if let buckets = options?.buckets {
            queryItems.append(URLQueryItem(name: "buckets", value: buckets))
        }
        return try await request(
            OperationInfo(service: "EventFeed", operation: "PollInbox", resourceType: "inbox_item", isMutation: false),
            method: "GET",
            path: "/inbox.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "PollInbox"),
            requestOptions: requestOptions
        )
    }
}

extension EventFeedService: EventFeedServiceProtocol {}
