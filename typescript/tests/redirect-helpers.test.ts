/**
 * The standalone pagination helpers and authorization.getInfo send on the
 * SDK's default transport, so a redirect follows the SDK's policy (SPEC §13
 * "Redirect Handling") rather than the platform fetch's: off the origin a hop
 * carries nothing the auth strategy set, a Location carrying userinfo is
 * refused, and a 3xx not followed is an api_error, never a page to parse.
 *
 * Over two loopback origins, so the platform fetch really follows what it
 * follows; MSW passes them through.
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { createServer, type IncomingHttpHeaders, type IncomingMessage, type ServerResponse, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { http, passthrough } from "msw";
import { server } from "./setup.js";
import { BasecampError, createBasecampClient, fetchAllPages, paginateAll, type AuthStrategy } from "../src/index.js";

type Handler = (req: IncomingMessage, res: ServerResponse) => void;

let api: Server, foreign: Server;
let apiOrigin = "", foreignOrigin = "";
let apiHandler: Handler = (_req, res) => res.writeHead(500).end();
const apiSaw: Array<{ url: string; headers: IncomingHttpHeaders }> = [];
const foreignSaw: Array<{ url: string; headers: IncomingHttpHeaders }> = [];

const listen = (s: Server) => new Promise<string>((resolve) => {
  s.listen(0, "127.0.0.1", () => resolve(`http://127.0.0.1:${(s.address() as AddressInfo).port}`));
});

beforeAll(async () => {
  foreign = createServer((req, res) => {
    foreignSaw.push({ url: req.url ?? "", headers: req.headers });
    res.writeHead(200, { "Content-Type": "application/json" }).end("[]");
  });
  foreignOrigin = await listen(foreign);
  api = createServer((req, res) => {
    apiSaw.push({ url: req.url ?? "", headers: req.headers });
    apiHandler(req, res);
  });
  apiOrigin = await listen(api);
});

afterAll(async () => {
  await Promise.all([api, foreign].map((s) => new Promise((resolve) => s.close(resolve))));
});

beforeEach(() => {
  apiSaw.length = 0;
  foreignSaw.length = 0;
  server.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
});

const parse = (r: Response): Promise<unknown[]> => r.json() as Promise<unknown[]>;

/** Page 1 as fetchAllPages receives it: served from the API origin, naming page 2 there. */
function firstPage(): Response {
  const response = new Response('[{"id":1}]', {
    status: 200,
    headers: { "Content-Type": "application/json", Link: '</p.json?page=2>; rel="next"' },
  });
  Object.defineProperty(response, "url", { value: apiOrigin + "/p.json" });
  return response;
}

const expectApiError = (error: unknown, status: number) => {
  expect(error).toBeInstanceOf(BasecampError);
  expect((error as BasecampError).code).toBe("api_error");
  expect((error as BasecampError).httpStatus).toBe(status);
};

describe("fetchAllPages and paginateAll follow a page's redirect under the SDK's policy", () => {
  const walks = {
    fetchAllPages: (r: Response) => fetchAllPages(r, parse, "Bearer s3cret-tok"),
    paginateAll: async (r: Response) => {
      const pages: unknown[][] = [];
      for await (const page of paginateAll(r, parse, "Bearer s3cret-tok")) pages.push(page);
      return pages.flat();
    },
  };

  for (const [name, walk] of Object.entries(walks)) {
    it(`${name}: a page's 302 with no Location is api_error 302, not a page`, async () => {
      apiHandler = (_req, res) => res.writeHead(302, { "Content-Type": "application/json" }).end('[{"id":"redirect-body"}]');
      const error = await walk(firstPage()).catch((e: unknown) => e);
      expectApiError(error, 302);
    });

    it(`${name}: a page's 302 to a Location carrying userinfo is api_error 302, naming no credential`, async () => {
      apiHandler = (_req, res) => res.writeHead(302, { Location: `http://user:pw5ecret@${new URL(foreignOrigin).host}/p.json` }).end();
      const error = await walk(firstPage()).catch((e: unknown) => e);
      expectApiError(error, 302);
      expect((error as BasecampError).message).not.toContain("pw5ecret");
      expect(foreignSaw).toHaveLength(0);
    });

    it(`${name}: a page's cross-origin hop carries no Authorization`, async () => {
      apiHandler = (_req, res) => res.writeHead(302, { Location: foreignOrigin + "/moved.json" }).end();
      expect(await walk(firstPage())).toEqual([{ id: 1 }]);
      expect(apiSaw[0]!.headers["authorization"]).toBe("Bearer s3cret-tok");
      expect(foreignSaw).toHaveLength(1);
      expect(foreignSaw[0]!.headers["authorization"]).toBeUndefined();
    });
  }
});

describe("authorization.getInfo follows a redirect under the SDK's policy", () => {
  const strategy: AuthStrategy = {
    async authenticate(headers) {
      headers.set("Authorization", "Bearer s3cret-tok");
      headers.set("Cookie", "session=s3cret");
      headers.set("X-Signature", "s1g");
    },
  };
  const client = () => createBasecampClient({ accountId: "999", auth: strategy, enableRetry: false });

  it("a cross-origin hop carries nothing the auth strategy set", async () => {
    apiHandler = (_req, res) => res.writeHead(302, { Location: foreignOrigin + "/authorization.json" }).end();
    await client().authorization.getInfo({ endpoint: apiOrigin + "/authorization.json" }).catch(() => undefined);
    expect(apiSaw[0]!.headers["x-signature"]).toBe("s1g");
    expect(foreignSaw).toHaveLength(1);
    for (const name of ["authorization", "cookie", "x-signature"]) {
      expect(foreignSaw[0]!.headers[name], name).toBeUndefined();
    }
  });

  it("a hop to a Location carrying userinfo is api_error 302 and never sent", async () => {
    apiHandler = (_req, res) => res.writeHead(302, { Location: `http://user:pw5ecret@${new URL(foreignOrigin).host}/a.json` }).end();
    const error = await client().authorization.getInfo({ endpoint: apiOrigin + "/authorization.json" }).catch((e: unknown) => e);
    expectApiError(error, 302);
    expect((error as BasecampError).message).not.toContain("pw5ecret");
    expect(foreignSaw).toHaveLength(0);
  });

  it("is sent on the SDK's transport, not the client's fetch option", async () => {
    apiHandler = (_req, res) => res.writeHead(200, { "Content-Type": "application/json" })
      .end(JSON.stringify({ expires_at: "2030-01-01T00:00:00Z", identity: { id: 1 }, accounts: [] }));
    let customCalls = 0;
    const withFetch = createBasecampClient({
      accountId: "999", auth: strategy, enableRetry: false,
      fetch: (request) => { customCalls++; return globalThis.fetch(request); },
    });
    await withFetch.authorization.getInfo({ endpoint: apiOrigin + "/authorization.json" });
    expect(apiSaw).toHaveLength(1);
    expect(customCalls).toBe(0);
  });
});
