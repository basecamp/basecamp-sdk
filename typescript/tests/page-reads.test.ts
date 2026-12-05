/**
 * Single-page reads (SPEC section 8, "Single-Page Reads"): the page siblings of
 * link-paginated operations, exercised on projects.listPage (bare array) and
 * reports.personProgressPage (wrapped).
 */
import { describe, it, expect, beforeEach, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient } from "../src/client.js";
import type { BasecampClient } from "../src/client.js";
import { BasecampError } from "../src/errors.js";
import type { BasecampHooks, OperationInfo } from "../src/hooks.js";
import { ProjectsService } from "../src/generated/services/projects.js";

const ORIGIN = "https://3.basecampapi.com";
const BASE_URL = `${ORIGIN}/12345`;

const project = (id: number) => ({
  id,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
  name: `Project ${id}`,
  url: `${BASE_URL}/projects/${id}.json`,
  app_url: `https://3.basecamp.com/12345/projects/${id}`,
});

const event = (id: number) => ({ id, kind: "todo_created", created_at: "2025-01-01T00:00:00Z" });

interface Seen {
  url: string;
  authorization: string | null;
}

/**
 * Serves `responses` in order on every request to ANY origin, recording each:
 * a request that escaped to another origin is seen and counted, not lost.
 */
function serve(responses: Array<() => Response>): Seen[] {
  const seen: Seen[] = [];
  server.use(
    http.all("*", ({ request }) => {
      seen.push({ url: request.url, authorization: request.headers.get("Authorization") });
      const next = responses[seen.length - 1];
      return next ? next() : HttpResponse.json({ error: "unexpected request" }, { status: 500 });
    }),
  );
  return seen;
}

async function refusal(promise: Promise<unknown>): Promise<BasecampError> {
  const err = await promise.then(
    () => undefined,
    (e: unknown) => e,
  );
  expect(err).toBeInstanceOf(BasecampError);
  return err as BasecampError;
}

describe("projects.listPage", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
  });

  it("reads one page and returns its continuation and total count", async () => {
    const seen = serve([
      () =>
        HttpResponse.json([project(1), project(2)], {
          headers: { Link: `</12345/projects.json?page=2>; rel="next"`, "X-Total-Count": "75" },
        }),
      () => HttpResponse.json([project(3)]),
    ]);

    const page = await client.projects.listPage();

    expect(seen).toHaveLength(1);
    expect(new URL(seen[0]!.url).pathname).toBe("/12345/projects.json");
    expect(page.items.map((p) => p.id)).toEqual([1, 2]);
    expect(page.next).toBe(`${BASE_URL}/projects.json?page=2`);
    expect(page.hasNext).toBe(true);
    expect(page.totalCount).toBe(75);
  });

  it("reports the last page with no continuation and a null total count", async () => {
    serve([() => HttpResponse.json([project(1)])]);

    const page = await client.projects.listPage();

    expect(page.items).toHaveLength(1);
    expect(page.next).toBeNull();
    expect(page.hasNext).toBe(false);
    expect(page.totalCount).toBeNull();
  });

  it("resolves a relative next link against the URL the response answered", async () => {
    serve([() => HttpResponse.json([project(1)], { headers: { Link: `<projects.json?page=2>; rel="next"` } })]);

    const page = await client.projects.listPage();

    expect(page.next).toBe(`${BASE_URL}/projects.json?page=2`);
  });

  it("needs a walk-required query option only without a continuation", async () => {
    const seen = serve([() => HttpResponse.json([])]);

    await client.search.searchPage({ continuation: `${BASE_URL}/search.json?q=hello&page=2` });

    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/search.json?q=hello&page=2`]);
    const err = await refusal(client.search.searchPage());
    expect(err.code).toBe("usage");
    expect(err.message).toContain("q is required unless a continuation is given");
    await expect(client.recordings.listPage({ continuation: "" })).rejects.toMatchObject({ code: "usage" });
    // A plain-JavaScript caller's null is no more a value than undefined.
    await expect(client.search.searchPage({ q: null as unknown as string })).rejects.toMatchObject({ code: "usage" });
    expect(seen).toHaveLength(1);
  });

  it("sends a continuation whose query holds a bare ? verbatim", async () => {
    // getContinuation passes the continuation's path and query as the path
    // key, so it holds a `?`; only the spec's literal-query templates are
    // joined, and this one reaches the wire as the server wrote it.
    const continuation = `${BASE_URL}/search.json?q=alpha?beta&page=2`;
    const seen = serve([() => HttpResponse.json([])]);

    await client.search.searchPage({ continuation });

    expect(seen.map((s) => s.url)).toEqual([continuation]);
  });

  it("follows the continuation it returned under a base URL with a doubled trailing slash", async () => {
    // openapi-fetch drops one trailing slash from the base URL, so the first
    // request keeps the other; step 2c must expect the path it really sent.
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false, baseUrl: `${BASE_URL}//` });
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: '<?page=2>; rel="next"' } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const first = await client.projects.listPage();
    const second = await client.projects.listPage({ continuation: first.next! });

    expect(second.items.map((p) => p.id)).toEqual([2]);
    expect(seen.map((s) => new URL(s.url).pathname)).toEqual(["/12345//projects.json", "/12345//projects.json"]);
  });

  it("follows a continuation with exactly one authenticated request to that URL", async () => {
    const operations: string[] = [];
    const requests: string[] = [];
    const hooks: BasecampHooks = {
      onOperationStart: (info: OperationInfo) => operations.push(info.operation),
      onRequestStart: (info) => requests.push(info.url),
    };
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false, hooks });
    const continuation = `${BASE_URL}/projects.json?page=2&sort=name`;
    const seen = serve([() => HttpResponse.json([project(3)])]);

    // The status filter is ignored: the continuation carries its own query.
    const page = await client.projects.listPage({ status: "trashed", continuation });

    expect(seen).toHaveLength(1);
    expect(seen[0]!.url).toBe(continuation);
    expect(seen[0]!.authorization).toBe("Bearer test-token");
    expect(operations).toEqual(["ListProjects"]);
    expect(requests).toEqual([continuation]);
    expect(page.items.map((p) => p.id)).toEqual([3]);
    expect(page.next).toBeNull();
  });

  it.each([
    ["another operation", `${BASE_URL}/people.json?page=2`],
    ["another account", `${ORIGIN}/99999/projects.json?page=2`],
    ["another path under this one", `${BASE_URL}/projects.json/x?page=2`],
  ])("refuses a continuation for %s before any request (SPEC section 8, step 2c)", async (_, continuation) => {
    const requests: string[] = [];
    client = createBasecampClient({
      accountId: "12345", accessToken: "test-token", enableRetry: false,
      hooks: { onRequestStart: (info) => requests.push(info.url) },
    });
    const seen = serve([() => HttpResponse.json([project(1)])]);

    const err = await refusal(client.projects.listPage({ continuation }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
    expect(requests).toHaveLength(0);
  });

  it("round-trips the continuation through its string form", async () => {
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: `</12345/projects.json?page=2>; rel="next"` } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const first = await client.projects.listPage();
    const stored = JSON.parse(JSON.stringify({ next: first.next })) as { next: string };
    const second = await client.projects.listPage({ continuation: stored.next });

    expect(seen.map((s) => new URL(s.url).search)).toEqual(["", "?page=2"]);
    expect(second.items.map((p) => p.id)).toEqual([2]);
  });

  it("starts at a positive page and treats an empty continuation as absent", async () => {
    const seen = serve([() => HttpResponse.json([project(1)])]);

    await client.projects.listPage({ page: 3, continuation: "" });

    expect(seen).toHaveLength(1);
    expect(new URL(seen[0]!.url).searchParams.get("page")).toBe("3");
  });

  it("ignores an item cap passed from untyped code", async () => {
    serve([() => HttpResponse.json([project(1), project(2), project(3)])]);

    const page = await client.projects.listPage({ maxItems: 1 } as never);

    expect(page.items).toHaveLength(3);
  });

  it("refuses a cross-origin next link with the walk's error", async () => {
    const seen = serve([
      () =>
        HttpResponse.json([project(1)], {
          headers: { Link: `<https://evil.example.com/12345/projects.json?page=2>; rel="next"` },
        }),
    ]);

    const err = await refusal(client.projects.listPage());

    expect(err.code).toBe("api_error");
    expect(err.message).toContain("different origin");
    expect(seen).toHaveLength(1);
  });

  it.each([
    ["a cross-origin continuation", "https://evil.example.com/12345/projects.json?page=2"],
    ["a downgraded continuation", "http://3.basecampapi.com/12345/projects.json?page=2"],
    ["a continuation on another port", "https://3.basecampapi.com:8443/12345/projects.json?page=2"],
    ["a relative continuation", "/12345/projects.json?page=2"],
    ["a continuation with no host", "mailto:someone@example.com"],
    ["an unparseable continuation", "not a url"],
  ])("refuses %s with a usage error before any request", async (_label, continuation) => {
    const seen = serve([() => HttpResponse.json([project(1)])]);

    const err = await refusal(client.projects.listPage({ continuation }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
  });

  it("checks continuations strictly even against a localhost base URL", async () => {
    const local = createBasecampClient({
      accountId: "999",
      accessToken: "test-token",
      baseUrl: "http://localhost:9876/999",
      enableRetry: false,
    });

    const seen = serve([() => HttpResponse.json([project(1)])]);

    const err = await refusal(local.projects.listPage({ continuation: "http://localhost:9877/999/projects.json?page=2" }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
  });

  it("fails closed on a continuation when the service has no configured base URL", async () => {
    const seen = serve([() => HttpResponse.json([project(1)])]);
    const direct = new ProjectsService((client as unknown as { raw: never }).raw);

    const err = await refusal(direct.listPage({ continuation: `${BASE_URL}/projects.json?page=2` }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
  });

  it("maps an error response through the operation's error mapping", async () => {
    serve([() => HttpResponse.json({ error: "Not found" }, { status: 404 })]);

    const err = await refusal(client.projects.listPage({ continuation: `${BASE_URL}/projects.json?page=9` }));

    expect(err.code).toBe("not_found");
  });

  it.each([0, -1])("sends no page pin for page %d, as the walk does", async (page) => {
    const seen = serve([() => HttpResponse.json([project(1)])]);

    await client.projects.listPage({ page });

    expect(seen).toHaveLength(1);
    expect(new URL(seen[0]!.url).searchParams.has("page")).toBe(false);
  });

  it.each([
    ["42", 42],
    [" 42 ", 42],
    ["0", 0],
  ])("reads X-Total-Count %j as %d", async (header, expected) => {
    serve([() => HttpResponse.json([project(1)], { headers: { "X-Total-Count": header } })]);

    const page = await client.projects.listPage();

    expect(page.totalCount).toBe(expected);
  });

  it.each(["-3", "+3", "1_000", "1.5", "abc", "12abc", "", "99999999999999999999"])(
    "reads X-Total-Count %j as null",
    async (header) => {
      serve([() => HttpResponse.json([project(1)], { headers: { "X-Total-Count": header } })]);

      const page = await client.projects.listPage();

      expect(page.totalCount).toBeNull();
    },
  );

  it("refuses a continuation on localhost when the client is configured for another origin", async () => {
    // The transport lets http://localhost through; only the continuation's own
    // origin check refuses it, so this request would be sent without that check.
    const seen = serve([() => HttpResponse.json([project(1)])]);

    const err = await refusal(client.projects.listPage({ continuation: "http://localhost/12345/projects.json?page=2" }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
  });

  it("returns a truthy, frozen page even with no items", async () => {
    serve([() => HttpResponse.json([], { headers: { Link: `</12345/projects.json?page=2>; rel="next"` } })]);

    const page = await client.projects.listPage();

    expect(page).toBeTruthy();
    expect(page.items).toHaveLength(0);
    expect(page.hasNext).toBe(true);
    expect(Object.isFrozen(page)).toBe(true);
    expect(Object.isFrozen(page.items)).toBe(true);
    expect(() => (page.items as unknown[]).push(project(9))).toThrow(TypeError);
  });

  it("resolves next against the URL a same-origin redirect answered", async () => {
    const moved = `${BASE_URL}/moved/projects.json`;
    const seen = serve([
      () => new Response(null, { status: 302, headers: { Location: moved } }),
      () => HttpResponse.json([project(1)], { headers: { Link: `<projects.json?page=2>; rel="next"` } }),
    ]);

    const page = await client.projects.listPage();

    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/projects.json`, moved]);
    expect(page.next).toBe(`${BASE_URL}/moved/projects.json?page=2`);
  });

  it("checks next against the requested origin, not a redirect's", async () => {
    const elsewhere = "https://elsewhere.example.com/12345/projects.json";
    const seen = serve([
      () => new Response(null, { status: 302, headers: { Location: elsewhere } }),
      () => HttpResponse.json([project(1)], { headers: { Link: `<?page=2>; rel="next"` } }),
    ]);

    const err = await refusal(client.projects.listPage());

    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/projects.json`, elsewhere]);
    expect(err.code).toBe("api_error");
    expect(err.message).toContain("different origin");
  });

  it("checks a continuation's next against the continuation's origin", async () => {
    const continuation = `${BASE_URL}/projects.json?page=2`;
    serve([
      () => new Response(null, { status: 302, headers: { Location: "https://elsewhere.example.com/12345/projects.json?page=2" } }),
      () => HttpResponse.json([project(2)], { headers: { Link: `<?page=3>; rel="next"` } }),
    ]);

    const err = await refusal(client.projects.listPage({ continuation }));

    expect(err.code).toBe("api_error");
  });

  it("leaves the walk following the same links", async () => {
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: `</12345/projects.json?page=2>; rel="next"` } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const all = await client.projects.list();

    expect(all.map((p) => p.id)).toEqual([1, 2]);
    expect(seen).toHaveLength(2);
  });
});

describe("reports.personProgressPage", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
  });

  it("returns the wrapper with one page of events and its continuation", async () => {
    const seen = serve([
      () =>
        HttpResponse.json(
          { person: { id: 45678, name: "Test" }, events: [event(1), event(2)] },
          {
            headers: {
              Link: `</12345/reports/users/progress/45678.json?page=2>; rel="next"`,
              "X-Total-Count": "3",
            },
          },
        ),
      () => HttpResponse.json({ person: { id: 45678, name: "Test" }, events: [event(3)] }),
    ]);

    const result = await client.reports.personProgressPage(45678);

    expect(seen).toHaveLength(1);
    expect(result.person.id).toBe(45678);
    expect(result.events.items.map((e) => e.id)).toEqual([1, 2]);
    expect(result.events.next).toBe(`${BASE_URL}/reports/users/progress/45678.json?page=2`);
    expect(result.events.hasNext).toBe(true);
    expect(result.events.totalCount).toBe(3);
  });

  it("reports the last page with no continuation and a null total count", async () => {
    serve([() => HttpResponse.json({ person: { id: 45678, name: "Test" }, events: [event(1)] })]);

    const result = await client.reports.personProgressPage(45678);

    expect(result.events.next).toBeNull();
    expect(result.events.hasNext).toBe(false);
    expect(result.events.totalCount).toBeNull();
  });

  it("follows a continuation with exactly one request, taking the wrapper from that response", async () => {
    const continuation = `${BASE_URL}/reports/users/progress/45678.json?page=2`;
    const seen = serve([() => HttpResponse.json({ person: { id: 45678, name: "Renamed" }, events: [event(3)] })]);

    const result = await client.reports.personProgressPage(45678, { continuation });

    expect(seen.map((s) => s.url)).toEqual([continuation]);
    expect(result.person.name).toBe("Renamed");
    expect(result.events.items.map((e) => e.id)).toEqual([3]);
    expect(result.events.next).toBeNull();
  });

  it("refuses a cross-origin next link", async () => {
    const seen = serve([
      () =>
        HttpResponse.json(
          { person: { id: 45678, name: "Test" }, events: [event(1)] },
          { headers: { Link: `<https://evil.example.com/12345/reports/users/progress/45678.json?page=2>; rel="next"` } },
        ),
    ]);

    const err = await refusal(client.reports.personProgressPage(45678));

    expect(err.code).toBe("api_error");
    expect(seen).toHaveLength(1);
  });

  it.each([
    ["a cross-origin continuation", "https://evil.example.com/12345/reports/users/progress/45678.json?page=2"],
    ["a relative continuation", "/12345/reports/users/progress/45678.json?page=2"],
    ["another person's continuation", `${BASE_URL}/reports/users/progress/1.json?page=2`],
  ])("refuses %s with a usage error before any request", async (_label, continuation) => {
    const seen = serve([() => HttpResponse.json({ person: { id: 45678 }, events: [] })]);

    const err = await refusal(client.reports.personProgressPage(45678, { continuation }));

    expect(err.code).toBe("usage");
    expect(seen).toHaveLength(0);
  });
});

describe("walks (SPEC section 8: one next-link rule for walks and page reads)", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
  });

  // A service whose followed pages go out over plain fetch, so the walk's own
  // origin check is the only one between a Link header and the next request
  // (the client's fetchPage carries a second, base-URL guard of its own).
  const bareProjects = () =>
    new ProjectsService(client, undefined, (url) => fetch(url, { headers: { Accept: "application/json" } }), undefined, undefined, BASE_URL);

  it.each([0, -1])("sends no page param for page %d", async (page) => {
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: `</12345/projects.json?page=2>; rel="next"` } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const all = await client.projects.list({ page });

    expect(all.map((p) => p.id)).toEqual([1, 2]);
    expect(new URL(seen[0]!.url).searchParams.has("page")).toBe(false);
    expect(seen[0]!.url).toBe(`${BASE_URL}/projects.json`);
  });

  // The walk follows onto a path its call never built: step 2c's continuation
  // check (SPEC §8) is for page reads only, and walks never run it.
  it("resolves a relative next against the URL a same-origin redirect answered", async () => {
    const moved = `${BASE_URL}/moved/projects.json`;
    const seen = serve([
      () => new Response(null, { status: 302, headers: { Location: moved } }),
      () => HttpResponse.json([project(1)], { headers: { Link: `<projects.json?page=2>; rel="next"` } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const all = await client.projects.list();

    expect(all.map((p) => p.id)).toEqual([1, 2]);
    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/projects.json`, moved, `${moved}?page=2`]);
  });

  it("refuses a next link on the origin a first-page redirect moved to", async () => {
    const elsewhere = "https://elsewhere.example.com/12345/projects.json";
    const seen = serve([
      () => new Response(null, { status: 302, headers: { Location: elsewhere } }),
      () => HttpResponse.json([project(1)], { headers: { Link: `<${elsewhere}?page=2>; rel="next"` } }),
      () => HttpResponse.json([project(2)]),
    ]);

    const err = await refusal(bareProjects().list());

    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/projects.json`, elsewhere]);
    expect(err.code).toBe("api_error");
    expect(err.message).toContain("different origin");
  });

  it("checks each followed page's next against the URL requested for that page", async () => {
    const page2 = `${BASE_URL}/projects.json?page=2`;
    const elsewhere = "https://elsewhere.example.com/12345/projects.json?page=2";
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: `<${page2}>; rel="next"` } }),
      () => new Response(null, { status: 302, headers: { Location: elsewhere } }),
      () => HttpResponse.json([project(2)], { headers: { Link: `<?page=3>; rel="next"` } }),
      () => HttpResponse.json([project(3)]),
    ]);

    const err = await refusal(bareProjects().list());

    expect(seen.map((s) => s.url)).toEqual([`${BASE_URL}/projects.json`, page2, elsewhere]);
    expect(err.code).toBe("api_error");
    expect(err.message).toContain("different origin");
  });

  it("resolves a followed page's relative next against its same-origin redirect", async () => {
    const page2 = `${BASE_URL}/projects.json?page=2`;
    const moved = `${BASE_URL}/moved/projects.json?page=2`;
    const seen = serve([
      () => HttpResponse.json([project(1)], { headers: { Link: `<${page2}>; rel="next"` } }),
      () => new Response(null, { status: 302, headers: { Location: moved } }),
      () => HttpResponse.json([project(2)], { headers: { Link: `<?page=3>; rel="next"` } }),
      () => HttpResponse.json([project(3)]),
    ]);

    const all = await bareProjects().list();

    expect(all.map((p) => p.id)).toEqual([1, 2, 3]);
    expect(seen.at(-1)!.url).toBe(`${BASE_URL}/moved/projects.json?page=3`);
  });
});

describe("projects.listPage with the ETag cache", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
      enableCache: true,
    });
  });

  const fresh = (link: string) => () =>
    HttpResponse.json([project(1), project(2)], {
      headers: { ETag: '"v1"', Link: link, "X-Total-Count": "75" },
    });
  const notModified = (headers: Record<string, string> = {}) => () =>
    new HttpResponse(null, { status: 304, headers: { ETag: '"v1"', ...headers } });
  const page2 = `<${BASE_URL}/projects.json?page=2>; rel="next"`;

  it("keeps the next link and total count when a 304 omits them", async () => {
    // A 304 need not repeat Link or X-Total-Count; an unchanged first page
    // must not read as the last one.
    const seen = serve([fresh(page2), notModified()]);

    await client.projects.listPage();
    const page = await client.projects.listPage();

    expect(seen).toHaveLength(2);
    expect(page.items.map((p) => p.id)).toEqual([1, 2]);
    expect(page.next).toBe(`${BASE_URL}/projects.json?page=2`);
    expect(page.hasNext).toBe(true);
    expect(page.totalCount).toBe(75);
  });

  it("believes a 304's own Link, and restores it on a later 304 that omits it", async () => {
    const moved = `<${BASE_URL}/projects.json?page=2&since=later>; rel="next"`;
    serve([fresh(page2), notModified({ Link: moved }), notModified()]);

    await client.projects.listPage();
    const revalidated = await client.projects.listPage();
    const again = await client.projects.listPage();

    expect(revalidated.next).toBe(`${BASE_URL}/projects.json?page=2&since=later`);
    expect(again.next).toBe(`${BASE_URL}/projects.json?page=2&since=later`);
    expect(again.totalCount).toBe(75);
  });

  it("answers a 304 from the entry it revalidated, not one a concurrent 200 stored since", async () => {
    const page2v2 = `<${BASE_URL}/projects.json?page=2&v=2>; rel="next"`;
    let release!: () => void;
    const held = new Promise<void>((resolve) => { release = resolve; });
    const sent: Array<string | null> = [];
    const responses: Array<() => Response | Promise<Response>> = [
      fresh(page2),
      async () => {
        await held;
        return new HttpResponse(null, { status: 304, headers: { ETag: '"v1"' } });
      },
      () => HttpResponse.json([project(3)], { headers: { ETag: '"v2"', Link: page2v2, "X-Total-Count": "76" } }),
      () => new HttpResponse(null, { status: 304, headers: { ETag: '"v2"' } }),
    ];
    server.use(
      http.all("*", ({ request }) => {
        sent.push(request.headers.get("If-None-Match"));
        return responses[sent.length - 1]!();
      }),
    );

    await client.projects.listPage();
    const lagging = client.projects.listPage();
    await vi.waitFor(() => expect(sent).toHaveLength(2));
    const newer = await client.projects.listPage();
    release();
    const late = await lagging;
    const after = await client.projects.listPage();

    expect(sent).toEqual([null, '"v1"', '"v1"', '"v2"']);
    expect(newer.items.map((p) => p.id)).toEqual([3]);
    expect(late.items.map((p) => p.id)).toEqual([1, 2]);
    expect(late.next).toBe(`${BASE_URL}/projects.json?page=2`);
    expect(after.items.map((p) => p.id)).toEqual([3]);
    expect(after.next).toBe(`${BASE_URL}/projects.json?page=2&v=2`);
    expect(after.totalCount).toBe(76);
  });

  it("reads a 304 carrying Content-Length: 0 as the cached page, not an empty one", async () => {
    serve([fresh(page2), notModified({ "Content-Length": "0" })]);

    await client.projects.listPage();
    const page = await client.projects.listPage();

    expect(page.items.map((p) => p.id)).toEqual([1, 2]);
    expect(page.next).toBe(`${BASE_URL}/projects.json?page=2`);
  });

  it("leaves an entry a concurrent 200 stored under the same ETag in place of a late 304's merge", async () => {
    const newerLink = `<${BASE_URL}/projects.json?page=2&v=new>; rel="next"`;
    const lateLink = `<${BASE_URL}/projects.json?page=2&v=late>; rel="next"`;
    let release!: () => void;
    const held = new Promise<void>((resolve) => { release = resolve; });
    const sent: Array<string | null> = [];
    const responses: Array<() => Response | Promise<Response>> = [
      fresh(page2),
      async () => {
        await held;
        return new HttpResponse(null, { status: 304, headers: { ETag: '"v1"', Link: lateLink } });
      },
      () => HttpResponse.json([project(1), project(2)], { headers: { ETag: '"v1"', Link: newerLink, "X-Total-Count": "80" } }),
      notModified(),
    ];
    server.use(
      http.all("*", ({ request }) => {
        sent.push(request.headers.get("If-None-Match"));
        return responses[sent.length - 1]!();
      }),
    );

    await client.projects.listPage();
    const lagging = client.projects.listPage();
    await vi.waitFor(() => expect(sent).toHaveLength(2));
    await client.projects.listPage();
    release();
    const late = await lagging;
    const after = await client.projects.listPage();

    expect(late.next).toBe(`${BASE_URL}/projects.json?page=2&v=late`);
    expect(after.next).toBe(`${BASE_URL}/projects.json?page=2&v=new`);
    expect(after.totalCount).toBe(80);
  });

  it("keeps the cached ETag when a 304 sends an empty one", async () => {
    const sent: Array<string | null> = [];
    const responses = [
      fresh(page2),
      () => new HttpResponse(null, { status: 304, headers: { ETag: "" } }),
      notModified(),
    ];
    server.use(
      http.all("*", ({ request }) => {
        sent.push(request.headers.get("If-None-Match"));
        return responses[sent.length - 1]!();
      }),
    );

    await client.projects.listPage();
    await client.projects.listPage();
    await client.projects.listPage();

    expect(sent).toEqual([null, '"v1"', '"v1"']);
  });

  it("keeps a walk going past a first page answered by a bare 304", async () => {
    const seen = serve([
      fresh(page2),
      () => HttpResponse.json([project(3)]),
      notModified(),
      () => HttpResponse.json([project(3)]),
    ]);

    await client.projects.list();
    const again = await client.projects.list();

    expect(seen).toHaveLength(4);
    expect(again.map((p) => p.id)).toEqual([1, 2, 3]);
    expect(again.meta.totalCount).toBe(75);
  });
});
