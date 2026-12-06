import { describe, expect, it } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient, normalizeUrlPath } from "../src/client.js";
import { PATH_TO_OPERATION } from "../src/generated/path-mapping.js";
import metadata from "../src/generated/metadata.js";
import { DEFAULT_RETRY_CONFIG } from "../src/retry.js";

// The retry loop finds an id-addressed request's operation by normalizing its
// URL back to a PATH_TO_OPERATION key. A key no real URL normalizes back to
// silently loses its operation's retry metadata: a POST the metadata marks
// naturally idempotent then gets no retry at all, and any other method falls
// back to the default policy. This holds every route where that miss changes
// behavior. Routes whose declared policy equals the fallback are left out:
// their misses are inert, and some exist (ids under segments idMapping does
// not name), which naming each operation to the retry loop would remove.
function sampleUrl(key: string): string {
  const path = key.slice(key.indexOf(":") + 1).replace(/\{(\w+)\}/g, (_, name: string) =>
    name === "accountId" ? "12345"
      : /sgid/i.test(name) ? "BAh7BkkiCGdpZAY6BkVU%2Fx--9f8e"
      : name === "date" ? "2026-01-02"
      : "42");
  return `https://3.basecampapi.com${path}`;
}

type OpMeta = { idempotent?: { natural?: boolean }; retry?: unknown };
const ops = metadata.operations as Record<string, OpMeta>;

function missChangesBehavior(method: string, meta: OpMeta | undefined): boolean {
  if (method === "POST") return meta?.idempotent?.natural === true;
  return meta?.retry !== undefined && JSON.stringify(meta.retry) !== JSON.stringify(DEFAULT_RETRY_CONFIG);
}

describe("PATH_TO_OPERATION reachability", () => {
  const held = Object.entries(PATH_TO_OPERATION).filter(([key, op]) =>
    missChangesBehavior(key.slice(0, key.indexOf(":")), ops[op]));

  it("holds the bucket- and sgid-addressed idempotent POSTs", () => {
    expect(held.map(([, op]) => op)).toEqual(
      expect.arrayContaining(["StarBucket", "MarkReadableUnread", "EnableCardColumnOnHold"]));
  });

  it.each(held)("a real URL for %s normalizes back to its key", (key, op) => {
    const method = key.slice(0, key.indexOf(":"));
    expect(PATH_TO_OPERATION[`${method}:${normalizeUrlPath(sampleUrl(key))}`]).toBe(op);
  });

  it("names a bookmark's or unread's sgid, encoded slash and all", () => {
    expect(normalizeUrlPath("https://3.basecampapi.com/12345/my/bookmarks/BAh7%2Fx--9f8e.json"))
      .toBe("/{accountId}/my/bookmarks/{readableSgid}.json");
    expect(normalizeUrlPath("https://3.basecampapi.com/12345/my/unreads.json"))
      .toBe("/{accountId}/my/unreads.json");
  });
});

describe("id-addressed idempotent POSTs retry", () => {
  const BASE_URL = "https://3.basecampapi.com/12345";
  const client = createBasecampClient({ accountId: "12345", accessToken: "test-token" });

  function flaky(path: string): { attempts: number } {
    const seen = { attempts: 0 };
    server.use(
      http.post(`${BASE_URL}${path}`, () => {
        seen.attempts++;
        return seen.attempts === 1
          ? HttpResponse.json({ error: "Unavailable" }, { status: 503, headers: { "Retry-After": "1" } })
          : new HttpResponse(null, { status: 204 });
      })
    );
    return seen;
  }

  it("starBucket retries a 503", async () => {
    const seen = flaky("/buckets/42/stars.json");
    await expect(client.projects.starBucket(42)).resolves.toBeUndefined();
    expect(seen.attempts).toBe(2);
  });

  it("markReadableUnread retries a 503", async () => {
    const seen = flaky("/my/unreads/BAh7BkkiCGdpZAY6--9f8e.json");
    await expect(client.myNotifications.markReadableUnread("BAh7BkkiCGdpZAY6--9f8e")).resolves.toBeUndefined();
    expect(seen.attempts).toBe(2);
  });
});
