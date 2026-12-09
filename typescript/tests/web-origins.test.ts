/** The `webOrigins` option (SPEC section 24 step 2, section 25 acceptedOrigins). */
import { describe, it, expect } from "vitest";
import { createBasecampClient, type BasecampClientOptions } from "../src/client.js";
import { BasecampError } from "../src/errors.js";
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
