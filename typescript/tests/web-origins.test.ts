/** The `webOrigins` option (SPEC section 24 step 2, section 25 acceptedOrigins). */
import { describe, it, expect } from "vitest";
import { createBasecampClient, type BasecampClientOptions } from "../src/client.js";
import { BasecampError } from "../src/errors.js";
import { developmentHttpHostRefusal, webOriginRefusal } from "../src/index.js";
import { subscriptionLink } from "../src/generated/links.js";

const ORIGIN = "https://staging-3.example.test";
const PATH = "/999/buckets/5/recordings/42/subscription";

function fixture(options: Partial<BasecampClientOptions>) {
  const sent: Request[] = [];
  const client = createBasecampClient({
    accountId: "999",
    accessToken: "test-token",
    baseUrl: `${ORIGIN}/999`,
    fetch: async (request) => {
      sent.push(request);
      return new Response(null, { status: 204 });
    },
    ...options,
  });
  const follow = (link: string) => client.subscriptions.unsubscribeByLink(subscriptionLink(link));
  return { client, sent, follow };
}

describe("webOrigins", () => {
  it.each([
    "https://app.example.test", "https://APP.example.test/", "https://app.example.test:443",
    "https://web.example.test:8443", "http://3.basecamp.localhost:3001", "http://dev.example.test:3001",
  ])("sends a link on %s to the base URL's origin, with the credential", async (origin) => {
    const { sent, follow } = fixture({ webOrigins: [origin], developmentHttpHosts: ["dev.example.test"] });
    await follow(origin.replace(/\/$/, "") + PATH);
    expect(sent.map((r) => r.url)).toEqual([ORIGIN + PATH]);
    expect(sent[0]!.headers.get("Authorization")).toBe("Bearer test-token");
  });

  it("matches exactly, and a refusal sends nothing", async () => {
    const { sent, follow } = fixture({ webOrigins: ["https://app.example.test"] });
    for (const link of [
      ...[
        "https://x.app.example.test", "https://example.test", "https://app.example.test.evil.test", "https://app.example.test.",
        "https://app.example.test:8443", "http://app.example.test", "https://u@app.example.test", "https://app.basecamp.com",
      ].map((origin) => origin + PATH),
      "https://app.example.test/1234/buckets/5/recordings/42/subscription",
      "https://app.example.test/999/my/bookmarks/x",
      `https://app.example.test${PATH}?x=1`,
    ]) {
      await expect(follow(link), link).rejects.toMatchObject({ code: "usage" });
    }
    expect(sent).toEqual([]);
  });

  it("is empty by default", async () => {
    const { sent, follow } = fixture({});
    await expect(follow(`https://app.example.test${PATH}`)).rejects.toMatchObject({ code: "usage" });
    expect(sent).toEqual([]);
  });

  it.each([
    "", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
    "https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test", "https://app.example.test:0",
    "https://app.example.test:", "ftp://app.example.test", " https://app.example.test", "http://app.example.test",
  ])("refuses the malformed entry %j at construction", (origin) => {
    expect(() => fixture({ webOrigins: ["https://fine.example.test", origin] })).toThrow(BasecampError);
  });

  it("refuses a value that is not an array of strings", () => {
    for (const webOrigins of ["https://app.example.test", [1], null]) {
      expect(() => fixture({ webOrigins: webOrigins as unknown as string[] })).toThrow(BasecampError);
    }
  });

  it("is resolveUrl's default, which a call's origins add to", () => {
    const { client } = fixture({ accountId: "1234567", webOrigins: ["https://app.example.test"] });
    const outcome = (origin: string, origins?: string[]) =>
      client.resolveUrl(`${origin}/1234567/buckets/1/todos/2`, origins && { origins }).outcome;
    expect(outcome("https://app.example.test")).toBe("resource");
    expect(outcome("https://app.example.test", ["https://call.example.test"])).toBe("resource");
    expect(outcome("https://call.example.test", ["https://call.example.test"])).toBe("resource");
    expect(outcome("https://call.example.test")).toBe("foreign");
  });
});

describe("webOriginRefusal", () => {
  it("accepts an https origin, and http on localhost or a listed development host", () => {
    expect(webOriginRefusal("https://app.example.test")).toBeNull();
    expect(webOriginRefusal("https://APP.example.test:8443/")).toBeNull();
    expect(webOriginRefusal("http://localhost:3000")).toBeNull();
    expect(webOriginRefusal("http://3.basecamp.localhost:3001")).toBeNull();
    expect(webOriginRefusal("http://dev.example.test:3001", ["dev.example.test"])).toBeNull();
    expect(webOriginRefusal("http://DEV.example.test", ["Dev.Example.Test"])).toBeNull();
  });

  const refused: [string, unknown, RegExp][] = [
    ["empty", "", /scheme and authority/],
    ["no scheme", "app.example.test", /scheme and authority/],
    ["another scheme", "ftp://app.example.test", /scheme and authority/],
    ["a path", "https://app.example.test/999", /scheme and authority/],
    ["a query", "https://app.example.test?x", /scheme and authority/],
    ["userinfo", "https://u:p@app.example.test", /scheme and authority/],
    ["a wildcard", "https://*.example.test", /scheme and authority/],
    ["port 0", "https://app.example.test:0", /scheme and authority/],
    ["whitespace", " https://app.example.test", /scheme and authority/],
    ["a non-ASCII host", "https://bücher.example.test", /scheme and authority/],
    ["http on an unlisted host", "http://app.example.test", /plain http/],
  ];
  for (const [what, origin, reason] of refused) {
    it(`refuses ${what}, echoing the entry with a reason`, () => {
      const refusal = webOriginRefusal(origin);
      expect(refusal).not.toBeNull();
      expect(refusal!.entry).toBe(origin);
      expect(refusal!.reason).toMatch(reason);
      expect(String(refusal)).toBe(`${JSON.stringify(origin)}: ${refusal!.reason}`);
    });
  }

  it("refuses an entry that cannot be formatted rather than throwing", () => {
    const { proxy, revoke } = Proxy.revocable({}, {});
    revoke();
    expect(webOriginRefusal(proxy)?.entry).toBe("[object]");
    expect(developmentHttpHostRefusal(proxy)?.entry).toBe("[object]");
  });

  it("refuses a non-string rather than throwing", () => {
    for (const origin of [1, null, undefined, {}]) {
      expect(webOriginRefusal(origin)).toEqual({ entry: String(origin), reason: "is not a string" });
    }
  });

  it("counts only the development hosts the development-host check accepts", () => {
    const http = "http://dev.example.test:3001";
    expect(webOriginRefusal(http, ["dev.example.test:3001"])).toMatchObject({ reason: expect.stringMatching(/plain http/) });
    expect(webOriginRefusal(http, ["*.example.test", "http://dev.example.test"])).not.toBeNull();
    expect(webOriginRefusal(http, ["dev.example.test:3001", 7, "dev.example.test"])).toBeNull();
    expect(webOriginRefusal(http, "dev.example.test" as unknown as string[])).not.toBeNull();
  });

  // Parity: over one table, the constructor refuses an origin exactly when the
  // public check does, given the development-host list the app would build
  // after filtering its candidates with developmentHttpHostRefusal.
  const devCandidates: unknown[] = ["dev.example.test", "LAN.Example.Test", "bad.example.test:3001", "*.wild.test", 9];
  const origins: unknown[] = [
    "https://app.example.test", "https://APP.example.test", "https://app.example.test/", "https://app.example.test:8443",
    "https://app.example.test:443", "http://app.example.test", "http://dev.example.test", "http://DEV.example.test:3001",
    "http://lan.example.test", "http://bad.example.test:3001", "http://x.wild.test", "http://localhost:3000",
    "http://127.0.0.1", "https://app.example.test/999", "https://app.example.test//", "https://app.example.test?x",
    "https://app.example.test#x", "https://u@app.example.test", "https://*.example.test", "", " https://app.example.test",
    "https://app.example.test ", "https://bücher.example.test", "ftp://app.example.test", "https://", "https://app.example.test:",
    "https://app.example.test:0", "https://app.example.test:65536", "app.example.test", 42, null,
  ];
  const filtered = devCandidates.filter((h) => developmentHttpHostRefusal(h) === null) as string[];

  it("filtering the development-host table leaves the valid entries", () => {
    expect(filtered).toEqual(["dev.example.test", "LAN.Example.Test"]);
  });

  it.each(origins.map((origin) => [JSON.stringify(origin) ?? String(origin), origin] as const))(
    "constructor and check agree on %s",
    (_label, origin) => {
      let constructorRefused = false;
      try {
        fixture({ webOrigins: [origin as string], developmentHttpHosts: filtered });
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("usage");
        constructorRefused = true;
      }
      expect(constructorRefused).toBe(webOriginRefusal(origin, devCandidates) !== null);
      expect(webOriginRefusal(origin, devCandidates)).toEqual(webOriginRefusal(origin, filtered));
    },
  );
});
