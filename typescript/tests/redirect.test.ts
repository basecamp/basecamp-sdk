/**
 * The default transport's redirect policy (SPEC §13 "Never across an origin").
 *
 * Browser detection is tested against synthetic globals: the detector takes the
 * global object as a parameter, so every runtime shape it distinguishes (Node,
 * a test DOM under Node, Deno, Bun, an Electron renderer, a browser main
 * thread, a worker, an edge runtime) is exercised without that runtime.
 */
import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createDefaultTransport, isBrowserRuntime, MAX_REDIRECTS } from "../src/redirect.js";
import { bindRequestOptions, type RequestOptions } from "../src/request-options.js";
import { BasecampError, createBasecampClient } from "../src/index.js";

const API = "https://3.basecampapi.com/999";
const OTHER = "https://elsewhere.example";

interface Sent { url: string; method: string; headers: Record<string, string>; body: string | null; init?: RequestInit }

function scripted(responses: Array<(req: Request) => Response>) {
  const sent: Sent[] = [];
  let i = 0;
  const fetchImpl = async (request: Request, init?: RequestInit): Promise<Response> => {
    const headers: Record<string, string> = {};
    request.headers.forEach((v, k) => { headers[k] = v; });
    sent.push({ url: request.url, method: request.method, headers, body: request.body ? await request.text() : null, init });
    const next = responses[i++];
    if (!next) throw new Error("unscripted request " + request.url);
    return next(request);
  };
  return { sent, fetchImpl };
}

const redirect = (status: number, location: string) => () => new Response(null, { status, headers: { Location: location } });
const ok = () => new Response("{}", { status: 200 });

function apiRequest(path: string, options?: RequestOptions, init: RequestInit = {}): Request {
  const request = new Request(API + path, {
    ...init,
    headers: { Authorization: "Bearer tok", "User-Agent": "ua", "X-Tenant": "t1", ...(init.headers as Record<string, string> ?? {}) },
  });
  if (options) bindRequestOptions(request, options);
  return request;
}

describe("isBrowserRuntime", () => {
  class WorkerGlobalScope {}
  const cases: Array<[string, object, boolean]> = [
    ["Node", { process: { versions: { node: "22.12.0" } } }, false],
    ["a test DOM under Node (jsdom, happy-dom)", { process: { versions: { node: "22" } }, window: {}, document: {} }, false],
    ["Deno", { Deno: {} }, false],
    ["Bun", { Bun: {}, process: { versions: { node: "22", bun: "1" } } }, false],
    ["an Electron renderer", { process: { versions: { node: "22", electron: "33" }, type: "renderer" }, window: {}, document: {} }, true],
    ["Electron's main process", { process: { versions: { node: "22", electron: "33" }, type: "browser" } }, false],
    ["a browser main thread", { window: {}, document: {} }, true],
    ["a window without a document", { window: {} }, false],
    ["an edge runtime", { navigator: { userAgent: "Cloudflare-Workers" } }, false],
  ];
  for (const [name, globals, expected] of cases) {
    it(`${name} is ${expected ? "" : "not "}a browser`, () => {
      expect(isBrowserRuntime(globals)).toBe(expected);
    });
  }
  it("a worker global scope is a browser", () => {
    const scope = Object.assign(new WorkerGlobalScope(), { WorkerGlobalScope });
    expect(isBrowserRuntime(scope)).toBe(true);
  });
  it("this test runtime (Node) is not a browser", () => {
    expect(isBrowserRuntime()).toBe(false);
  });
});

describe("default transport outside a browser", () => {
  const transport = (fetchImpl: (r: Request, i?: RequestInit) => Promise<Response>) => createDefaultTransport(fetchImpl, () => false);

  it("sends every request with redirect: manual", async () => {
    const t = scripted([ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json"));
    expect(t.sent[0]!.init?.redirect).toBe("manual");
  });

  it("a same-origin hop keeps every header, Authorization and the caller's included", async () => {
    const t = scripted([redirect(302, "/elsewhere.json"), ok]);
    const response = await transport(t.fetchImpl)(apiRequest("/projects.json", { headers: { "X-Tenant": "t1" } }));
    expect(response.status).toBe(200);
    expect(t.sent[1]!.url).toBe("https://3.basecampapi.com/elsewhere.json");
    expect(t.sent[1]!.headers["authorization"]).toBe("Bearer tok");
    expect(t.sent[1]!.headers["x-tenant"]).toBe("t1");
  });

  it("a cross-origin hop loses Authorization and the caller's headers, and keeps the SDK's", async () => {
    const t = scripted([redirect(302, OTHER + "/file"), ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json", { headers: { "X-Tenant": "t1" } }));
    expect(t.sent[1]!.url).toBe(OTHER + "/file");
    expect(t.sent[1]!.headers["authorization"]).toBeUndefined();
    expect(t.sent[1]!.headers["x-tenant"]).toBeUndefined();
    expect(t.sent[1]!.headers["user-agent"]).toBe("ua");
  });

  it("once the request has left the origin, a hop back does not restore what was stripped", async () => {
    const t = scripted([redirect(302, OTHER + "/a"), redirect(302, API + "/b"), ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json", { headers: { "X-Tenant": "t1" } }));
    expect(t.sent[2]!.headers["authorization"]).toBeUndefined();
    expect(t.sent[2]!.headers["x-tenant"]).toBeUndefined();
  });

  it("a cross-origin hop is refused as usage, unsent, when configure is set", async () => {
    const t = scripted([redirect(302, OTHER + "/file"), ok]);
    const error = await transport(t.fetchImpl)(apiRequest("/projects.json", { configure: () => {} })).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    expect(t.sent).toHaveLength(1);
  });

  it("a same-origin hop is still followed when configure is set", async () => {
    const t = scripted([redirect(307, API + "/b"), ok]);
    const response = await transport(t.fetchImpl)(apiRequest("/projects.json", { configure: () => {} }));
    expect(response.status).toBe(200);
    expect(t.sent).toHaveLength(2);
  });

  it(`follows at most ${MAX_REDIRECTS} hops`, async () => {
    const t = scripted(Array.from({ length: MAX_REDIRECTS + 1 }, (_, i) => redirect(302, `/hop${i}`)));
    await expect(transport(t.fetchImpl)(apiRequest("/projects.json"))).rejects.toThrow(/redirect count exceeded/);
    expect(t.sent).toHaveLength(MAX_REDIRECTS + 1);
  });

  it("a 303 turns a POST into a bodiless GET", async () => {
    const t = scripted([redirect(303, "/done"), ok]);
    await transport(t.fetchImpl)(apiRequest("/things.json", undefined, { method: "POST", body: '{"a":1}', headers: { "Content-Type": "application/json" } }));
    expect(t.sent[1]!.method).toBe("GET");
    expect(t.sent[1]!.body).toBeNull();
    expect(t.sent[1]!.headers["content-type"]).toBeUndefined();
  });

  it("a 307 resends the method and the body", async () => {
    const t = scripted([redirect(307, "/again"), ok]);
    await transport(t.fetchImpl)(apiRequest("/things.json", undefined, { method: "PUT", body: '{"a":1}' }));
    expect(t.sent[1]!.method).toBe("PUT");
    expect(t.sent[1]!.body).toBe('{"a":1}');
  });

  it("a redirect without a Location is the answer", async () => {
    const t = scripted([() => new Response(null, { status: 302 })]);
    expect((await transport(t.fetchImpl)(apiRequest("/projects.json"))).status).toBe(302);
  });

  it("an opaque redirect (a browser's fetch, misdetected) fails closed", async () => {
    const t = scripted([() => Response.redirect(API + "/x", 302)]);
    const opaque = async (r: Request, i?: RequestInit) => {
      await t.fetchImpl(r, i);
      return Object.defineProperty(new Response(null, { status: 200 }), "type", { value: "opaqueredirect" });
    };
    await expect(transport(opaque)(apiRequest("/projects.json"))).rejects.toBeInstanceOf(TypeError);
  });
});

describe("default transport in a browser", () => {
  const transport = (fetchImpl: (r: Request, i?: RequestInit) => Promise<Response>) => createDefaultTransport(fetchImpl, () => true);

  it("a request with caller headers is sent with redirect: error", async () => {
    const t = scripted([ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json", { headers: { "X-Tenant": "t1" } }));
    expect(t.sent[0]!.init?.redirect).toBe("error");
  });

  it("a request with configure is sent with redirect: error", async () => {
    const t = scripted([ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json", { configure: () => {} }));
    expect(t.sent[0]!.init?.redirect).toBe("error");
  });

  it("an uncustomized request follows the browser's own policy", async () => {
    const t = scripted([ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json", { values: { k: 1 } }));
    expect(t.sent[0]!.init).toBeUndefined();
  });
});

describe("the client's default transport (no fetch option)", () => {
  const project = { id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };

  it("strips caller headers and Authorization on a cross-origin redirect", async () => {
    const seen: Record<string, string | null>[] = [];
    server.use(
      http.get(`${API}/projects/1`, () => new HttpResponse(null, { status: 302, headers: { Location: OTHER + "/p.json" } })),
      http.get(`${OTHER}/p.json`, ({ request }) => {
        seen.push({ auth: request.headers.get("Authorization"), tenant: request.headers.get("X-Tenant") });
        return HttpResponse.json(project);
      }),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const result = await client.projects.get(1, { headers: { "X-Tenant": "t1" } });
    expect(result.id).toBe(1);
    expect(seen).toEqual([{ auth: null, tenant: null }]);
  });

  it("refuses a cross-origin redirect as usage, without retrying, when configure is set", async () => {
    let hops = 0;
    server.use(
      http.get(`${API}/projects/1`, () => { hops++; return new HttpResponse(null, { status: 302, headers: { Location: OTHER + "/p.json" } }); }),
      http.get(`${OTHER}/p.json`, () => HttpResponse.json(project)),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.projects.get(1, { configure: (r) => { r.headers.set("X-Secret", "s"); } }).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    expect(hops).toBe(1);
  });
});
