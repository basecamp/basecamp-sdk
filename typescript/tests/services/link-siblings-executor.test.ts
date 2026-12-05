/**
 * Link siblings (SPEC section 24) through the request executor seam (SPEC
 * section 13): a ByLink call is an ordinary generated call, so its per-call
 * request options, its operation and the GET-only cache rule reach the
 * executor exactly as an id-addressed call's do; a refused link reaches it not
 * at all; and the link's path as written is the request URL, byte for byte,
 * under an app executor, the default executor and the default stack.
 */
import { readFileSync } from "node:fs";
import { describe, it, expect } from "vitest";
import {
  createBasecampClient,
  defaultExecutor,
  requestOptionsFor,
  BasecampError,
  CACHE_POLICY,
  bookmarkLink,
  unreadLink,
  type BasecampHooks,
  type ExecutorRequest,
  type RequestExecutor,
  type RequestOptions,
} from "../../src/index.js";
import { retryPolicyFor } from "../../src/executor.js";

const BASE = "https://3.basecampapi.com/999";
const ORIGIN = "https://3.basecampapi.com";

// The %2F-in-sgid case, taken from the shared fixture rather than restated.
type LinkCase = { name: string; link?: string; assertions: Array<{ type: string; expected?: unknown }> };
const cases = JSON.parse(
  readFileSync(new URL("../../../conformance/tests/links.json", import.meta.url), "utf8"),
) as LinkCase[];
const encodedSlash = cases.find((c) => c.link?.includes("%2F") && c.link.startsWith("{origin}/999/my/unreads/"));
if (!encodedSlash?.link) throw new Error("links.json lost its %2F-in-sgid case");
const SGID_PATH = encodedSlash.link.slice("{origin}".length);
const SGID_LINK = `${ORIGIN}${SGID_PATH}`;

const KEY = Symbol("app-key");

function recorder(reply: () => Response = () => new Response(null, { status: 204 })) {
  const seen: ExecutorRequest[] = [];
  const executor: RequestExecutor = async (request) => {
    seen.push(request);
    return reply();
  };
  return { seen, executor };
}

function hooksLog() {
  const events: string[] = [];
  const hooks: BasecampHooks = {
    onOperationStart: (info) => { events.push(`op-start ${info.operation}`); },
    onOperationEnd: (info) => { events.push(`op-end ${info.operation}`); },
  };
  return { events, hooks };
}

describe("link siblings under the request executor", () => {
  it("hands the executor the call's request options, the operation and its retry policy", async () => {
    const { seen, executor } = recorder();
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const options: RequestOptions = {
      values: { [KEY]: "from-the-app", [CACHE_POLICY]: "cache-only" },
      headers: { "X-Trace": "t-1" },
    };

    await client.myNotifications.markReadableUnreadByLink(unreadLink(SGID_LINK), options);

    expect(seen).toHaveLength(1);
    const request = seen[0]!;
    expect(request.method).toBe("POST");
    expect(request.operation).toMatchObject({
      service: "MyNotifications",
      operation: "MarkReadableUnread",
      isMutation: true,
    });
    expect(request.idempotent).toBe(true);
    expect(request.retryPolicy).toEqual(retryPolicyFor("MarkReadableUnread", true));
    expect(request.retryPolicy.maxAttempts).toBeGreaterThan(1);
    expect(request.requestOptions.values?.[KEY]).toBe("from-the-app");
    expect(request.headers.get("X-Trace")).toBe("t-1");
    // The cache policy applies to GETs only: a write is sent, never refused as a miss.
    expect(request.requestOptions.values?.[CACHE_POLICY]).toBe("default");
    expect(request.headers.get("Authorization")).toBeNull();
  });

  it("keeps a GET link's cache policy and its only-if-cached directive", async () => {
    const { seen, executor } = recorder(() =>
      new Response(JSON.stringify({ bookmarked: true }), { headers: { "Content-Type": "application/json" } }));
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });

    const status = await client.bookmarks.getBookmarkByLink(
      bookmarkLink(`${BASE}/my/bookmarks/BAh7--9f8e`),
      { values: { [CACHE_POLICY]: "cache-only" } },
    );

    expect(status).toEqual({ bookmarked: true });
    expect(seen).toHaveLength(1);
    expect(seen[0]!.method).toBe("GET");
    expect(seen[0]!.operation.operation).toBe("GetBookmark");
    expect(seen[0]!.requestOptions.values?.[CACHE_POLICY]).toBe("cache-only");
    expect(seen[0]!.headers.get("Cache-Control")).toBe("only-if-cached");
  });

  it("calls the executor zero times, and fires no hook, for a refused link", async () => {
    const { seen, executor } = recorder();
    const { events, hooks } = hooksLog();
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor, hooks });
    const refused = [
      "https://evil.example.com/999/my/unreads/BAh7--9f8e",  // another origin
      `${ORIGIN}/1000/my/unreads/BAh7--9f8e`,                  // another account
      `${ORIGIN}/999/my/bookmarks/BAh7--9f8e`,                 // another kind's path
      `${ORIGIN}/999/my/unreads/..%2F..%2F1000%2Fx`,            // a %2F walking out
    ];

    for (const link of refused) {
      const error = await client.myNotifications
        .markReadableUnreadByLink(unreadLink(link), { values: { [KEY]: "x" } })
        .catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("usage");
    }

    expect(seen).toHaveLength(0);
    expect(events).toEqual([]);
  });

  it("refuses the link before it judges the request options", async () => {
    const { seen, executor } = recorder();
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });

    const error = await client.myNotifications
      .markReadableUnreadByLink(unreadLink("https://evil.example.com/999/my/unreads/x"), {
        headers: { Authorization: "owned" },
      })
      .catch((e: unknown) => e);

    expect((error as BasecampError).message).toMatch(/not on the configured origin/);
    expect(seen).toHaveLength(0);
  });
});

describe("a link's path as written reaches the request URL byte for byte", () => {
  it("under an app executor", async () => {
    const { seen, executor } = recorder();
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });

    await client.myNotifications.markReadableReadByLink(unreadLink(SGID_LINK));

    expect(seen).toHaveLength(1);
    expect(String(seen[0]!.url)).toBe(SGID_LINK);
    expect(new URL(seen[0]!.url).pathname).toBe(SGID_PATH);
  });

  it("under the default executor, to its transport", async () => {
    const sent: string[] = [];
    const executor = defaultExecutor({
      accessToken: "link-token",
      baseUrl: BASE,
      fetch: async (request: Request) => {
        sent.push(request.url);
        return new Response(null, { status: 204 });
      },
    });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });

    await client.myNotifications.markReadableReadByLink(unreadLink(SGID_LINK));

    expect(sent).toEqual([SGID_LINK]);
  });

  it("on the default stack, to its transport, with the call's options bound", async () => {
    const sent: Array<{ url: string; method: string; value: unknown; auth: string | null }> = [];
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: BASE,
      accessToken: "link-token",
      fetch: async (request: Request) => {
        sent.push({
          url: request.url,
          method: request.method,
          value: requestOptionsFor(request)?.values?.[KEY],
          auth: request.headers.get("Authorization"),
        });
        return new Response(null, { status: 204 });
      },
    });

    await client.myNotifications.markReadableReadByLink(unreadLink(SGID_LINK), { values: { [KEY]: "bound" } });

    expect(sent).toEqual([{ url: SGID_LINK, method: "DELETE", value: "bound", auth: "Bearer link-token" }]);
  });
});
