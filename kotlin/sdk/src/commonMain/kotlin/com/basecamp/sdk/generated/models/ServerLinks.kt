package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * A server-provided `Bookmark` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `bookmarkLink` property, or construct it from a
 * URL you persisted: `BookmarkLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: BookmarkReadable (PUT), DeleteBookmark (DELETE), GetBookmark (GET).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class BookmarkLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `BubbleUp` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `bubbleUpLink` property, or construct it from a
 * URL you persisted: `BubbleUpLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: CreateBubbleUp (POST), DeleteBubbleUp (DELETE), GetBubbleUp (GET).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class BubbleUpLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `Star` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `starLink` property, or construct it from a
 * URL you persisted: `StarLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: StarBucket (POST), UnstarBucket (DELETE).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class StarLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `Subscription` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `subscriptionLink` property, or construct it from a
 * URL you persisted: `SubscriptionLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: GetSubscription (GET), Subscribe (POST), Unsubscribe (DELETE), UpdateSubscription (PUT).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class SubscriptionLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `SubtaskCompletion` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `subtaskCompletionLink` property, or construct it from a
 * URL you persisted: `SubtaskCompletionLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: CompleteSubtask (POST), UncompleteSubtask (DELETE).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class SubtaskCompletionLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `TodoCompletion` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `todoCompletionLink` property, or construct it from a
 * URL you persisted: `TodoCompletionLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: CompleteTodo (POST), UncompleteTodo (DELETE).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class TodoCompletionLink(val url: String) {
    override fun toString(): String = url
}

/**
 * A server-provided `Unread` link (SPEC.md §24), holding the URL exactly as received.
 *
 * Read it from a model's `unreadLink` property, or construct it from a
 * URL you persisted: `UnreadLink(url)`. Nothing is checked here; the `…ByLink` method
 * acting on it refuses a link off the configured origin, for another account, or
 * of another kind, with a usage error before sending anything.
 *
 * Acted on by: MarkReadableRead (DELETE), MarkReadableUnread (POST).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class UnreadLink(val url: String) {
    override fun toString(): String = url
}
