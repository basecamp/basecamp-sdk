/**
 * Type-level assertions for server-provided links (SPEC section 24 "Link
 * Values"): link members are branded per kind, still read as strings, and a
 * link of one kind, or a plain string, does not compile where another kind is
 * expected. Checked by `tsc -p tsconfig.test.json` (`npm run typecheck`);
 * the `-d.ts` suffix keeps vitest from collecting it, and it is NOT a
 * declaration file, so skipLibCheck does not reach it (see
 * paginated-returns.test-d.ts). Every `@ts-expect-error` below fails the
 * typecheck if its line ever starts compiling.
 */
import type { BasecampClient } from "../../src/client.js";
import type { Recording } from "../../src/generated/services/recordings.js";
import type { Todo } from "../../src/generated/services/todos.js";
import type { Notification } from "../../src/generated/services/my-notifications.js";
import type { Subscription } from "../../src/generated/services/subscriptions.js";
import type { Project } from "../../src/generated/services/projects.js";
import {
  bookmarkLink,
  unreadLink,
  type BookmarkLink,
  type BubbleUpLink,
  type StarLink,
  type SubscriptionLink,
  type TodoCompletionLink,
  type UnreadLink,
} from "../../src/index.js";

/** Compiles only when `T` is `true`; anything else is a TS2344 constraint error. */
type Expect<T extends true> = T;
type Equal<A, B> = (<T>() => T extends A ? 1 : 2) extends (<T>() => T extends B ? 1 : 2) ? true : false;

// Model members carry their kind's link type.
export type RecordingBookmark = Expect<Equal<NonNullable<Recording["bookmark_url"]>, BookmarkLink>>;
export type RecordingBubbleUp = Expect<Equal<NonNullable<Recording["bubble_up_url"]>, BubbleUpLink>>;
export type TodoCompletion = Expect<Equal<NonNullable<Todo["completion_url"]>, TodoCompletionLink>>;
export type NotificationUnread = Expect<Equal<NonNullable<Notification["unread_url"]>, UnreadLink>>;
export type SubscriptionUrl = Expect<Equal<Subscription["url"], SubscriptionLink>>;
export type ProjectStar = Expect<Equal<NonNullable<Project["star_url"]>, StarLink>>;

// A link still reads as a string.
export type ReadsAsString = Expect<BookmarkLink extends string ? true : false>;

declare const client: BasecampClient;
declare const recording: Recording;
declare const notification: Notification;

export async function proofs(): Promise<void> {
  const asString: string = recording.bookmark_url!;
  asString.startsWith("https://");

  // The right kind compiles, from a model or a constructor.
  await client.bookmarks.bookmarkReadableByLink(recording.bookmark_url!);
  await client.myNotifications.markReadableReadByLink(notification.unread_url!);
  await client.bookmarks.getBookmarkByLink(bookmarkLink("https://3.basecampapi.com/999/my/bookmarks/x"));

  // @ts-expect-error -- a bookmark link is not an unread link
  await client.myNotifications.markReadableReadByLink(recording.bookmark_url!);

  // @ts-expect-error -- nor is an unread link a bookmark link
  await client.bookmarks.deleteBookmarkByLink(unreadLink("https://3.basecampapi.com/999/my/unreads/x"));

  // @ts-expect-error -- a plain string needs its kind's constructor
  await client.bookmarks.getBookmarkByLink("https://3.basecampapi.com/999/my/bookmarks/x");

  // @ts-expect-error -- a bubble-up link is not a subscription link
  await client.subscriptions.unsubscribeByLink(recording.bubble_up_url!);

  // @ts-expect-error -- a to-do's completion link is not a subtask's
  await client.subtasks.completeByLink(({} as Todo).completion_url!);

  // A page sibling's items keep their branded links, as the walk's do.
  const page = await client.bookmarks.listMyBookmarksPage();
  const fromPage: BookmarkLink | undefined = page.items[0]?.recording?.bookmark_url;
  if (fromPage) await client.bookmarks.deleteBookmarkByLink(fromPage);
}
