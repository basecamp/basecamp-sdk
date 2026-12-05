/**
 * The ETag store keeps a page's final URL with its Link (SPEC §13, §17): a
 * 304 that answers at another final URL stores that URL back with the rest,
 * so a later cache-only walk resolves the stored relative Link against the
 * same URL the revalidated walk did.
 */
import { describe, it, expect } from "vitest";
import { CACHE_POLICY, createBasecampClient } from "../src/index.js";

const API = "https://3.basecampapi.com/999";

const project = (id: number) => ({ id, name: `P${id}`, status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" });

function at(url: string, response: Response): Response {
  Object.defineProperty(response, "url", { value: url });
  return response;
}

const page = (url: string, ids: number[], etag: string, link?: string) =>
  at(url, new Response(JSON.stringify(ids.map(project)), {
    status: 200,
    headers: { "Content-Type": "application/json", ETag: etag, ...(link ? { Link: link } : {}) },
  }));

describe("ETag store final URL", () => {
  it("a 304 at a new final URL is stored back, and a cache-only walk resolves against it", async () => {
    const link = '<next.json?page=2>; rel="next"';
    let firstPages = 0;
    const sent: string[] = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (input) => {
        const url = new URL((input as Request).url);
        sent.push(url.pathname + url.search);
        if (url.pathname.endsWith("/projects.json")) {
          // The first walk's page 1 ends at /a; its revalidation ends at /b.
          return firstPages++ === 0
            ? page(`${API}/a/projects.json`, [1], '"p1"', link)
            : at(`${API}/b/projects.json`, new Response(null, { status: 304, headers: { ETag: '"p1"', Link: link } }));
        }
        if (url.pathname === "/999/a/next.json") return page(url.href, [2], '"a2"');
        if (url.pathname === "/999/b/next.json") return page(url.href, [3], '"b2"');
        throw new Error(`unexpected send: ${url.href}`);
      },
    });

    expect((await client.projects.list()).map((p) => p.id)).toEqual([1, 2]);
    expect((await client.projects.list()).map((p) => p.id)).toEqual([1, 3]);
    const before = sent.length;

    const cached = await client.projects.list(undefined, { values: { [CACHE_POLICY]: "cache-only" } });
    expect(sent.length).toBe(before);
    expect(cached.map((p) => p.id)).toEqual([1, 3]);
  });
});
