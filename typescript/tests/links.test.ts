/**
 * SPEC section 24 "Link Validation", tested on the validator itself: every
 * refusal is a usage error raised before anything could be sent.
 */
import { describe, it, expect } from "vitest";
import { appOrigin, validateLink, type LinkContext } from "../src/links.js";
import { BasecampError } from "../src/errors.js";
import { bookmarkLink, LINK_KINDS, subscriptionLink } from "../src/generated/links.js";

const API: LinkContext = { baseUrl: "https://3.basecampapi.com/999", accountId: "999" };
const LOCAL: LinkContext = { baseUrl: "http://localhost:9876/999", accountId: "999" };

const SGID = "BAh7BkkiCGdpZAY6BkVU--0a1b2c";

function refusal(fn: () => unknown): BasecampError {
  try {
    fn();
  } catch (err) {
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("usage");
    return err as BasecampError;
  }
  throw new Error("expected a usage refusal, got a URL");
}

describe("validateLink", () => {
  it("accepts a link on the API origin and returns it unchanged", () => {
    const url = validateLink(`https://3.basecampapi.com/999/my/bookmarks/${SGID}.json`, "Bookmark", "my/bookmarks/*", API);
    expect(url.href).toBe(`https://3.basecampapi.com/999/my/bookmarks/${SGID}.json`);
  });

  it("refuses a relative link", () => {
    refusal(() => validateLink(`/999/my/bookmarks/${SGID}.json`, "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses a string that is not a URL, and a URL with no host", () => {
    refusal(() => validateLink("not a url", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink("", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink("mailto:someone@example.com", "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses another origin", () => {
    refusal(() => validateLink(`https://evil.example.com/999/my/bookmarks/${SGID}.json`, "Bookmark", "my/bookmarks/*", API));
    // A host that merely starts with the API host is another origin.
    refusal(() => validateLink(`https://3.basecampapi.com.evil.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
    // So is another port.
    refusal(() => validateLink(`https://3.basecampapi.com:8443/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses an http downgrade of the API origin", () => {
    refusal(() => validateLink(`http://3.basecampapi.com/999/my/bookmarks/${SGID}.json`, "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses a link for another account", () => {
    const err = refusal(() =>
      validateLink(`https://3.basecampapi.com/1234/my/bookmarks/${SGID}.json`, "Bookmark", "my/bookmarks/*", API));
    expect(err.message).toContain("account 999");
  });

  it("refuses an account id that only starts or ends like the client's", () => {
    refusal(() => validateLink(`https://3.basecampapi.com/9999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`https://3.basecampapi.com//999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses a link whose path ends in another kind's suffix", () => {
    refusal(() => validateLink(`https://3.basecampapi.com/999/my/bookmarks/${SGID}.json`, "Unread", "my/unreads/*", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/subscription.json", "BubbleUp", "bubble_up", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/subtasks/7/completion.json", "TodoCompletion", "todos/*/completion", API));
  });

  it("matches * against exactly one non-empty segment", () => {
    expect(validateLink("https://3.basecampapi.com/999/todos/456/completion.json", "TodoCompletion", "todos/*/completion", API).pathname)
      .toBe("/999/todos/456/completion.json");
    // Empty segment.
    refusal(() => validateLink("https://3.basecampapi.com/999/todos//completion.json", "TodoCompletion", "todos/*/completion", API));
    // Two segments.
    refusal(() => validateLink("https://3.basecampapi.com/999/todos/4/56/completion.json", "TodoCompletion", "todos/*/completion", API));
    // No segment.
    refusal(() => validateLink("https://3.basecampapi.com/999/todos/completion.json", "TodoCompletion", "todos/*/completion", API));
    // A trailing * cannot match an empty last segment either.
    refusal(() => validateLink("https://3.basecampapi.com/999/my/bookmarks/", "Bookmark", "my/bookmarks/*", API));
  });

  it("takes .json as optional on the last segment only", () => {
    expect(validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/subscription", "Subscription", "subscription", API).pathname)
      .toBe("/999/buckets/5/recordings/42/subscription");
    expect(validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/subscription.json", "Subscription", "subscription", API).pathname)
      .toBe("/999/buckets/5/recordings/42/subscription.json");
    // .json on an inner segment is not the suffix.
    refusal(() => validateLink("https://3.basecampapi.com/999/todos.json/456/completion", "TodoCompletion", "todos/*/completion", API));
    // Nor is another extension on the last one.
    refusal(() => validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/subscription.xml", "Subscription", "subscription", API));
    // Nor a trailing slash.
    refusal(() => validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/subscription/", "Subscription", "subscription", API));
  });

  it("refuses a suffix that only the account segment could complete", () => {
    // The suffix is matched after the account segment, never through it.
    const err = refusal(() => validateLink("https://3.basecampapi.com/stars", "Star", "stars", { ...API, accountId: "stars" }));
    expect(err.message).toContain("does not end in stars");
  });

  it("rewrites the app origin to the API origin, path kept", () => {
    const url = validateLink(`https://3.basecamp.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API);
    expect(url.href).toBe(`https://3.basecampapi.com/999/my/bookmarks/${SGID}`);
  });

  it("refuses a query, a fragment or userinfo, even an empty one", () => {
    const sub = "https://3.basecampapi.com/999/buckets/5/recordings/42/subscription";
    for (const link of [
      `${sub}?a=1`, `${sub}.json?a=1`, `${sub}?`,
      `${sub}#top`, `${sub}#`,
      "https://user:pw@3.basecampapi.com/999/buckets/5/recordings/42/subscription",
      "https://user@3.basecampapi.com/999/buckets/5/recordings/42/subscription",
      "https://@3.basecampapi.com/999/buckets/5/recordings/42/subscription",
      // On the app origin too, before the rewrite could drop them.
      "https://3.basecamp.com/999/buckets/5/recordings/42/subscription?a=1",
    ]) {
      refusal(() => validateLink(link, "Subscription", "subscription", API));
    }
  });

  it("refuses an empty or dot segment, as written", () => {
    const o = "https://3.basecampapi.com";
    for (const path of [
      "/999/../1234/my/bookmarks/x", "/999/./my/bookmarks/x", "/999/my/bookmarks/x/..",
      "/999/%2e%2e/1234/my/bookmarks/x", "/999/.%2E/1234/my/bookmarks/x", "/999/%2E/my/bookmarks/x",
      "/999/my//bookmarks/x", "/999/my/bookmarks/x/", "//999/my/bookmarks/x",
    ]) {
      refusal(() => validateLink(o + path, "Bookmark", "my/bookmarks/*", API));
    }
    // A raw backslash, which URL parsing would read as "/".
    refusal(() => validateLink(`${o}/999/my/bookmarks\\x`, "Bookmark", "my/bookmarks/*", API));
    // A dot that is part of a name is not a dot segment.
    expect(validateLink(`${o}/999/my/bookmarks/a..b`, "Bookmark", "my/bookmarks/*", API).pathname)
      .toBe("/999/my/bookmarks/a..b");
  });

  it("accepts an encoded slash only inside the segment * matches, unchanged byte for byte", () => {
    // A readable's sgid is standard Base64; Rails writes its "/" as %2F.
    const o = "https://3.basecampapi.com";
    for (const [path, kind, suffix] of [
      ["/999/my/unreads/AB%2Fcd%2Bef--12.json", "Unread", "my/unreads/*"],
      ["/999/my/bookmarks/AB%2fcd--12", "Bookmark", "my/bookmarks/*"],
      ["/999/my/bookmarks/AB%2Fcd--1.json", "Bookmark", "my/bookmarks/*"],
    ] as const) {
      const url = validateLink(o + path, kind, suffix, API);
      expect(url.href).toBe(o + path);
      expect(url.pathname).toBe(path);
    }
    // And through the app-host rewrite.
    expect(validateLink("https://3.basecamp.com/999/my/unreads/AB%2Fcd%2Bef--12", "Unread", "my/unreads/*", API).href)
      .toBe("https://3.basecampapi.com/999/my/unreads/AB%2Fcd%2Bef--12");
  });

  it("refuses an encoded slash anywhere else", () => {
    const o = "https://3.basecampapi.com";
    // A mid-suffix *, such as a to-do id, is not an sgid.
    refusal(() => validateLink(`${o}/999/todos/1%2F2/completion.json`, "TodoCompletion", "todos/*/completion", API));
    // A segment before the suffix.
    refusal(() => validateLink(`${o}/999/buckets/5%2F6/recordings/42/subscription`, "Subscription", "subscription", API));
    // The account segment.
    refusal(() => validateLink(`${o}/999%2F1/my/bookmarks/x`, "Bookmark", "my/bookmarks/*", API));
    // A literal suffix segment, in either case.
    refusal(() => validateLink(`${o}/999/my%2Fbookmarks/x`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`${o}/999/todos/1/completion%2fx.json`, "TodoCompletion", "todos/*/completion", API));
    // An extra segment before an otherwise matching suffix.
    refusal(() => validateLink(`${o}/999/a%2Fb/todos/1/completion.json`, "TodoCompletion", "todos/*/completion", API));
  });

  it("refuses an encoded backslash, even inside the * segment", () => {
    refusal(() => validateLink("https://3.basecampapi.com/999/my/bookmarks/AB%5Ccd", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/my/bookmarks/AB%5ccd--1.json", "Bookmark", "my/bookmarks/*", API));
  });

  it("refuses a link that URL parsing would reshape", () => {
    refusal(() => validateLink("https:3.basecampapi.com/999/my/bookmarks/x", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/my/book\tmarks/x", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(" https://3.basecampapi.com/999/my/bookmarks/x", "Bookmark", "my/bookmarks/*", API));
  });

  it("matches nothing with a segment of .json alone, inner * or last", () => {
    refusal(() => validateLink("https://3.basecampapi.com/999/todos/.json/completion.json", "TodoCompletion", "todos/*/completion", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/my/bookmarks/.json", "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink("https://3.basecampapi.com/999/buckets/5/recordings/42/.json", "Subscription", "subscription", API));
  });

  it("rewrites only the app origin the base URL implies", () => {
    refusal(() => validateLink(`https://evil.basecamp.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`https://4.basecamp.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`http://3.basecamp.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
  });

  it("still checks account and suffix after the rewrite", () => {
    refusal(() => validateLink(`https://3.basecamp.com/1234/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`https://3.basecamp.com/999/my/unreads/${SGID}`, "Bookmark", "my/bookmarks/*", API));
  });

  it("has no app origin on a localhost base URL", () => {
    expect(validateLink(`http://localhost:9876/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", LOCAL).origin)
      .toBe("http://localhost:9876");
    refusal(() => validateLink(`https://3.basecamp.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", LOCAL));
    refusal(() => validateLink(`https://3.basecampapi.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", LOCAL));
  });

  it("refuses when there is no client context to check against", () => {
    refusal(() => validateLink(`https://3.basecampapi.com/999/my/bookmarks/${SGID}`, "Bookmark", "my/bookmarks/*", undefined));
  });

  it("refuses a non-string from untyped callers", () => {
    refusal(() => validateLink(42 as unknown as string, "Bookmark", "my/bookmarks/*", API));
  });
});

describe("validateLink: the string as written (SPEC section 24 step 1)", () => {
  const o = "https://3.basecampapi.com";
  const ok = `${o}/999/my/bookmarks/x.json`;
  const check = (link: string) => validateLink(link, "Bookmark", "my/bookmarks/*", API);

  it("refuses every character at or below U+0020, and U+007F, never trimming", () => {
    for (const c of [" ", "\t", "\r", "\n", "\u0000", "\u001f", "\u007f"]) {
      refusal(() => check(c + ok));
      refusal(() => check(ok + c));
      refusal(() => check(`${o}/999/my/book${c}marks/x`));
    }
  });

  it("refuses a non-ASCII character", () => {
    refusal(() => check(`${o}/999/my/bookmarks/caf\u00e9`));
    refusal(() => check(`https://3.basecampap\u0131.com/999/my/bookmarks/x`));
    refusal(() => check(`${o}/999/my/bookmarks/x\u00a0`));
  });

  it("refuses a backslash before the path", () => {
    refusal(() => check("https://3.basecampapi.com\\999/my/bookmarks/x"));
    refusal(() => check("https://3.basecampapi.com\\1234/999/my/bookmarks/x"));
    refusal(() => check("https:\\\\3.basecampapi.com/999/my/bookmarks/x"));
  });

  it("refuses a % not followed by two hex digits", () => {
    refusal(() => check(`${o}/999/my/bookmarks/AB%2`));
    refusal(() => check(`${o}/999/my/bookmarks/AB%zzcd`));
    refusal(() => check(`${o}/999/my/bookmarks/AB%`));
    expect(check(`${o}/999/my/bookmarks/AB%2Bcd`).pathname).toBe("/999/my/bookmarks/AB%2Bcd");
  });

  it("refuses a port that is not plain decimal digits", () => {
    refusal(() => check("https://3.basecampapi.com:+443/999/my/bookmarks/x"));
    refusal(() => check("https://3.basecampapi.com:0x1bb/999/my/bookmarks/x"));
    refusal(() => check("https://3.basecampapi.com:/999/my/bookmarks/x"));
    refusal(() => check("https://3.basecampapi.com:0/999/my/bookmarks/x"));
    // The default port written out is the same origin.
    expect(check("https://3.basecampapi.com:443/999/my/bookmarks/x").href).toBe(`${o}/999/my/bookmarks/x`);
  });

  it("sends to the configured origin, never the link's spelling of it", () => {
    const url = check("HTTPS://3.BASECAMPAPI.COM/999/my/bookmarks/x");
    expect(url.href).toBe(`${o}/999/my/bookmarks/x`);
    expect(check("https://3.basecampapi.com:443/999/my/bookmarks/x").host).toBe("3.basecampapi.com");
  });
});

describe("validateLink: the last segment and an sgid's encoded slash (step 6)", () => {
  const o = "https://3.basecampapi.com";
  it("lets the last segment lose one .json at most", () => {
    refusal(() => validateLink(`${o}/999/my/bookmarks/.json.json`, "Bookmark", "my/bookmarks/*", API));
    refusal(() => validateLink(`${o}/999/buckets/5/recordings/42/subscription.json.json`, "Subscription", "subscription", API));
    expect(validateLink(`${o}/999/my/bookmarks/x.json.json`, "Bookmark", "my/bookmarks/*", API).pathname)
      .toBe("/999/my/bookmarks/x.json.json");
  });

  it("refuses an empty or dot part between an sgid's encoded slashes", () => {
    for (const sgid of ["AB%2F", "%2FAB", "AB%2F%2Fcd", "AB%2F..%2Fcd", "AB%2F.%2Fcd", "AB%2F%2e%2E%2Fcd", "AB%2F.%2e", "AB%2F.json", "AB%2F..json"]) {
      refusal(() => validateLink(`${o}/999/my/bookmarks/${sgid}`, "Bookmark", "my/bookmarks/*", API));
    }
    expect(validateLink(`${o}/999/my/unreads/AB%2Fcd%2fef.json`, "Unread", "my/unreads/*", API).pathname)
      .toBe("/999/my/unreads/AB%2Fcd%2fef.json");
  });
});

describe("validateLink: refusals keep secrets out (SPEC section 9)", () => {
  const o = "https://3.basecampapi.com";
  for (const link of [
    "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
    `${o}/999/my/bookmarks/x.json?token=s3cr3t`,
    `${o}/999/my/bookmarks/x.json#s3cr3t`,
    `${o}/1234/my/bookmarks/x.json?token=s3cr3t`,
    "https://user:s3cr3t@evil.example.com/999/my/bookmarks/x.json",
    "user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
  ]) {
    it(`never names userinfo, query or fragment: ${link.replace("s3cr3t", "…")}`, () => {
      const err = refusal(() => validateLink(link, "Bookmark", "my/bookmarks/*", API));
      expect(JSON.stringify({ m: err.message, h: err.hint })).not.toContain("s3cr3t");
    });
  }
});

describe("appOrigin", () => {
  it("maps <label>.basecampapi.com to https://<label>.basecamp.com", () => {
    expect(appOrigin("https://3.basecampapi.com/999")).toBe("https://3.basecamp.com");
    expect(appOrigin("https://staging.basecampapi.com")).toBe("https://staging.basecamp.com");
  });

  it("has none for any other host", () => {
    expect(appOrigin("http://localhost:9876/999")).toBeNull();
    expect(appOrigin("https://a.b.basecampapi.com/999")).toBeNull();
    expect(appOrigin("https://basecampapi.com/999")).toBeNull();
    expect(appOrigin("https://3.basecampapi.com.evil.com/999")).toBeNull();
    expect(appOrigin("not a url")).toBeNull();
  });
});

describe("link constructors", () => {
  it("keep the string exactly as given", () => {
    const s = "https://3.basecamp.com/999/buckets/5/recordings/42/subscription";
    expect(subscriptionLink(s)).toBe(s);
    expect(bookmarkLink(s)).toBe(s);
  });

  it("refuse a non-string from untyped callers", () => {
    expect(() => bookmarkLink(undefined as unknown as string)).toThrow(BasecampError);
  });

  it("cover every kind the spec declares", () => {
    expect([...LINK_KINDS]).toEqual([
      "Bookmark", "BubbleUp", "Star", "Subscription", "SubtaskCompletion", "TodoCompletion", "Unread",
    ]);
  });
});
