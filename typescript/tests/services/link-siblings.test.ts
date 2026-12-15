/**
 * Link siblings (SPEC section 24 "Link Siblings"), one kind at a time: each
 * sends its operation's method and body to the link as given, through the
 * ordinary request path, with the operation's hooks and retry policy, and
 * refuses a bad link before any request or hook.
 */
import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampHooks, OperationInfo, RequestInfo } from "../../src/hooks.js";
import {
  bookmarkLink,
  bubbleUpLink,
  starLink,
  subscriptionLink,
  subtaskCompletionLink,
  todoCompletionLink,
  unreadLink,
} from "../../src/generated/links.js";

const ORIGIN = "https://3.basecampapi.com";
const SGID = "BAh7BkkiCGdpZAY6BkVU--0a1b2c";

interface Seen {
  method: string;
  url: string;
  body: string;
  authorization: string | null;
}

/** Answers every request on the API origin from `responses` in turn, recording each. */
function serve(responses: Array<() => Response>): Seen[] {
  const seen: Seen[] = [];
  server.use(
    http.all(`${ORIGIN}/*`, async ({ request }) => {
      seen.push({
        method: request.method,
        url: request.url,
        body: await request.text(),
        authorization: request.headers.get("Authorization"),
      });
      const next = responses[Math.min(seen.length - 1, responses.length - 1)]!;
      return next();
    }),
  );
  return seen;
}

function observed(enableRetry = false) {
  const operations: Array<{ phase: string; info: OperationInfo; error?: Error }> = [];
  const requests: RequestInfo[] = [];
  const hooks: BasecampHooks = {
    onOperationStart: (info) => operations.push({ phase: "start", info }),
    onOperationEnd: (info, result) => operations.push({ phase: "end", info, error: result.error }),
    onRequestStart: (info) => requests.push(info),
  };
  const client = createBasecampClient({ accountId: "999", accessToken: "link-token", hooks, enableRetry });
  return { client, operations, requests };
}

const noContent = () => new HttpResponse(null, { status: 204 });

describe("link siblings", () => {
  it("Bookmark: GET sends to the opaque link verbatim and decodes the operation's response", async () => {
    const seen = serve([() => HttpResponse.json({ bookmarked: true })]);
    const { client, operations } = observed();
    const link = bookmarkLink(`${ORIGIN}/999/my/bookmarks/${SGID}.json`);

    const status = await client.bookmarks.getBookmarkByLink(link);

    expect(status).toEqual({ bookmarked: true });
    expect(seen).toHaveLength(1);
    expect(seen[0]!.method).toBe("GET");
    expect(seen[0]!.url).toBe(`${ORIGIN}/999/my/bookmarks/${SGID}.json`);
    expect(seen[0]!.authorization).toBe("Bearer link-token");
    expect(operations.map((o) => [o.phase, o.info.operation, o.info.service])).toEqual([
      ["start", "GetBookmark", "Bookmarks"],
      ["end", "GetBookmark", "Bookmarks"],
    ]);
  });

  it("Bookmark: PUT and DELETE reach the same link", async () => {
    const seen = serve([noContent]);
    const { client } = observed();
    const link = bookmarkLink(`${ORIGIN}/999/my/bookmarks/${SGID}`);

    await client.bookmarks.bookmarkReadableByLink(link);
    await client.bookmarks.deleteBookmarkByLink(link);

    expect(seen.map((s) => [s.method, s.url, s.body])).toEqual([
      ["PUT", `${ORIGIN}/999/my/bookmarks/${SGID}`, ""],
      ["DELETE", `${ORIGIN}/999/my/bookmarks/${SGID}`, ""],
    ]);
  });

  it("Unread: POST and DELETE on a notification's unread_url accept an empty 200", async () => {
    const seen = serve([() => new HttpResponse(null, { status: 200 })]);
    const { client, operations } = observed();
    const link = unreadLink(`${ORIGIN}/999/my/unreads/${SGID}`);

    await client.myNotifications.markReadableUnreadByLink(link);
    await client.myNotifications.markReadableReadByLink(link);

    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["POST", `${ORIGIN}/999/my/unreads/${SGID}`],
      ["DELETE", `${ORIGIN}/999/my/unreads/${SGID}`],
    ]);
    expect(operations.filter((o) => o.phase === "start").map((o) => o.info.operation))
      .toEqual(["MarkReadableUnread", "MarkReadableRead"]);
  });

  it("BubbleUp: POST carries the operation's body exactly as the id method maps it", async () => {
    const seen = serve([noContent]);
    const { client } = observed();
    const link = bubbleUpLink(`${ORIGIN}/999/my/readings/77/bubble_up.json`);

    await client.bubbleUps.createBubbleUpByLink(link, { at: "tomorrow" });
    await client.bubbleUps.deleteBubbleUpByLink(link);

    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["POST", `${ORIGIN}/999/my/readings/77/bubble_up.json`],
      ["DELETE", `${ORIGIN}/999/my/readings/77/bubble_up.json`],
    ]);
    expect(JSON.parse(seen[0]!.body)).toEqual({ at: "tomorrow" });
    expect(seen[1]!.body).toBe("");
  });

  it("BubbleUp: GET on a recording's bubble_up_url decodes the status", async () => {
    const seen = serve([() => HttpResponse.json({ bubbled: true, bubble_up_at: null })]);
    const { client, operations } = observed();
    const link = bubbleUpLink(`${ORIGIN}/999/buckets/5/recordings/42/bubble_up.json`);

    const status = await client.bubbleUps.getBubbleUpByLink(link);

    expect(status).toEqual({ bubbled: true, bubble_up_at: null });
    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["GET", `${ORIGIN}/999/buckets/5/recordings/42/bubble_up.json`],
    ]);
    expect(operations.map((o) => [o.phase, o.info.operation, o.info.service])).toEqual([
      ["start", "GetBubbleUp", "BubbleUps"],
      ["end", "GetBubbleUp", "BubbleUps"],
    ]);
  });

  it("Star: POST and DELETE on a project's star_url", async () => {
    const seen = serve([noContent]);
    const { client, operations } = observed();
    const link = starLink(`${ORIGIN}/999/buckets/5/stars.json`);

    await client.projects.starBucketByLink(link);
    await client.projects.unstarBucketByLink(link);

    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["POST", `${ORIGIN}/999/buckets/5/stars.json`],
      ["DELETE", `${ORIGIN}/999/buckets/5/stars.json`],
    ]);
    expect(operations.filter((o) => o.phase === "start").map((o) => o.info.operation))
      .toEqual(["StarBucket", "UnstarBucket"]);
  });

  it("Subscription: all four methods, the PUT with its body, on a link without .json", async () => {
    const subscription = { subscribed: true, count: 1, url: `${ORIGIN}/999/buckets/5/recordings/42/subscription.json`, subscribers: [] };
    const seen = serve([() => HttpResponse.json(subscription)]);
    const { client } = observed();
    const link = subscriptionLink(`${ORIGIN}/999/buckets/5/recordings/42/subscription`);

    const got = await client.subscriptions.getByLink(link);
    await client.subscriptions.subscribeByLink(link);
    await client.subscriptions.updateByLink(link, { subscriptions: [1, 2], unsubscriptions: [3] });
    await client.subscriptions.unsubscribeByLink(link);

    expect(got.subscribed).toBe(true);
    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["GET", `${ORIGIN}/999/buckets/5/recordings/42/subscription`],
      ["POST", `${ORIGIN}/999/buckets/5/recordings/42/subscription`],
      ["PUT", `${ORIGIN}/999/buckets/5/recordings/42/subscription`],
      ["DELETE", `${ORIGIN}/999/buckets/5/recordings/42/subscription`],
    ]);
    expect(JSON.parse(seen[2]!.body)).toEqual({ subscriptions: [1, 2], unsubscriptions: [3] });
  });

  it("Subscription: the link read off a model is accepted as is", async () => {
    const subscription = { subscribed: true, count: 1, url: `${ORIGIN}/999/buckets/5/recordings/42/subscription.json`, subscribers: [] };
    const seen = serve([() => HttpResponse.json(subscription)]);
    const { client } = observed();

    const got = await client.subscriptions.get(42);
    await client.subscriptions.unsubscribeByLink(got.url);

    expect(seen[1]!.method).toBe("DELETE");
    expect(seen[1]!.url).toBe(subscription.url);
  });

  it("TodoCompletion and SubtaskCompletion: POST and DELETE under their own operations", async () => {
    const seen = serve([noContent]);
    const { client, operations } = observed();

    await client.todos.completeByLink(todoCompletionLink(`${ORIGIN}/999/todos/456/completion.json`));
    await client.todos.uncompleteByLink(todoCompletionLink(`${ORIGIN}/999/todos/456/completion.json`));
    await client.subtasks.completeByLink(subtaskCompletionLink(`${ORIGIN}/999/subtasks/7/completion.json`));
    await client.subtasks.uncompleteByLink(subtaskCompletionLink(`${ORIGIN}/999/subtasks/7/completion.json`));

    expect(seen.map((s) => [s.method, s.url])).toEqual([
      ["POST", `${ORIGIN}/999/todos/456/completion.json`],
      ["DELETE", `${ORIGIN}/999/todos/456/completion.json`],
      ["POST", `${ORIGIN}/999/subtasks/7/completion.json`],
      ["DELETE", `${ORIGIN}/999/subtasks/7/completion.json`],
    ]);
    expect(operations.filter((o) => o.phase === "start").map((o) => o.info.operation))
      .toEqual(["CompleteTodo", "UncompleteTodo", "CompleteSubtask", "UncompleteSubtask"]);
  });

  it("sends an sgid's encoded slash as one segment, neither decoded nor re-encoded", async () => {
    // The raw request path, read off the Request the transport was handed:
    // URL.pathname keeps percent-escapes as written, so a decoded "/" or a
    // double-encoded "%252F" would both show here.
    const seen = serve([() => new HttpResponse(null, { status: 200 })]);
    const { client } = observed();
    const raw = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json";

    await client.myNotifications.markReadableReadByLink(unreadLink(`${ORIGIN}${raw}`));

    expect(seen).toHaveLength(1);
    expect(seen[0]!.url).toBe(`${ORIGIN}${raw}`);
    expect(new URL(seen[0]!.url).pathname).toBe(raw);
  });

  it("rewrites an app-host link to the API origin before sending", async () => {
    const seen = serve([noContent]);
    const { client } = observed();

    await client.subscriptions.unsubscribeByLink(
      subscriptionLink("https://app.basecamp.com/999/buckets/5/recordings/42/subscription"),
    );

    expect(seen[0]!.url).toBe(`${ORIGIN}/999/buckets/5/recordings/42/subscription`);
  });

  it("maps an error response as the operation's", async () => {
    serve([() => HttpResponse.json({ error: "Not found" }, { status: 404 })]);
    const { client, operations } = observed();

    const err = await client.todos
      .completeByLink(todoCompletionLink(`${ORIGIN}/999/todos/456/completion.json`))
      .catch((e: unknown) => e);

    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("not_found");
    expect(operations.at(-1)!.error).toBe(err);
  });

  describe("refusals", () => {
    for (const secret of [
      "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
      "https://3.basecampapi.com/999/my/bookmarks/x.json?token=s3cr3t",
    ]) {
      it(`keeps the secret of a refused link out of the error and its causes: ${secret.replace("s3cr3t", "…")}`, async () => {
        const seen = serve([noContent]);
        const { client, operations, requests } = observed();

        const err = await client.bookmarks.deleteBookmarkByLink(bookmarkLink(secret)).catch((e: unknown) => e);

        expect(err).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code).toBe("usage");
        expect(seen).toHaveLength(0);
        expect(operations).toHaveLength(0);
        expect(requests).toHaveLength(0);
        for (let e: unknown = err; e; e = (e as { cause?: unknown }).cause) {
          const x = e as BasecampError;
          expect(`${String(x)} ${x.message} ${x.hint ?? ""} ${x.stack ?? ""} ${JSON.stringify(x)}`).not.toContain("s3cr3t");
        }
      });
    }

    const bad: Array<[string, string]> = [
      ["another origin", `https://evil.example.com/999/my/bookmarks/${SGID}`],
      ["another account", `${ORIGIN}/1234/my/bookmarks/${SGID}`],
      ["a relative link", `/999/my/bookmarks/${SGID}`],
      ["an http downgrade", `http://3.basecampapi.com/999/my/bookmarks/${SGID}`],
      ["another kind's path", `${ORIGIN}/999/my/unreads/${SGID}`],
      ["a query", `${ORIGIN}/999/my/bookmarks/${SGID}?a=1`],
      ["a fragment", `${ORIGIN}/999/my/bookmarks/${SGID}#x`],
      ["userinfo", `https://u:p@3.basecampapi.com/999/my/bookmarks/${SGID}`],
      ["a dot segment", `${ORIGIN}/999/my/../999/my/bookmarks/${SGID}`],
    ];
    for (const [what, url] of bad) {
      it(`refuses ${what} before any request or hook`, async () => {
        const seen = serve([noContent]);
        const { client, operations, requests } = observed();

        const err = await client.bookmarks.deleteBookmarkByLink(bookmarkLink(url)).catch((e: unknown) => e);

        expect(err).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code).toBe("usage");
        expect(seen).toHaveLength(0);
        expect(operations).toHaveLength(0);
        expect(requests).toHaveLength(0);
      });
    }

  });

  describe("retry, keyed by the operation", () => {
    const unavailable = () =>
      HttpResponse.json({ error: "Unavailable" }, { status: 503, headers: { "Retry-After": "1" } });

    it("retries an idempotent DELETE on 503 to the same link URL", async () => {
      const seen = serve([unavailable, noContent]);
      const { client } = observed(true);
      const link = bookmarkLink(`${ORIGIN}/999/my/bookmarks/${SGID}`);

      await client.bookmarks.deleteBookmarkByLink(link);

      expect(seen.map((s) => [s.method, s.url])).toEqual([
        ["DELETE", `${ORIGIN}/999/my/bookmarks/${SGID}`],
        ["DELETE", `${ORIGIN}/999/my/bookmarks/${SGID}`],
      ]);
    });

    it("retries a POST the operation declares idempotent, though its link path maps to no operation", async () => {
      // POST /999/my/readings/77/bubble_up.json is no operation's path template,
      // so a path lookup would find nothing and refuse to retry a POST.
      // CreateBubbleUp is declared naturally idempotent, and the link names it.
      const seen = serve([unavailable, noContent]);
      const { client } = observed(true);

      await client.bubbleUps.createBubbleUpByLink(bubbleUpLink(`${ORIGIN}/999/my/readings/77/bubble_up.json`), { at: "tomorrow" });

      expect(seen).toHaveLength(2);
      expect(seen.every((s) => s.url === `${ORIGIN}/999/my/readings/77/bubble_up.json`)).toBe(true);
      expect(JSON.parse(seen[1]!.body)).toEqual({ at: "tomorrow" });
    });

    it("stops at the operation's own attempt ceiling", async () => {
      // Subscribe declares maxAttempts 2, under the default of 3.
      const seen = serve([unavailable]);
      const { client } = observed(true);

      const err = await client.subscriptions
        .subscribeByLink(subscriptionLink(`${ORIGIN}/999/buckets/5/recordings/42/subscription`))
        .catch((e: unknown) => e);

      expect((err as BasecampError).httpStatus).toBe(503);
      expect(seen).toHaveLength(2);
    });
  });
});
