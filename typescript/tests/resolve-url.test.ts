/**
 * URL resolution (SPEC section 25): every shared conformance vector, plus the
 * TypeScript surface: the client method, its typed result, how it reads the
 * client's configuration, and the generated table's freshness against the spec.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, it, expect } from "vitest";
import { BasecampError, createBasecampClient, type ResolvedUrl } from "../src/index.js";
import { RESOURCE_ORIGIN_FAMILIES, RESOURCE_ROUTES } from "../src/generated/resource-routes.js";

interface Vector {
  name: string;
  url: string;
  origins?: string[];
  expect: {
    error?: string;
    outcome?: string;
    kind?: string;
    operation?: string;
    account_id?: string;
    bucket_id?: number;
    params?: { name: string; value: number | string }[];
    anchor?: number;
    has_unapplied_query?: boolean;
  };
}

const repo = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url));
const vectors = JSON.parse(readFileSync(repo("conformance/vectors/url-resolution.json"), "utf8")) as {
  config: { base_url: string; account_id: string };
  cases: Vector[];
};

const client = createBasecampClient({
  accountId: vectors.config.account_id,
  accessToken: "tok",
  baseUrl: vectors.config.base_url,
});

const baseUrlVectors = JSON.parse(
  readFileSync(repo("conformance/vectors/url-resolution-base-urls.json"), "utf8"),
) as { cases: { name: string; base_url: string; url: string; client_may_refuse?: boolean; expect: { outcome: string } }[] };

describe("resolveUrl base-URL conformance (conformance/vectors/url-resolution-base-urls.json)", () => {
  it("has cases", () => {
    expect(baseUrlVectors.cases.length).toBeGreaterThan(0);
  });

  it.each(baseUrlVectors.cases.map((c) => [c.name, c] as const))("%s", (_name, c) => {
    let built: ReturnType<typeof createBasecampClient> | undefined;
    try {
      built = createBasecampClient({ accountId: "1234567", accessToken: "tok", baseUrl: c.base_url });
    } catch {
      // A base URL the client refuses contributes no origin.
      expect(c.client_may_refuse || c.expect.outcome === "foreign").toBe(true);
      return;
    }
    expect(built.resolveUrl(c.url).outcome).toBe(c.expect.outcome);
  });
});

describe("resolveUrl conformance (conformance/vectors/url-resolution.json)", () => {
  it("has the cases", () => {
    expect(vectors.cases.length).toBe(460);
  });

  it.each(vectors.cases.map((c) => [c.name, c] as const))("%s", (_name, c) => {
    const resolve = () => client.resolveUrl(c.url, c.origins ? { origins: c.origins } : undefined);
    if (c.expect.error) {
      expect(c.expect.error).toBe("usage");
      let thrown: unknown;
      try {
        resolve();
      } catch (error) {
        thrown = error;
      }
      expect(thrown).toBeInstanceOf(BasecampError);
      expect((thrown as BasecampError).code).toBe("usage");
      return;
    }
    const got = resolve();
    // The whole value, so an extra or missing member fails as surely as a wrong one.
    expect(got).toStrictEqual(expected(c));
  });
});

function expected(c: Vector): ResolvedUrl {
  const e = c.expect;
  switch (e.outcome) {
    case "resource": {
      const params: Record<string, number | string> = {};
      for (const p of e.params ?? []) params[p.name] = p.value;
      const resource: Record<string, unknown> = { kind: e.kind, operation: e.operation };
      if (e.bucket_id !== undefined) resource.bucketId = e.bucket_id;
      resource.params = params;
      if (e.anchor !== undefined) resource.anchor = e.anchor;
      if (e.has_unapplied_query) resource.hasUnappliedQuery = true;
      return { outcome: "resource", accountId: e.account_id!, resource } as ResolvedUrl;
    }
    case "other_account":
      return { outcome: "other_account", accountId: e.account_id! };
    case "unrecognized":
      return e.account_id === undefined ? { outcome: "unrecognized" } : { outcome: "unrecognized", accountId: e.account_id };
    case "foreign":
      return { outcome: "foreign" };
    case "invalid":
      return { outcome: "invalid" };
    default:
      throw new Error(`vector ${c.name}: unknown outcome ${e.outcome}`);
  }
}

describe("resolveUrl surface", () => {
  it("narrows on kind to typed params for the generated read", () => {
    const r = client.resolveUrl("https://app.basecamp.com/1234567/buckets/41/todos/1069#__recording_1071");
    if (r.outcome !== "resource" || r.resource.kind !== "Todo") throw new Error(`unexpected ${JSON.stringify(r)}`);
    const todoId: number = r.resource.params.todoId;
    const operation: "GetTodo" = r.resource.operation;
    expect([todoId, operation, r.resource.bucketId, r.resource.anchor]).toEqual([1069, "GetTodo", 41, 1071]);
  });

  it("keeps params in the operation's label order", () => {
    const r = client.resolveUrl("https://3.basecamp.com/1234567/buckets/1/schedule_entries/2/occurrences/20240229");
    if (r.outcome !== "resource" || r.resource.kind !== "ScheduleEntryOccurrence") throw new Error("not an occurrence");
    expect(Object.keys(r.resource.params)).toEqual(["entryId", "date"]);
    expect(r.resource.params.date).toBe("2024-02-29");
  });

  it("returns frozen values", () => {
    const r = client.resolveUrl("https://3.basecamp.com/1234567/buckets/1/todos/2");
    expect(Object.isFrozen(r)).toBe(true);
    if (r.outcome !== "resource") throw new Error("not a resource");
    expect(Object.isFrozen(r.resource)).toBe(true);
    expect(Object.isFrozen(r.resource.params)).toBe(true);
  });

  it("is not an enumerable member of the client", () => {
    expect(Object.keys(client)).not.toContain("resolveUrl");
  });

  it("reads the default baseUrl, which carries the account path, by its origin alone", () => {
    const c = createBasecampClient({ accountId: "1234567", accessToken: "tok" });
    expect(c.resolveUrl("https://app.basecamp.com/1234567/projects/5").outcome).toBe("resource");
  });

  it("compares the account with the accountId option, not baseUrl's path", () => {
    const c = createBasecampClient({ accountId: "7654321", accessToken: "tok", baseUrl: "https://3.basecampapi.com/1234567" });
    expect(c.resolveUrl("https://3.basecampapi.com/1234567/projects/5")).toEqual({ outcome: "other_account", accountId: "1234567" });
    expect(c.resolveUrl("https://3.basecampapi.com/7654321/projects/5").outcome).toBe("resource");
  });

  it("does not widen a non-production base to the production family", () => {
    const c = createBasecampClient({ accountId: "1234567", accessToken: "tok", baseUrl: "https://staging-3.basecampapi.com/1234567" });
    expect(c.resolveUrl("https://3.basecamp.com/1234567/projects/5").outcome).toBe("foreign");
    expect(c.resolveUrl("https://app.bc4-staging.com/1234567/projects/5").outcome).toBe("foreign");
    expect(
      c.resolveUrl("https://app.bc4-staging.com/1234567/projects/5", { origins: ["https://app.bc4-staging.com"] }).outcome,
    ).toBe("resource");
  });

  it("lets origins use plain http on a configured development host, and only there", () => {
    const c = createBasecampClient({
      accountId: "1234567",
      accessToken: "tok",
      baseUrl: "http://bc3.example.test:3001/1234567",
      developmentHttpHosts: ["bc3.example.test"],
    });
    const r = c.resolveUrl("http://bc3.example.test:3000/1234567/buckets/2000001/todos/2000002", {
      origins: ["http://bc3.example.test:3000"],
    });
    expect(r.outcome === "resource" && r.resource.kind).toBe("Todo");
    expect(c.resolveUrl("http://bc3.example.test:3001/1234567/buckets/1/todos/2").outcome).toBe("resource");
    for (const origins of [["http://other.example.test"], "https://x" as unknown as string[], [42 as unknown as string]]) {
      expect(() => c.resolveUrl("x", { origins })).toThrow(BasecampError);
    }
  });

  it("judges a plain-http origin on its host as written", () => {
    // new URL would read 127.1 as 127.0.0.1, a localhost; Go reads the literal host.
    for (const origins of [["http://127.1"], ["http://example.123"]]) {
      expect(() => client.resolveUrl("http://127.1/1234567/projects/5", { origins })).toThrow(BasecampError);
    }
    expect(client.resolveUrl("http://localhost:3000/1234567/projects/5", { origins: ["http://localhost:3000"] }).outcome).toBe("resource");
  });

  it("reads the base URL's port as a decimal number", () => {
    const c = createBasecampClient({ accountId: "1234567", accessToken: "tok", baseUrl: "https://3.basecampapi.com:000443/1234567" });
    expect(c.resolveUrl("https://3.basecampapi.com/1234567/projects/5").outcome).toBe("resource");
    expect(c.resolveUrl("https://app.basecamp.com/1234567/projects/5").outcome).toBe("resource");
  });

  it("reads the base URL's host after any userinfo, through its last @", () => {
    const c = createBasecampClient({ accountId: "1234567", accessToken: "tok", baseUrl: "https://user@label@3.basecampapi.com/1234567" });
    expect(c.resolveUrl("https://app.basecamp.com/1234567/projects/5").outcome).toBe("resource");
  });

  it("checks origins before reading the URL", () => {
    expect(() => client.resolveUrl(42 as unknown as string, { origins: ["ftp://x"] })).toThrow(BasecampError);
    expect(client.resolveUrl(42 as unknown as string)).toEqual({ outcome: "invalid" });
  });
});

describe("generated route table", () => {
  it("is spec/resource-routes.json, kind for kind", () => {
    const table = JSON.parse(readFileSync(repo("spec/resource-routes.json"), "utf8")) as {
      origin_families: { origins: string[] }[];
      kinds: {
        kind: string;
        operation: string;
        labels: { name: string; type: string }[];
        paths: string[];
        query_filters: boolean;
      }[];
    };
    expect(RESOURCE_ROUTES.map((r) => ({ ...r, labels: r.labels.map((l) => ({ ...l })), paths: [...r.paths] }))).toEqual(
      table.kinds.map((k) => ({
        kind: k.kind,
        operation: k.operation,
        labels: k.labels.map((l) => ({ name: l.name, date: l.type === "date" })),
        paths: k.paths,
        queryFilters: k.query_filters,
      })),
    );
    expect(RESOURCE_ORIGIN_FAMILIES).toEqual(table.origin_families.map((f) => f.origins));
  });
});
