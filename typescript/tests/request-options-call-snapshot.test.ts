/**
 * SPEC §13: a call's caller headers are a per-call snapshot. A second call
 * made with the same options object after the caller edited its headers
 * sends the new value, and never changes what the first call, still running,
 * sends on its later pages.
 */
import { describe, it, expect } from "vitest";
import { createBasecampClient, type BasecampClient, type RequestOptions } from "../src/index.js";

const API = "https://3.basecampapi.com/999";

const project = (id: number) => ({
  id,
  name: `P${id}`,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
});

function json(body: unknown, headers: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), { status: 200, headers: { "Content-Type": "application/json", ...headers } });
}

type Sent = { url: string; tenant: string | null };

function harness(stack: "default" | "executor") {
  const sent: Sent[] = [];
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  let firstPageSeen!: () => void;
  const firstPage = new Promise<void>((resolve) => { firstPageSeen = resolve; });
  const answer = async (url: string, tenant: string | null): Promise<Response> => {
    sent.push({ url, tenant });
    const u = new URL(url);
    if (u.pathname.endsWith("/projects.json") && !u.searchParams.has("page")) {
      firstPageSeen();
      await gate;
      return json([project(1)], { Link: `<${API}/projects.json?page=2>; rel="next"` });
    }
    if (u.searchParams.get("page") === "2") return json([project(2)]);
    return json(project(9));
  };
  const client: BasecampClient = stack === "default"
    ? createBasecampClient({
        accountId: "999", accessToken: "tok", baseUrl: API, enableRetry: false,
        fetch: async (r) => answer((r as Request).url, (r as Request).headers.get("X-Tenant")),
      })
    : createBasecampClient({
        accountId: "999", baseUrl: API,
        executor: async (r) => answer(r.url, r.headers.get("X-Tenant")),
      });
  return { client, sent, release, firstPage };
}

for (const stack of ["default", "executor"] as const) {
  describe(`caller headers on the ${stack} stack`, () => {
    it("are snapshotted per call, not per options object", async () => {
      const { client, sent, release, firstPage } = harness(stack);
      const headers: Record<string, string> = { "X-Tenant": "a" };
      const options: RequestOptions = { headers };

      const walk = client.projects.list(undefined, options);
      await firstPage;
      // The caller edits the shared options and starts another call with them.
      headers["X-Tenant"] = "b";
      await client.projects.get(9, options);
      release();
      await walk;

      const byUrl = (pred: (u: URL) => boolean) => sent.filter((s) => pred(new URL(s.url))).map((s) => s.tenant);
      expect(byUrl((u) => u.pathname.endsWith("/projects.json"))).toEqual(["a", "a"]);
      expect(byUrl((u) => /\/projects\/9(\.json)?$/.test(u.pathname))).toEqual(["b"]);
    });

    it("are snapshotted for options that began with no headers", async () => {
      const { client, sent, release, firstPage } = harness(stack);
      const options: RequestOptions = {};

      const walk = client.projects.list(undefined, options);
      await firstPage;
      // The caller gives the shared options headers and starts another call with them.
      (options as { headers?: Record<string, string> }).headers = { "X-Tenant": "b" };
      await client.projects.get(9, options);
      release();
      await walk;

      const byUrl = (pred: (u: URL) => boolean) => sent.filter((s) => pred(new URL(s.url))).map((s) => s.tenant);
      expect(byUrl((u) => u.pathname.endsWith("/projects.json"))).toEqual([null, null]);
      expect(byUrl((u) => /\/projects\/9(\.json)?$/.test(u.pathname))).toEqual(["b"]);
    });
  });
}
