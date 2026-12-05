/**
 * SPEC §13 walk rule: a next link resolves against the page's final URL (the
 * executor's url when it set one) and is validated against the CONFIGURED base
 * URL with §8's check, refused with the default stack's error. An absolute
 * link back to the API origin after a redirect is followed; a link on the
 * origin the page was redirected to is not.
 */
import { describe, it, expect } from "vitest";
import { BasecampError, createBasecampClient, type BasecampClient } from "../src/index.js";

const API = "https://3.basecampapi.com/999";
const CDN = "https://cdn.example";

interface Page { body: unknown; link?: string; finalUrl?: string }

function respond(page: Page, requestUrl: string): Response {
  const response = new Response(JSON.stringify(page.body), {
    status: 200,
    headers: { "Content-Type": "application/json", ...(page.link ? { Link: `<${page.link}>; rel="next"` } : {}) },
  });
  Object.defineProperty(response, "url", { value: page.finalUrl ?? requestUrl });
  return response;
}

type Stack = "default" | "executor";

function clientOn(stack: Stack, pages: Page[]): { client: BasecampClient; urls: string[] } {
  const urls: string[] = [];
  let i = 0;
  const next = (url: string) => {
    urls.push(url);
    const page = pages[i++];
    if (!page) throw new Error(`unscripted request ${url}`);
    return respond(page, url);
  };
  const client = stack === "default"
    ? createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API, enableRetry: false, fetch: async (r) => next(r.url) })
    : createBasecampClient({ accountId: "999", baseUrl: API, executor: async (r) => next(r.url) });
  return { client, urls };
}

const walks = {
  "followPagination (projects.list)": {
    path: "/projects.json",
    page: (id: number) => [{ id, name: `P${id}`, status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" }],
    run: (c: BasecampClient) => c.projects.list().then((r) => r.map((p) => p.id)),
  },
  "followPaginationWrapped (reports.personProgress)": {
    path: "/reports/users/progress/7.json",
    page: (id: number) => ({ person: { id: 7, name: "P" }, events: [{ id }] }),
    run: (c: BasecampClient) => c.reports.personProgress(7).then((r) => r.events.map((e) => e.id)),
  },
};

const error = (promise: Promise<unknown>) => promise.then(() => undefined, (e: unknown) => e);

for (const stack of ["default", "executor"] as const) {
  for (const [name, walk] of Object.entries(walks)) {
    describe(`${name} on the ${stack} stack`, () => {
      it("follows an absolute link back to the API origin after page 1 was redirected", async () => {
        const { client, urls } = clientOn(stack, [
          { body: walk.page(1), finalUrl: `${CDN}/999${walk.path}`, link: `${API}${walk.path}?page=2` },
          { body: walk.page(2) },
        ]);
        expect(await walk.run(client)).toEqual([1, 2]);
        expect(urls[1]).toBe(`${API}${walk.path}?page=2`);
      });

      it("refuses a relative link that resolves onto the redirected origin, with the default stack's error", async () => {
        // The default stack's refusal of the same link, served without a redirect.
        const reference = await error(walk.run(clientOn("default", [
          { body: walk.page(1), link: `${CDN}/999${walk.path}?page=2` },
        ]).client));
        expect(reference).toBeInstanceOf(BasecampError);
        expect((reference as BasecampError).code).toBe("api_error");

        const { client, urls } = clientOn(stack, [
          { body: walk.page(1), finalUrl: `${CDN}/999${walk.path}`, link: `/999${walk.path}?page=2` },
        ]);
        const refused = await error(walk.run(client));
        expect(refused).toBeInstanceOf(BasecampError);
        expect((refused as BasecampError).code).toBe((reference as BasecampError).code);
        expect((refused as BasecampError).message).toBe((reference as BasecampError).message);
        expect(urls).toHaveLength(1);
      });

      // Ported from Go's TestExecutor_WalksResolveAgainstFinalURLAndCheckTheAPIOrigin
      // (go/pkg/basecamp/executor_test.go): an executor's final URL carries no
      // redirect history, and the walk still resolves against it and checks the
      // API origin (SPEC section 8, after "Cross-origin pagination Link headers
      // are rejected").
      it("resolves each relative link against its own page's final URL", async () => {
        const { client, urls } = clientOn(stack, [
          { body: walk.page(1), finalUrl: `${API}/moved/first.json`, link: "next.json?page=2" },
          { body: walk.page(2), finalUrl: `${API}/elsewhere/second.json`, link: "after.json?page=3" },
          { body: walk.page(3) },
        ]);
        expect(await walk.run(client)).toEqual([1, 2, 3]);
        expect(urls.slice(1)).toEqual([`${API}/moved/next.json?page=2`, `${API}/elsewhere/after.json?page=3`]);
      });

      it("refuses an absolute link on the final URL's foreign origin, with the default stack's error", async () => {
        const foreign = `${CDN}/999${walk.path}?page=2`;
        const reference = await error(walk.run(clientOn("default", [{ body: walk.page(1), link: foreign }]).client));
        const { client, urls } = clientOn(stack, [
          { body: walk.page(1), finalUrl: `${CDN}/999${walk.path}`, link: foreign },
        ]);
        const refused = await error(walk.run(client));
        expect(refused).toBeInstanceOf(BasecampError);
        expect((refused as BasecampError).code).toBe((reference as BasecampError).code);
        expect((refused as BasecampError).message).toBe((reference as BasecampError).message);
        expect(urls).toHaveLength(1);
      });
    });
  }
}
