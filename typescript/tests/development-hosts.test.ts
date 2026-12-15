/**
 * developmentHttpHosts: named hosts may use plain http, as localhost may, so
 * an app on a device can reach a local Basecamp over a LAN name. The option
 * exempts those exact hosts from HTTPS only, never from the same-origin rule.
 */
import { describe, it, expect, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { BasecampError, createBasecampClient, defaultExecutor, developmentHttpHostRefusal } from "../src/index.js";
import { normalizeDevelopmentHttpHosts, permitsCleartext } from "../src/security.js";

const DEV_HOST = "3.basecamp.10.0.1.1.nip.io";
const STORAGE_HOST = "storage.3.basecamp.10.0.1.1.nip.io";
const DEV_ORIGIN = `http://${DEV_HOST}:3001`;
const STORAGE_ORIGIN = `http://${STORAGE_HOST}:3001`;
const DEV_BASE = `${DEV_ORIGIN}/999`;

const project = (id: number) => ({
  id, name: `P${id}`, status: "active",
  created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z",
});

function usage(build: () => unknown): BasecampError {
  try {
    build();
  } catch (error) {
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    return error as BasecampError;
  }
  throw new Error("expected a usage error");
}

const client = (baseUrl: string, developmentHttpHosts?: readonly string[]) =>
  createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl, enableRetry: false, developmentHttpHosts });

describe("developmentHttpHosts: base URL", () => {
  it("lets a listed http base construct, and sends its request there with the credential", async () => {
    const seen: Request[] = [];
    server.use(http.get(`${DEV_BASE}/projects.json`, ({ request }) => {
      seen.push(request);
      return HttpResponse.json([project(1)]);
    }));
    const projects = await client(DEV_BASE, [DEV_HOST]).projects.list();
    expect(projects.map((p) => p.id)).toEqual([1]);
    expect(seen).toHaveLength(1);
    expect(new URL(seen[0]!.url).origin).toBe(DEV_ORIGIN);
    expect(seen[0]!.headers.get("Authorization")).toBe("Bearer tok");
  });

  it("still refuses an http base with no hosts listed", () => {
    usage(() => client(DEV_BASE));
    usage(() => client(DEV_BASE, []));
  });

  it("does not admit http on an unlisted host", () => {
    expect(usage(() => client("http://evil.example.com/999", [DEV_HOST])).message).toMatch(/HTTPS/);
  });

  it("does not admit a subdomain of a listed host", () => {
    usage(() => client(`${STORAGE_ORIGIN}/999`, [DEV_HOST]));
  });

  it("does not admit a listed host as a suffix of another", () => {
    usage(() => client("http://evil-3.basecamp.10.0.1.1.nip.io/999", [DEV_HOST]));
    usage(() => client("http://a.test.evil.example/999", ["a.test"]));
  });

  it("matches case-insensitively, either side", () => {
    expect(() => client("http://A.TEST:3001/999", ["a.test"])).not.toThrow();
    expect(() => client("http://a.test:3001/999", ["A.Test"])).not.toThrow();
  });

  it("accepts any port on a listed host", () => {
    for (const port of ["", ":80", ":3001", ":8080"]) {
      expect(() => client(`http://a.test${port}/999`, ["a.test"])).not.toThrow();
    }
  });

  it("accepts an IPv4 literal", () => {
    expect(() => client("http://192.168.1.5:3001/999", ["192.168.1.5"])).not.toThrow();
  });

  it("compares the host the URL parser dials, so userinfo cannot smuggle a listed name", () => {
    usage(() => client("http://listed.test@evil.test/999", ["listed.test"]));
    usage(() => client("http://listed.test:pw@evil.test/999", ["listed.test"]));
  });

  it("refuses a non-http(s) scheme on a listed host", () => {
    usage(() => client("ftp://a.test/999", ["a.test"]));
    usage(() => client("ws://a.test/999", ["a.test"]));
  });

  it("leaves https bases and localhost as they were", () => {
    expect(() => client("https://3.basecampapi.com/999", ["a.test"])).not.toThrow();
    expect(() => client("http://localhost:3000/999")).not.toThrow();
    expect(() => client("http://127.0.0.1:3000/999", ["a.test"])).not.toThrow();
  });
});

describe("developmentHttpHosts: entries", () => {
  const malformed: [string, unknown][] = [
    ["a scheme", "http://a.test"],
    ["a port", "a.test:3001"],
    ["a path", "a.test/x"],
    ["a trailing slash", "a.test/"],
    ["a wildcard", "*"],
    ["a wildcard label", "*.a.test"],
    ["empty", ""],
    ["userinfo", "user@a.test"],
    ["a query", "a.test?x"],
    ["a fragment", "a.test#x"],
    ["whitespace", " a.test"],
    ["a backslash", "a.test\\x"],
    ["a bracketed literal", "[::1]"],
    ["a non-string", 42],
  ];
  for (const [what, entry] of malformed) {
    it(`refuses an entry with ${what} at construction`, () => {
      usage(() => createBasecampClient({
        accountId: "999", accessToken: "tok", baseUrl: "https://3.basecampapi.com/999",
        developmentHttpHosts: [entry as string],
      }));
    });
  }

  it("refuses a bare string rather than reading its characters as hosts", () => {
    usage(() => createBasecampClient({
      accountId: "999", accessToken: "tok", developmentHttpHosts: "a.test" as unknown as string[],
    }));
  });

  it("normalizes to lowercase, and the predicate matches exactly", () => {
    const hosts = normalizeDevelopmentHttpHosts(["A.Test"]);
    expect([...hosts]).toEqual(["a.test"]);
    expect(permitsCleartext(new URL("http://a.test:1/"), hosts)).toBe(true);
    expect(permitsCleartext(new URL("http://b.a.test/"), hosts)).toBe(false);
    expect(permitsCleartext(new URL("ws://a.test/"), hosts)).toBe(false);
    expect(permitsCleartext(new URL("http://localhost/"))).toBe(true);
  });
});

describe("developmentHttpHostRefusal", () => {
  it("accepts bare hosts, any case, and IPv4 literals", () => {
    for (const entry of ["a.test", "A.Test", DEV_HOST, "192.168.1.5", "localhost", "dev-box"]) {
      expect(developmentHttpHostRefusal(entry), entry).toBeNull();
    }
  });

  const refused: [string, unknown, RegExp][] = [
    ["a scheme", "http://a.test", /scheme/],
    ["a port", "a.test:3001", /port/],
    ["a path", "a.test/x", /path/],
    ["a backslash", "a.test\\x", /path/],
    ["a query", "a.test?x", /query/],
    ["a fragment", "a.test#x", /fragment/],
    ["userinfo", "user@a.test", /userinfo/],
    ["a wildcard", "*.a.test", /wildcard/],
    ["a bracketed literal", "[::1]", /bracketed/],
    ["an IPv6 literal", "::1", /IPv6/],
    ["empty", "", /empty/],
    ["whitespace", " a.test", /whitespace/],
    ["a non-ASCII name", "bücher.test", /spells/],
    ["a shortened IPv4 literal", "127.1", /spells/],
    ["an unparseable host", "a..b%", /./],
  ];
  for (const [what, entry, reason] of refused) {
    it(`refuses ${what}, echoing the entry with a reason`, () => {
      const refusal = developmentHttpHostRefusal(entry);
      expect(refusal).not.toBeNull();
      expect(refusal!.entry).toBe(entry);
      expect(refusal!.reason).toMatch(reason);
      expect(String(refusal)).toBe(`${JSON.stringify(entry)}: ${refusal!.reason}`);
    });
  }

  it("refuses a non-string rather than throwing, echoing it as a string", () => {
    for (const entry of [42, null, undefined, {}, ["a.test"]]) {
      expect(developmentHttpHostRefusal(entry)).toEqual({ entry: String(entry), reason: "is not a string" });
    }
    expect(developmentHttpHostRefusal(Object.create(null))).toMatchObject({ reason: "is not a string" });
  });

  it("is plain data: equal refusals are equal", () => {
    expect(developmentHttpHostRefusal("a.test:1")).toEqual(developmentHttpHostRefusal("a.test:1"));
    expect(Object.keys(developmentHttpHostRefusal("a.test:1")!)).toEqual(["entry", "reason"]);
  });

  // Parity: the constructor refuses an entry exactly when the public check does.
  const candidates: unknown[] = [
    "a.test", "A.TEST", "Mixed.Case.Test", "192.168.1.5", "localhost", "x", "a-b.test", "a.test.",
    "http://a.test", "a.test:3001", "a.test:", "a.test/", "a.test/x", "a.test\\x", "a.test?x", "a.test#x",
    "user@a.test", "user:pw@a.test", "*", "*.a.test", "[::1]", "::1", "", " ", " a.test", "a.test ", "a\tb",
    "bücher.test", "xn--bcher-kva.test", "127.1", "0x7f.0.0.1", "a..test", "%41.test", "a_b.test", 42, null,
  ];
  it.each(candidates.map((entry) => [JSON.stringify(entry) ?? String(entry), entry] as const))(
    "constructor and check agree on %s",
    (_label, entry) => {
      let constructorRefused = false;
      try {
        createBasecampClient({
          accountId: "999", accessToken: "tok", baseUrl: "https://3.basecampapi.com/999",
          developmentHttpHosts: [entry as string],
        });
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("usage");
        constructorRefused = true;
      }
      expect(constructorRefused).toBe(developmentHttpHostRefusal(entry) !== null);
    },
  );

  it("the constructor's message names the entry and the check's reason", () => {
    const error = usage(() => createBasecampClient({
      accountId: "999", accessToken: "tok", developmentHttpHosts: ["a.test:3001"],
    }));
    expect(error.message).toContain('"a.test:3001"');
    expect(error.message).toContain(developmentHttpHostRefusal("a.test:3001")!.reason);
  });
});

describe("developmentHttpHosts: never an origin exemption", () => {
  it("does not follow a pagination Link to another listed host, and that host gets no credential", async () => {
    const storage = vi.fn();
    server.use(
      http.get(`${DEV_BASE}/projects.json`, () =>
        HttpResponse.json([project(1)], {
          headers: { Link: `<${STORAGE_ORIGIN}/999/projects.json?page=2>; rel="next"` },
        })),
      http.all(`${STORAGE_ORIGIN}/*`, ({ request }) => {
        storage(request.headers.get("Authorization"));
        return HttpResponse.json([project(2)]);
      }),
    );
    const error = await client(DEV_BASE, [DEV_HOST, STORAGE_HOST]).projects.list().catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).message).toMatch(/different origin/);
    expect(storage).not.toHaveBeenCalled();
  });

  it("defaultExecutor refuses a request moved to another listed host before sending it", async () => {
    const fetch = vi.fn(async () => HttpResponse.json([]));
    const sdk = defaultExecutor({
      accessToken: "tok", baseUrl: DEV_BASE, developmentHttpHosts: [DEV_HOST, STORAGE_HOST], fetch,
    });
    const c = createBasecampClient({
      accountId: "999", baseUrl: DEV_BASE, developmentHttpHosts: [DEV_HOST, STORAGE_HOST],
      executor: (request) => sdk({ ...request, url: request.url.replace(DEV_ORIGIN, STORAGE_ORIGIN) }),
    });
    const error = await c.projects.list().catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    expect(fetch).not.toHaveBeenCalled();
  });

  it("defaultExecutor accepts a listed http base and sends on its origin", async () => {
    const urls: string[] = [];
    const sdk = defaultExecutor({
      accessToken: "tok", baseUrl: DEV_BASE, developmentHttpHosts: [DEV_HOST],
      fetch: async (r) => { urls.push(r.url); return HttpResponse.json([project(1)]); },
    });
    const c = createBasecampClient({ accountId: "999", baseUrl: DEV_BASE, developmentHttpHosts: [DEV_HOST], executor: sdk });
    expect((await c.projects.list()).map((p) => p.id)).toEqual([1]);
    expect(urls).toEqual([`${DEV_BASE}/projects.json`]);
  });

  it("defaultExecutor still refuses an http base whose host it was not given", () => {
    usage(() => defaultExecutor({ accessToken: "tok", baseUrl: DEV_BASE }));
  });

  it("an https base never follows a redirect down to a listed http host", async () => {
    const dev = vi.fn();
    let hops = 0;
    server.use(
      http.get("https://3.basecampapi.com/999/projects.json", () => {
        hops++;
        return new HttpResponse(null, { status: 302, headers: { Location: `${DEV_BASE}/projects.json` } });
      }),
      http.all(`${DEV_ORIGIN}/*`, ({ request }) => {
        dev(request.headers.get("Authorization"));
        return HttpResponse.json([]);
      }),
    );
    const error = await client("https://3.basecampapi.com/999", [DEV_HOST]).projects.list().catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).httpStatus).toBe(302);
    expect((error as BasecampError).message).toMatch(/downgrade/);
    expect(hops).toBe(1);
    expect(dev).not.toHaveBeenCalled();
  });

  it("an https base never follows a Link down to a listed http host", async () => {
    const dev = vi.fn();
    server.use(
      http.get("https://3.basecampapi.com/999/projects.json", () =>
        HttpResponse.json([project(1)], { headers: { Link: `<${DEV_BASE}/projects.json?page=2>; rel="next"` } })),
      http.all(`${DEV_ORIGIN}/*`, ({ request }) => {
        dev(request.headers.get("Authorization"));
        return HttpResponse.json([]);
      }),
    );
    const error = await client("https://3.basecampapi.com/999", [DEV_HOST]).projects.list().catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("api_error");
    expect((error as BasecampError).message).toMatch(/different origin/);
    expect(dev).not.toHaveBeenCalled();
  });

  it("follows a same-origin Link on a listed http base", async () => {
    server.use(http.get(`${DEV_BASE}/projects.json`, ({ request }) =>
      new URL(request.url).searchParams.get("page") === "2"
        ? HttpResponse.json([project(2)])
        : HttpResponse.json([project(1)], { headers: { Link: `<${DEV_BASE}/projects.json?page=2>; rel="next"` } })));
    expect((await client(DEV_BASE, [DEV_HOST]).projects.list()).map((p) => p.id)).toEqual([1, 2]);
  });
});

describe("developmentHttpHosts: downloads", () => {
  it("takes hop 2 to an http storage host with no Authorization", async () => {
    const hop2: (string | null)[] = [];
    server.use(
      http.get(`${DEV_ORIGIN}/999/blobs/abc/download/file.png`, () =>
        new HttpResponse(null, { status: 302, headers: { Location: `${STORAGE_ORIGIN}/signed/file.png?sig=1` } })),
      http.get(`${STORAGE_ORIGIN}/signed/file.png`, ({ request }) => {
        hop2.push(request.headers.get("Authorization"));
        return new HttpResponse("bytes", { headers: { "Content-Type": "image/png" } });
      }),
    );
    const c = client(DEV_BASE, [DEV_HOST, STORAGE_HOST]);
    const result = await c.downloadURL(`${DEV_ORIGIN}/999/blobs/abc/download/file.png`);
    expect(await new Response(result.body).text()).toBe("bytes");
    expect(hop2).toEqual([null]);
  });
});
