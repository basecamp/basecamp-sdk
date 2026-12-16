/**
 * The default transport's redirect policy (SPEC §13 "Never across an origin").
 *
 * Browser detection is tested against synthetic globals: the detector takes the
 * global object as a parameter, so every runtime shape it distinguishes (Node,
 * a test DOM under Node, Deno, Bun, an Electron renderer, a browser main
 * thread, a worker, an edge runtime) is exercised without that runtime.
 */
import { afterAll, beforeAll, beforeEach, describe, it, expect, vi } from "vitest";
import { createHash } from "node:crypto";
import { createServer, type IncomingHttpHeaders, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { http, HttpResponse, passthrough } from "msw";
import { server } from "./setup.js";
import { createDefaultTransport, isBrowserRuntime, MAX_REDIRECTS, recordCredentialHeaders } from "../src/redirect.js";
import { bindRequestOptions, validateRequestOptions, type RequestOptions } from "../src/request-options.js";
import { retryPolicyFor } from "../src/executor.js";
import { mergeReadOptions } from "../src/services/merge-safe.js";
import { BasecampError, createBasecampClient, defaultExecutor, type AuthStrategy } from "../src/index.js";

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

/** A request carrying only headers the SDK itself sets, plus any `extra`. */
function sdkRequest(options?: RequestOptions, extra: Record<string, string> = {}): Request {
  const request = new Request(API + "/projects.json", {
    headers: { Authorization: "Bearer tok", "User-Agent": "ua", Accept: "application/json", ...extra },
  });
  if (options) bindRequestOptions(request, options);
  return request;
}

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

  it("a cross-origin hop is refused as api_error, unsent, when configure is set", async () => {
    const t = scripted([redirect(302, OTHER + "/file"), ok]);
    const error = await transport(t.fetchImpl)(apiRequest("/projects.json", { configure: () => {} })).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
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
    const error = await transport(t.fetchImpl)(apiRequest("/projects.json")).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
    expect((error as BasecampError).message).toMatch(/already redirected 10 times/);
    expect(t.sent).toHaveLength(MAX_REDIRECTS + 1);
  });

  it("a cross-origin hop is an allowlist: User-Agent and Accept only", async () => {
    const t = scripted([redirect(302, OTHER + "/get"), ok]);
    const headers = { Accept: "application/json", "Content-Type": "application/json", "X-Raw-Key": "k", "If-None-Match": '"e"', "X-Forwarded-For": "10.0.0.1" };
    await transport(t.fetchImpl)(apiRequest("/things.json", undefined, { headers }));
    expect(Object.keys(t.sent[1]!.headers).sort()).toEqual(["accept", "user-agent"]);
  });

  it("a cross-origin hop drops an allowlisted header the auth strategy set or changed", async () => {
    const t = scripted([redirect(302, OTHER + "/file"), ok]);
    await createDefaultTransport(t.fetchImpl, () => false, new Set(["authorization", "user-agent"]))(sdkRequest());
    expect(Object.keys(t.sent[1]!.headers).sort()).toEqual(["accept"]);
  });

  // bc3 302s a recurring schedule entry's PUT to its occurrence, which takes a
  // PUT as a one-off edit of that occurrence (SPEC §13 "Redirect Handling").
  describe("a write's redirect is never followed, on any origin, whatever its status", () => {
    for (const method of ["PUT", "POST", "PATCH", "DELETE"]) {
      for (const status of [301, 302, 303, 307, 308]) {
        for (const [where, location] of [["same-origin", "/999/occurrences/20260605.json"], ["cross-origin", OTHER + "/x"]] as const) {
          it(`${method} ${status} ${where}`, async () => {
            const t = scripted([
              () => new Response(null, { status, headers: { Location: location, "X-Request-Id": "req-3xx" } }),
              ok,
            ]);
            const error = await transport(t.fetchImpl)(apiRequest("/things.json", undefined, { method, body: '{"a":1}' })).catch((e) => e);
            expect(error).toBeInstanceOf(BasecampError);
            expect((error as BasecampError).code).toBe("api_error");
            expect((error as BasecampError).httpStatus).toBe(status);
            expect((error as BasecampError).requestId).toBe("req-3xx");
            expect((error as BasecampError).message).toContain(`redirect of a ${method} request`);
            expect(t.sent).toHaveLength(1);
          });
        }
      }
    }
  });


  it("a write asked for manual still gets its readable 3xx as the refusal, status and request id kept", async () => {
    const t = scripted([() => new Response(null, { status: 302, headers: { Location: API + "/occurrences/1.json", "X-Request-Id": "req-m" } })]);
    const write = new Request(API + "/things.json", { method: "PUT", body: "{}", redirect: "manual" });
    const error = await transport(t.fetchImpl)(write).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
    expect((error as BasecampError).requestId).toBe("req-m");
    expect(t.sent).toHaveLength(1);
  });

  it("a write's readable 3xx in a browser is refused with its status and request id", async () => {
    const t = scripted([() => new Response(null, { status: 300, headers: { "X-Request-Id": "req-300" } })]);
    const write = new Request(API + "/things.json", { method: "PUT", body: "{}" });
    const error = await createDefaultTransport(t.fetchImpl, () => true)(write).catch((e: unknown) => e);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(300);
    expect((error as BasecampError).requestId).toBe("req-300");
    expect(t.sent).toHaveLength(1);
  });

  it("a write's opaque redirect is a terminal api_error on every path, sent once", async () => {
    for (const manual of [false, true]) {
      const sent: Request[] = [];
      const opaque = async (r: Request) => {
        sent.push(r);
        return Object.defineProperty(new Response(null, { status: 200 }), "type", { value: "opaqueredirect" });
      };
      const write = new Request(API + "/things.json", { method: "PUT", body: "{}", redirect: manual ? "manual" : "follow" });
      const error = await transport(opaque)(write).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).retryable).toBe(false);
      expect(sent).toHaveLength(1);
    }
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

  it("a merge-safe read's own Cache-Control is the SDK's, not a customization", async () => {
    const t = scripted([ok, ok]);
    await transport(t.fetchImpl)(sdkRequest(mergeReadOptions(undefined), { "Cache-Control": "no-cache" }));
    // A caller's own Cache-Control, which the read replaces, is still the caller's.
    await transport(t.fetchImpl)(sdkRequest(mergeReadOptions({ headers: { "Cache-Control": "max-age=0" } }), { "Cache-Control": "no-cache" }));
    expect(t.sent.map((s) => s.init?.redirect)).toEqual([undefined, "error"]);
  });

  it("an uncustomized request follows the browser's own policy", async () => {
    const t = scripted([ok]);
    await transport(t.fetchImpl)(sdkRequest({ values: { k: 1 } }));
    expect(t.sent[0]!.init).toBeUndefined();
  });

  it("a write is sent unfollowed, since a browser follows a PUT's 302 as a PUT; its opaque redirect is a terminal api_error", async () => {
    for (const method of ["PUT", "POST", "PATCH", "DELETE"]) {
      const write = () =>
        new Request(API + "/things.json", {
          method,
          body: '{"a":1}',
          headers: { Authorization: "Bearer tok", "User-Agent": "ua", Accept: "application/json", "Content-Type": "application/json" },
        });
      const t = scripted([ok]);
      await transport(t.fetchImpl)(write());
      expect(t.sent[0]!.init?.redirect).toBe("manual");

      // What a browser hands back for a redirect it was told not to follow.
      const sent: Request[] = [];
      const opaque = async (r: Request) => {
        sent.push(r);
        return Object.defineProperty(new Response(null, { status: 200 }), "type", { value: "opaqueredirect" });
      };
      const error = await transport(opaque)(write()).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      // Not a network blip: the retry loop rethrows it rather than resend the write.
      expect((error as BasecampError).retryable).toBe(false);
      expect((error as BasecampError).message).toContain(`redirect of a write`);
      expect(sent).toHaveLength(1);
    }
  });

  it("a request carrying any header the SDK does not set (one added through client.raw, say) is sent with redirect: error", async () => {
    const t = scripted([ok, ok]);
    await transport(t.fetchImpl)(apiRequest("/projects.json"));
    await transport(t.fetchImpl)(sdkRequest(undefined, { "X-Raw-Key": "k" }));
    expect(t.sent.map((s) => s.init?.redirect)).toEqual(["error", "error"]);
  });
});

describe("the client's default transport (no fetch option)", () => {
  const project = { id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };

  it("strips caller headers and Authorization on a cross-origin redirect", async () => {
    const seen: Record<string, string | null>[] = [];
    server.use(
      http.get(`${API}/projects/1.json`, () => new HttpResponse(null, { status: 302, headers: { Location: OTHER + "/p.json" } })),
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

  it("refuses a cross-origin redirect as api_error, without retrying, when configure is set", async () => {
    let hops = 0;
    server.use(
      http.get(`${API}/projects/1.json`, () => { hops++; return new HttpResponse(null, { status: 302, headers: { Location: OTHER + "/p.json" } }); }),
      http.get(`${OTHER}/p.json`, () => HttpResponse.json(project)),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.projects.get(1, { configure: (r) => { r.headers.set("X-Secret", "s"); } }).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
    expect((error as BasecampError).message).toContain(OTHER);
    expect((error as BasecampError).message).not.toContain("/p.json");
    expect(hops).toBe(1);
  });
});

describe("a cross-origin redirect carries no credential the auth strategy set (SPEC §13)", () => {
  // A strategy that authenticates with a session cookie and a signed header,
  // beside the bearer token.
  const strategy: AuthStrategy = {
    async authenticate(headers) {
      headers.set("Authorization", "Bearer tok");
      headers.set("Cookie", "session=s3cret");
      headers.set("X-Signature", "sig");
    },
  };

  it("records every header the strategy adds or changes, and only those", async () => {
    const names = new Set<string>();
    const headers = new Headers({ Accept: "application/json", "X-Tenant": "t1" });
    await recordCredentialHeaders(strategy, names).authenticate(headers);
    expect([...names].sort()).toEqual(["authorization", "cookie", "x-signature"]);
  });

  it("outside a browser, a cross-origin hop loses Cookie and the strategy's headers", async () => {
    const t = scripted([redirect(302, OTHER + "/file"), ok]);
    const request = apiRequest("/projects.json", { headers: { "X-Tenant": "t1" } }, { headers: { Cookie: "session=s3cret", "X-Signature": "sig" } });
    await createDefaultTransport(t.fetchImpl, () => false, new Set(["x-signature"]))(request);
    expect(t.sent[0]!.headers["cookie"]).toBe("session=s3cret");
    expect(Object.keys(t.sent[1]!.headers).sort()).toEqual(["user-agent"]);
  });

  it("in a browser, a request carrying a header the strategy set is sent with redirect: error", async () => {
    const t = scripted([ok, ok]);
    const transport = createDefaultTransport(t.fetchImpl, () => true, new Set(["authorization", "x-signature"]));
    await transport(apiRequest("/projects.json", undefined, { headers: { "X-Signature": "sig" } }));
    await transport(sdkRequest());
    expect(t.sent[0]!.init?.redirect).toBe("error");
    expect(t.sent[1]!.init).toBeUndefined();
  });

  describe("over two loopback origins", () => {
    let api: Server, foreign: Server;
    let apiOrigin = "", foreignOrigin = "";
    const foreignSaw: IncomingHttpHeaders[] = [];
    const apiSaw: IncomingHttpHeaders[] = [];
    const project = { id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };
    const listen = (server: Server) => new Promise<string>((resolve) => {
      server.listen(0, "127.0.0.1", () => resolve(`http://127.0.0.1:${(server.address() as AddressInfo).port}`));
    });

    beforeAll(async () => {
      foreign = createServer((req, res) => {
        foreignSaw.push(req.headers);
        res.writeHead(200, { "Content-Type": "application/json" }).end(JSON.stringify(project));
      });
      foreignOrigin = await listen(foreign);
      api = createServer((req, res) => {
        apiSaw.push(req.headers);
        res.writeHead(302, { Location: foreignOrigin + "/p.json" }).end();
      });
      apiOrigin = await listen(api);
    });
    afterAll(async () => {
      await Promise.all([api, foreign].map((s) => new Promise((resolve) => s.close(resolve))));
    });
    beforeEach(() => {
      foreignSaw.length = 0;
      apiSaw.length = 0;
      server.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
    });

    const assertClean = () => {
      expect(foreignSaw).toHaveLength(1);
      const seen = foreignSaw[0]!;
      expect(seen["authorization"]).toBeUndefined();
      expect(seen["cookie"]).toBeUndefined();
      expect(seen["x-signature"]).toBeUndefined();
      expect(seen["x-tenant"]).toBeUndefined();
    };

    it("a header set through client.raw never reaches the other origin", async () => {
      const client = createBasecampClient({ accountId: "999", auth: strategy, baseUrl: apiOrigin + "/999", enableRetry: false });
      const { data } = await client.raw.GET("/projects/{projectId}.json", {
        params: { path: { projectId: 1 } },
        headers: { "X-Raw-Key": "s3cret-raw" },
      });
      expect(data?.id).toBe(1);
      expect(apiSaw[0]!["x-raw-key"]).toBe("s3cret-raw");
      expect(foreignSaw[0]!["x-raw-key"]).toBeUndefined();
      assertClean();
    });

    it("the client's default stack", async () => {
      const client = createBasecampClient({ accountId: "999", auth: strategy, baseUrl: apiOrigin + "/999", enableRetry: false });
      const result = await client.projects.get(1, { headers: { "X-Tenant": "t1" } });
      expect(result.id).toBe(1);
      assertClean();
    });

    it("defaultExecutor", async () => {
      const execute = defaultExecutor({ auth: strategy, enableRetry: false });
      const response = await execute({
        operation: { service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false },
        method: "GET",
        url: apiOrigin + "/999/projects/1.json",
        // The call's headers are already in the request's, as the client puts them.
        headers: new Headers({ Accept: "application/json", "User-Agent": "ua", "X-Tenant": "t1" }),
        body: null,
        idempotent: true,
        requestOptions: { headers: { "X-Tenant": "t1" } },
        retryPolicy: retryPolicyFor("GetProject", true),
        signal: undefined,
      });
      expect(response.status).toBe(200);
      expect(apiSaw[0]!["x-tenant"]).toBe("t1");
      assertClean();
    });
  });
});

describe("a 3xx the default transport does not follow is never success (SPEC §13)", () => {
  const transport = (fetchImpl: (r: Request, i?: RequestInit) => Promise<Response>) => createDefaultTransport(fetchImpl, () => false);
  const SIGNED = OTHER + "/bucket/secret-path.bin?X-Amz-Signature=s1gn4ture";

  const refusal = async (responses: Array<(req: Request) => Response>, options?: RequestOptions) => {
    const t = scripted(responses);
    const error = await transport(t.fetchImpl)(apiRequest("/projects.json", options)).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).retryable).toBe(false);
    return { error: error as BasecampError, sent: t.sent };
  };

  for (const [name, responses, status] of [
    ["a 302 without a Location", [() => new Response(null, { status: 302 })], 302],
    ["a 302 with an empty Location", [redirect(302, ""), redirect(302, "")], 302],
    ["a 302 with a blank Location", [redirect(302, "  "), redirect(302, "  ")], 302],
    ["a 300 (a status it does not follow)", [redirect(300, SIGNED)], 300],
    ["a 302 to an invalid Location", [redirect(302, "http://[::1")], 302],
    ["a 302 to a non-HTTP scheme", [redirect(302, "ftp://files.example/secret-path?sig=s1gn4ture")], 302],
  ] as const) {
    it(`${name} raises api_error with the status`, async () => {
      const { error, sent } = await refusal([...responses]);
      expect(error.httpStatus).toBe(status);
      expect(sent).toHaveLength(1);
      expect(error.message).not.toContain("secret-path");
      expect(error.message).not.toContain("s1gn4ture");
    });
  }

  it("a cross-origin hop refused under configure names the origin, never the path or query", async () => {
    const { error } = await refusal([redirect(307, SIGNED)], { configure: () => {} });
    expect(error.httpStatus).toBe(307);
    expect(error.message).toContain(OTHER);
    expect(error.message).not.toContain("secret-path");
    expect(error.message).not.toContain("s1gn4ture");
  });

  describe("a hop from https down to http is never followed (SPEC §13)", () => {
    const INSECURE = "http://3.basecampapi.com/999/secret-path.json?sig=s1gn4ture";
    for (const [status, method] of [[307, "PUT"], [308, "POST"], [302, "GET"], [301, "GET"], [303, "POST"]] as const) {
      it(`a ${status} answering a ${method} is refused unsent, its body never resent in plaintext`, async () => {
        const t = scripted([redirect(status, INSECURE), ok]);
        const init: RequestInit = method === "GET" ? {} : { method, body: '{"secret":1}', headers: { "Content-Type": "application/json" } };
        const error = await transport(t.fetchImpl)(apiRequest("/things.json", undefined, init)).catch((e) => e);
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("api_error");
        expect((error as BasecampError).httpStatus).toBe(status);
        expect((error as BasecampError).retryable).toBe(false);
        expect((error as BasecampError).message).toContain("http://3.basecampapi.com");
        expect((error as BasecampError).message).not.toContain("secret-path");
        expect((error as BasecampError).message).not.toContain("s1gn4ture");
        expect(t.sent).toHaveLength(1);
      });
    }

    it("is refused on a later hop too, after an https hop elsewhere", async () => {
      const t = scripted([redirect(302, OTHER + "/a"), redirect(307, "http://elsewhere.example/b"), ok]);
      const error = await transport(t.fetchImpl)(apiRequest("/things.json")).catch((e) => e);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).httpStatus).toBe(307);
      expect(t.sent).toHaveLength(2);
    });

    it("an https hop, and an http hop from an http origin, are still followed", async () => {
      const t = scripted([redirect(307, "https://3.basecampapi.com/999/again.json"), ok]);
      expect((await transport(t.fetchImpl)(apiRequest("/things.json"))).status).toBe(200);
      expect(t.sent[1]!.url).toBe("https://3.basecampapi.com/999/again.json");
      const local = scripted([redirect(307, "http://localhost:3000/again.json"), ok]);
      const request = new Request("http://localhost:3000/things.json", { headers: { "User-Agent": "ua" } });
      expect((await transport(local.fetchImpl)(request)).status).toBe(200);
      expect(local.sent[1]!.url).toBe("http://localhost:3000/again.json");
    });

    it("through the client, a read's 307 down to http is api_error 307 and the http origin sees nothing", async () => {
      let hops = 0;
      server.use(
        // A read: a write's redirect is refused by the write rule first, so
        // only a read reaches the downgrade check.
        http.get(`${API}/todos/42.json`, () => {
          hops++;
          return new HttpResponse(null, { status: 307, headers: { Location: INSECURE } });
        }),
        http.all("http://3.basecampapi.com/*", () => {
          throw new Error("the downgraded hop was sent");
        }),
      );
      const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
      const error = await client.todos.get(42).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).httpStatus).toBe(307);
      expect((error as BasecampError).message).not.toContain("redirect of a");
      expect(hops).toBe(1);
    });
  });

  describe("a Location carrying a username or password is never followed (parity with Go)", () => {
    for (const location of [
      "https://user:s3cretpw@elsewhere.example/secret-path?sig=s1gn4ture",
      "https://user@3.basecampapi.com/999/secret-path.json",
      "https://:s3cretpw@3.basecampapi.com/999/secret-path.json",
      "https://:@elsewhere.example/secret-path",
      "//user:s3cretpw@elsewhere.example/secret-path",
      "https:////:@elsewhere.example/secret-path",
      "\\\\:@elsewhere.example/secret-path",
      "https:\\\\@elsewhere.example/secret-path",
      "https://:@elsewhere.example/secret-path/a@b",
    ]) {
      it(`${location} is api_error 302, unsent, naming neither the user nor the password`, async () => {
        const { error, sent } = await refusal([redirect(302, location), ok]);
        expect(error.httpStatus).toBe(302);
        expect(sent).toHaveLength(1);
        expect(error.message).toContain("username or password");
        for (const part of ["user:", "user@", "s3cretpw", "secret-path", "s1gn4ture", "@"]) expect(error.message).not.toContain(part);
      });
    }

    it("an @ in the path or query is not userinfo", async () => {
      const t = scripted([redirect(302, "/999/moved.json?who=a@b"), redirect(302, "https://elsewhere.example/x/a@b"), ok]);
      expect((await transport(t.fetchImpl)(apiRequest("/projects.json"))).status).toBe(200);
      expect(t.sent).toHaveLength(3);
    });

    for (const location of ["/999/a@b/../projects.json", "/999/a@b/%2e%2e/projects.json"]) {
      it(`${location}: an @ in a path segment a dot segment removes is not userinfo`, async () => {
        const t = scripted([redirect(302, location), ok]);
        expect((await transport(t.fetchImpl)(apiRequest("/projects.json"))).status).toBe(200);
        expect(t.sent).toHaveLength(2);
        expect(t.sent[1]?.url).toBe("https://3.basecampapi.com/999/projects.json");
      });
    }

    it("through the client, the 302 is api_error, never retried as a network error", async () => {
      let hops = 0;
      server.use(
        http.get(`${API}/projects/1.json`, () => {
          hops++;
          return new HttpResponse(null, { status: 302, headers: { Location: "https://user:s3cretpw@elsewhere.example/x" } });
        }),
      );
      const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
      const error = await client.projects.get(1).catch((e) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).httpStatus).toBe(302);
      expect((error as BasecampError).message).not.toContain("s3cretpw");
      expect(hops).toBe(1);
    });
  });

  it("a 304 is not a redirect: it comes back as a response", async () => {
    const t = scripted([() => new Response(null, { status: 304 })]);
    const response = await transport(t.fetchImpl)(apiRequest("/projects.json"));
    expect(response.status).toBe(304);
  });

  it("through the client, an unfollowed 302 on a body-decoding GET raises api_error 302, naming the origin only", async () => {
    let hops = 0;
    server.use(
      http.get(`${API}/projects/1.json`, () => {
        hops++;
        return new HttpResponse(null, { status: 302, headers: { Location: SIGNED } });
      }),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.projects.get(1, { configure: () => {} }).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
    expect((error as BasecampError).message).toContain(OTHER);
    expect((error as BasecampError).message).not.toContain("secret-path");
    expect((error as BasecampError).message).not.toContain("s1gn4ture");
    expect(hops).toBe(1);
  });

  it("through the client, a Location-less 302 is not decoded as success", async () => {
    server.use(http.get(`${API}/projects/1.json`, () => new HttpResponse(null, { status: 302 })));
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.projects.get(1).catch((e) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
  });
});

describe("redirect handling reads the headers validation saw, not the caller's live map (review of #1143)", () => {
  it("a caller who clears its header map during auth still has the header stripped cross-origin", async () => {
    const seen: Array<string | null> = [];
    server.use(
      http.get(`${API}/projects/1.json`, () => new HttpResponse(null, { status: 302, headers: { Location: OTHER + "/p.json" } })),
      http.get(`${OTHER}/p.json`, ({ request }) => {
        seen.push(request.headers.get("X-Tenant"));
        return HttpResponse.json({ id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" });
      }),
    );
    const headers: Record<string, string> = { "X-Tenant": "sentinel-9c1" };
    const auth: AuthStrategy = {
      async authenticate(h) {
        await Promise.resolve();
        delete headers["X-Tenant"]; // the caller reuses and clears its map while auth is pending
        h.set("Authorization", "Bearer tok");
      },
    };
    const client = createBasecampClient({ accountId: "999", auth, baseUrl: API });
    await client.projects.get(1, { headers });
    expect(seen).toEqual([null]);
  });

  it("in a browser, a request whose caller cleared its map after validation is still sent with redirect: error", async () => {
    const t = scripted([ok]);
    const headers: Record<string, string> = { "X-Tenant": "sentinel-9c1" };
    const options: RequestOptions = { headers };
    validateRequestOptions(options);
    delete headers["X-Tenant"];
    await createDefaultTransport(t.fetchImpl, () => true)(apiRequest("/projects.json", options));
    expect(t.sent[0]!.init?.redirect).toBe("error");
  });

  it("in a browser, a caller who drops options.headers after validation is still sent with redirect: error", async () => {
    const t = scripted([ok]);
    const options: RequestOptions = { headers: { "X-Tenant": "sentinel-9c1" } };
    validateRequestOptions(options);
    delete (options as { headers?: unknown }).headers;
    await createDefaultTransport(t.fetchImpl, () => true)(apiRequest("/projects.json", options));
    expect(t.sent[0]!.init?.redirect).toBe("error");
  });
});

describe("a 307 resend of a stream body configure replaced (SPEC §13)", () => {
  const SGID = "sgid-1";
  const PUT = `${API}/attachments/direct_uploads/${SGID}.json`;
  const original = () => new ReadableStream<Uint8Array>({
    start(controller) {
      controller.enqueue(new TextEncoder().encode("original"));
      controller.close();
    },
  });
  // A replacement Request carrying bytes of configure's own.
  const replace = (request: Request) =>
    new Request(request.url, { method: request.method, headers: request.headers, body: "configured", signal: request.signal });

  function redirectingPut() {
    const bodies: string[] = [];
    server.use(
      http.put(PUT, async ({ request }) => {
        bodies.push(await request.text());
        return new URL(request.url).searchParams.has("moved")
          ? new HttpResponse(null, { status: 204 })
          : new HttpResponse(null, { status: 307, headers: { Location: `${PUT}?moved=1` } });
      }),
    );
    return bodies;
  }

  it("the client's stack sends configure's bytes once and refuses the 307, resending neither body", async () => {
    const bodies = redirectingPut();
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.attachments
      .uploadDirectUpload(SGID, { source: original, length: 8 }, "text/plain", { configure: replace })
      .catch((e: unknown) => e);
    expect((error as BasecampError).httpStatus).toBe(307);
    expect(bodies).toEqual(["configured"]);
  });

  it("the client's stack sends the caller's stream once and refuses the 307 when configure keeps the request", async () => {
    const bodies = redirectingPut();
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
    const error = await client.attachments
      .uploadDirectUpload(SGID, { source: original, length: 8 }, "text/plain", {
        configure: (request) => { request.headers.set("X-Kept", "1"); },
      })
      .catch((e: unknown) => e);
    expect((error as BasecampError).httpStatus).toBe(307);
    expect(bodies).toEqual(["original"]);
  });

  it("defaultExecutor sends configure's bytes once and refuses the 307, resending neither body", async () => {
    const bodies = redirectingPut();
    const execute = defaultExecutor({ accessToken: "tok", baseUrl: API, enableRetry: false });
    const error = await execute({
      operation: { service: "Attachments", operation: "UploadDirectUpload", resourceType: "direct_upload", isMutation: true },
      method: "PUT",
      url: PUT,
      headers: new Headers({ "Content-Type": "text/plain" }),
      body: { source: original, length: 8, contentType: "text/plain" },
      idempotent: true,
      requestOptions: { configure: replace },
      retryPolicy: retryPolicyFor("UploadDirectUpload", true),
      signal: undefined,
    } as Parameters<typeof execute>[0]).catch((e: unknown) => e);
    expect((error as BasecampError).httpStatus).toBe(307);
    expect(bodies).toEqual(["configured"]);
  });
});

describe("a configure replacement that carries the SDK's upload stream on (SPEC §13)", () => {
  const SGID = "sgid-2";
  const CREATE = `${API}/attachments/direct_uploads.json`;
  const PUT = `${API}/attachments/direct_uploads/${SGID}.json`;
  const CHUNK = 64 * 1024;
  const SIZE = 8 * 1024 * 1024;
  const chunk = new Uint8Array(CHUNK).fill(97);
  const expectedMD5 = createHash("md5").update(new Uint8Array(SIZE).fill(97)).digest("base64");
  const large = () => {
    let sent = 0;
    return new ReadableStream<Uint8Array>({
      pull(controller) {
        if (sent >= SIZE) return controller.close();
        controller.enqueue(chunk.slice());
        sent += CHUNK;
      },
    });
  };
  // Header-only: the replacement is built from the SDK's request, so it keeps the SDK's body.
  const headerOnly = (request: Request) => new Request(request, { headers: { ...Object.fromEntries(request.headers), "X-Replaced": "1" } });
  // The SDK's stream handed over explicitly: the SDK's request stays unused, its stream is the replacement's.
  const handedOver = (request: Request) =>
    new Request(request.url, {
      method: request.method,
      headers: { ...Object.fromEntries(request.headers), "X-Replaced": "1" },
      body: request.body,
      duplex: "half",
    } as RequestInit);
  // A body derived from the SDK's stream: the SDK's stream is locked, not yet read.
  const derived = (request: Request) =>
    new Request(request.url, {
      method: request.method,
      headers: { ...Object.fromEntries(request.headers), "X-Replaced": "1" },
      body: request.body!.pipeThrough(new TransformStream<Uint8Array, Uint8Array>()),
      duplex: "half",
    } as RequestInit);

  /** Clones of the PUT the default transport makes (a tee that would hold the whole upload), told from msw's by the stack. */
  function transportClones() {
    const clone = Request.prototype.clone;
    const stacks: string[] = [];
    const spy = vi.spyOn(Request.prototype, "clone").mockImplementation(function (this: Request) {
      // Only the upload's: the create's small JSON body is cloned as any body is.
      if (this.method === "PUT") stacks.push(new Error().stack ?? "");
      return clone.call(this);
    });
    return { count: () => stacks.filter((stack) => stack.includes("followManually")).length, restore: () => spy.mockRestore() };
  }

  function serve(putStatus: number) {
    const puts: { length: number; md5: string | null; replaced: string | null }[] = [];
    server.use(
      // bc3 renders direct_upload.url without .json; the SDK never follows it.
      http.post(CREATE, () => HttpResponse.json({ id: 1, attachable_sgid: SGID, direct_upload: { url: PUT.slice(0, -".json".length), headers: {} } })),
      http.put(PUT, async ({ request }) => {
        const body = await request.arrayBuffer();
        puts.push({ length: body.byteLength, md5: request.headers.get("Content-MD5"), replaced: request.headers.get("X-Replaced") });
        return putStatus === 307
          ? new HttpResponse(null, { status: 307, headers: { Location: `${PUT}?moved=1` } })
          : new HttpResponse(null, { status: putStatus });
      }),
    );
    return puts;
  }

  it("Fetch marks the SDK's request used when a replacement carries its body on, and not when it brings its own", () => {
    const sdk = () => new Request(PUT, { method: "PUT", body: large(), duplex: "half" } as RequestInit);
    const carried = sdk();
    new Request(carried, { headers: { "X-Replaced": "1" } });
    const own = sdk();
    new Request(own, { body: "configured" });
    const fresh = sdk();
    new Request(fresh.url, { method: "PUT", headers: fresh.headers, body: "configured" });
    expect([carried.bodyUsed, own.bodyUsed, fresh.bodyUsed]).toEqual([true, false, false]);
  });

  it("the client's stack sends it once, unbuffered, with its Content-MD5", async () => {
    const puts = serve(204);
    const clones = transportClones();
    try {
      const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
      await client.attachments.upload({ stream: large, size: SIZE }, { filename: "a.bin" }, { configure: headerOnly });
      expect(clones.count()).toBe(0);
    } finally {
      clones.restore();
    }
    expect(puts).toEqual([{ length: SIZE, md5: expectedMD5, replaced: "1" }]);
  });

  it("the client's stack refuses a 307 that would resend it, rather than resend bytes it cannot vouch for", async () => {
    const puts = serve(307);
    const clones = transportClones();
    let error: unknown;
    try {
      const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
      error = await client.attachments
        .upload({ stream: large, size: SIZE }, { filename: "a.bin" }, { configure: headerOnly })
        .catch((e: unknown) => e);
      expect(clones.count()).toBe(0);
    } finally {
      clones.restore();
    }
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(307);
    expect(puts).toEqual([{ length: SIZE, md5: expectedMD5, replaced: "1" }]);
  });

  it.each([
    ["handed over as the body", handedOver],
    ["derived by pipeThrough", derived],
    ["cloned", (request: Request) => {
      const clone = request.clone();
      clone.headers.set("X-Replaced", "1");
      return clone;
    }],
    ["replaced by configure's own body after reading the SDK's", (request: Request) => {
      void request.body!.getReader();
      return new Request(request.url, { method: request.method, headers: { ...Object.fromEntries(request.headers), "X-Replaced": "1" }, body: new Uint8Array(SIZE).fill(97) });
    }],
  ] as const)("the client's stack sends a stream %s once, unbuffered, and refuses a 307 that would resend it", async (_label, configure) => {
    const clones = transportClones();
    try {
      const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API });
      const puts = serve(204);
      await client.attachments.upload({ stream: large, size: SIZE }, { filename: "a.bin" }, { configure });
      expect(puts).toEqual([{ length: SIZE, md5: expectedMD5, replaced: "1" }]);
      const redirected = serve(307);
      const error = await client.attachments
        .upload({ stream: large, size: SIZE }, { filename: "a.bin" }, { configure })
        .catch((e: unknown) => e);
      expect((error as BasecampError).httpStatus).toBe(307);
      expect(redirected).toEqual([{ length: SIZE, md5: expectedMD5, replaced: "1" }]);
      expect(clones.count()).toBe(0);
    } finally {
      clones.restore();
    }
  });

  it("defaultExecutor sends it once, unbuffered, and refuses a 307 that would resend it", async () => {
    const execute = defaultExecutor({ accessToken: "tok", baseUrl: API, enableRetry: false });
    const send = () =>
      execute({
        operation: { service: "Attachments", operation: "UploadDirectUpload", resourceType: "direct_upload", isMutation: true },
        method: "PUT",
        url: PUT,
        headers: new Headers({ "Content-Type": "application/octet-stream", "Content-MD5": expectedMD5 }),
        body: { source: large, length: SIZE, contentType: "application/octet-stream" },
        idempotent: true,
        requestOptions: { configure: headerOnly },
        retryPolicy: retryPolicyFor("UploadDirectUpload", true),
        signal: undefined,
      } as Parameters<typeof execute>[0]);

    const clones = transportClones();
    try {
      const puts = serve(204);
      expect((await send()).status).toBe(204);
      expect(puts).toEqual([{ length: SIZE, md5: expectedMD5, replaced: "1" }]);
      const redirected = serve(307);
      const error = await send().catch((e: unknown) => e);
      expect((error as BasecampError).httpStatus).toBe(307);
      expect(redirected).toHaveLength(1);
      expect(clones.count()).toBe(0);
    } finally {
      clones.restore();
    }
  });
});
