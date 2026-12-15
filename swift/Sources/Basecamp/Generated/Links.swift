// @generated from OpenAPI spec — do not edit directly
import Foundation

/// A server-provided `Bookmark` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `BookmarkReadable`, `DeleteBookmark`, `GetBookmark` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct BookmarkLink: BasecampLink {
    public static let kind = "Bookmark"
    public static let pathSuffix = "my/bookmarks/*"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `BubbleUp` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `CreateBubbleUp`, `DeleteBubbleUp`, `GetBubbleUp` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct BubbleUpLink: BasecampLink {
    public static let kind = "BubbleUp"
    public static let pathSuffix = "bubble_up"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `Star` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `StarBucket`, `UnstarBucket` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct StarLink: BasecampLink {
    public static let kind = "Star"
    public static let pathSuffix = "stars"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `Subscription` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `GetSubscription`, `Subscribe`, `Unsubscribe`, `UpdateSubscription` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct SubscriptionLink: BasecampLink {
    public static let kind = "Subscription"
    public static let pathSuffix = "subscription"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `SubtaskCompletion` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `CompleteSubtask`, `UncompleteSubtask` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct SubtaskCompletionLink: BasecampLink {
    public static let kind = "SubtaskCompletion"
    public static let pathSuffix = "subtasks/*/completion"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `TodoCompletion` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `CompleteTodo`, `UncompleteTodo` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct TodoCompletionLink: BasecampLink {
    public static let kind = "TodoCompletion"
    public static let pathSuffix = "todos/*/completion"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}

/// A server-provided `Unread` link (SPEC §24): the URL exactly as received.
///
/// Acted on by `MarkReadableRead`, `MarkReadableUnread` through their
/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.
public struct UnreadLink: BasecampLink {
    public static let kind = "Unread"
    public static let pathSuffix = "my/unreads/*"

    /// The link exactly as the server wrote it.
    public let url: String

    /// Wraps a link string, typically one a model returned and the caller
    /// persisted. Nothing is checked here: SPEC §24 validation runs when the
    /// link is acted on.
    public init(_ url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        url = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(url)
    }
}
