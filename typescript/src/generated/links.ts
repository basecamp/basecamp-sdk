/**
 * Server-provided link values (SPEC section 24 "Link Values").
 *
 * @generated from OpenAPI spec (x-basecamp-link, x-basecamp-link-action) - do not edit directly
 */

import { BasecampError } from "../errors.js";

/** The brand carried by every link value; a type-level marker with no runtime value. */
declare const linkKind: unique symbol;

/** Every kind of server-provided link. */
export type LinkKind =
  | "Bookmark"
  | "BubbleUp"
  | "Star"
  | "Subscription"
  | "SubtaskCompletion"
  | "TodoCompletion"
  | "Unread";

/**
 * A server-provided link of kind `K`: the URL string exactly as received,
 * branded so a link of one kind is not accepted where another is expected,
 * and a plain string only through its kind's constructor.
 */
export type Link<K extends LinkKind> = string & { readonly [linkKind]: K };

/** Every link kind, in code-unit order. */
export const LINK_KINDS: readonly LinkKind[] = Object.freeze(["Bookmark", "BubbleUp", "Star", "Subscription", "SubtaskCompletion", "TodoCompletion", "Unread"]);

function brand<K extends LinkKind>(url: string, kind: K): Link<K> {
  if (typeof url !== "string") {
    throw new BasecampError("usage", `A ${kind} link must be a string, got ${typeof url}`);
  }
  return url as Link<K>;
}

/**
 * A Bookmark link.
 * Carried by: Campfire.bookmark_url, CampfireLine.bookmark_url, Card.bookmark_url, CardColumn.bookmark_url, CardTable.bookmark_url, ClientApproval.bookmark_url, ClientApprovalResponse.bookmark_url, ClientCorrespondence.bookmark_url, ClientReply.bookmark_url, CloudFile.bookmark_url, Comment.bookmark_url, Document.bookmark_url, Door.bookmark_url, EverythingFile.bookmark_url, Forward.bookmark_url, ForwardReply.bookmark_url, Gauge.bookmark_url, GaugeNeedle.bookmark_url, GoogleDocument.bookmark_url, HillChartVersion.bookmark_url, Inbox.bookmark_url, Message.bookmark_url, MessageBoard.bookmark_url, NavigationPingRecent.bookmark_url, NavigationPingUnread.bookmark_url, Notification.bookmark_url, Ping.bookmark_url, Project.bookmark_url, ProjectDirectoryEntry.bookmark_url, Question.bookmark_url, QuestionAnswer.bookmark_url, Questionnaire.bookmark_url, Recording.bookmark_url, Schedule.bookmark_url, ScheduleEntry.bookmark_url, SearchResult.bookmark_url, Subtask.bookmark_url, TimelineAttachment.bookmark_url, TimesheetEntry.bookmark_url, Todo.bookmark_url, Todolist.bookmark_url, Todoset.bookmark_url, Tool.bookmark_url, Upload.bookmark_url, Vault.bookmark_url, Wormhole.bookmark_url.
 * Acted on by: PUT BookmarkReadable, DELETE DeleteBookmark, GET GetBookmark
 * Path suffix: my / bookmarks / *.
 */
export type BookmarkLink = Link<"Bookmark">;

/**
 * A BookmarkLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function bookmarkLink(url: string): BookmarkLink {
  return brand(url, "Bookmark");
}

/**
 * A BubbleUp link.
 * Carried by: Notification.bubble_up_url, Recording.bubble_up_url, SearchResult.bubble_up_url, Todolist.bubble_up_url.
 * Acted on by: POST CreateBubbleUp, DELETE DeleteBubbleUp, GET GetBubbleUp
 * Path suffix: bubble_up.
 */
export type BubbleUpLink = Link<"BubbleUp">;

/**
 * A BubbleUpLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function bubbleUpLink(url: string): BubbleUpLink {
  return brand(url, "BubbleUp");
}

/**
 * A Star link.
 * Carried by: Folder.star_url, FolderWithProjects.star_url, Project.star_url, ProjectDirectoryEntry.star_url.
 * Acted on by: POST StarBucket, DELETE UnstarBucket
 * Path suffix: stars.
 */
export type StarLink = Link<"Star">;

/**
 * A StarLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function starLink(url: string): StarLink {
  return brand(url, "Star");
}

/**
 * A Subscription link.
 * Carried by: Campfire.subscription_url, Card.subscription_url, CardTable.subscription_url, ClientApproval.subscription_url, ClientCorrespondence.subscription_url, CloudFile.subscription_url, Document.subscription_url, Door.subscription_url, EverythingFile.subscription_url, Forward.subscription_url, GaugeNeedle.subscription_url, GoogleDocument.subscription_url, HillChartVersion.subscription_url, Message.subscription_url, Notification.subscription_url, Question.subscription_url, QuestionAnswer.subscription_url, Recording.subscription_url, ScheduleEntry.subscription_url, SearchResult.subscription_url, Subscription.url, TimelineAttachment.subscription_url, Todo.subscription_url, Todolist.subscription_url, Tool.subscription_url, Upload.subscription_url.
 * Acted on by: GET GetSubscription, POST Subscribe, DELETE Unsubscribe, PUT UpdateSubscription
 * Path suffix: subscription.
 */
export type SubscriptionLink = Link<"Subscription">;

/**
 * A SubscriptionLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function subscriptionLink(url: string): SubscriptionLink {
  return brand(url, "Subscription");
}

/**
 * A SubtaskCompletion link.
 * Carried by: Subtask.completion_url.
 * Acted on by: POST CompleteSubtask, DELETE UncompleteSubtask
 * Path suffix: subtasks / * / completion.
 */
export type SubtaskCompletionLink = Link<"SubtaskCompletion">;

/**
 * A SubtaskCompletionLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function subtaskCompletionLink(url: string): SubtaskCompletionLink {
  return brand(url, "SubtaskCompletion");
}

/**
 * A TodoCompletion link.
 * Carried by: Todo.completion_url.
 * Acted on by: POST CompleteTodo, DELETE UncompleteTodo
 * Path suffix: todos / * / completion.
 */
export type TodoCompletionLink = Link<"TodoCompletion">;

/**
 * A TodoCompletionLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function todoCompletionLink(url: string): TodoCompletionLink {
  return brand(url, "TodoCompletion");
}

/**
 * A Unread link.
 * Carried by: NavigationPingRecent.unread_url, NavigationPingUnread.unread_url, Notification.unread_url.
 * Acted on by: DELETE MarkReadableRead, POST MarkReadableUnread
 * Path suffix: my / unreads / *.
 */
export type UnreadLink = Link<"Unread">;

/**
 * A UnreadLink from a string, e.g. one persisted from an earlier response.
 * The URL is kept exactly as given; it is validated when a link method uses it.
 */
export function unreadLink(url: string): UnreadLink {
  return brand(url, "Unread");
}
