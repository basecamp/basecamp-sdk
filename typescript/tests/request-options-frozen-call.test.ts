/**
 * SPEC §13: a call's options are one frozen per-call snapshot, taken at the
 * operation's entry. A caller who mutates the options object it passed
 * (its headers map, its values, a configure added) while the call runs
 * changes nothing any later page, attempt, transport or executor sees.
 */
import { describe, it, expect } from "vitest";
import {
  createBasecampClient,
  defaultExecutor,
  requestOptionsFor,
  type BasecampClient,
  type RequestOptions,
} from "../src/index.js";

const API = "https://3.basecampapi.com/999";
const mark = Symbol("tenant");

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

type Seen = { page: string; header: string | null; value: unknown; configure: boolean };

function harness(stack: "default" | "executor" | "wrapped default") {
  const seen: Seen[] = [];
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  let firstPageSeen!: () => void;
  const firstPage = new Promise<void>((resolve) => { firstPageSeen = resolve; });
  const answer = async (url: string, header: string | null, options: RequestOptions | undefined): Promise<Response> => {
    const page = new URL(url).searchParams.get("page") ?? "1";
    seen.push({ page, header, value: options?.values?.[mark], configure: options?.configure !== undefined });
    if (page === "1") {
      firstPageSeen();
      await gate;
      return json([project(1)], { Link: `<${API}/projects.json?page=2>; rel="next"` });
    }
    return json([project(2)]);
  };
  const viaFetch = (r: Request) => answer(r.url, r.headers.get("X-Tenant"), requestOptionsFor(r));
  let client: BasecampClient;
  if (stack === "default") {
    client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API, enableRetry: false, fetch: (r) => viaFetch(r as Request) });
  } else if (stack === "executor") {
    client = createBasecampClient({
      accountId: "999", baseUrl: API,
      executor: (r) => answer(r.url, r.headers.get("X-Tenant"), r.requestOptions),
    });
  } else {
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: API, enableRetry: false, fetch: (r) => viaFetch(r as Request) });
    client = createBasecampClient({ accountId: "999", baseUrl: API, executor: (r) => sdk(r) });
  }
  return { client, seen, release, firstPage };
}

for (const stack of ["default", "executor", "wrapped default"] as const) {
  describe(`a call's options on the ${stack} stack`, () => {
    it("are frozen at entry: mutating the caller's object mid-walk changes nothing downstream", async () => {
      const { client, seen, release, firstPage } = harness(stack);
      const headers: Record<string, string> = { "X-Tenant": "a" };
      const values: Record<string | symbol, unknown> = { [mark]: "a" };
      const options: RequestOptions = { headers, values };
      let configured = 0;

      const walk = client.projects.list(undefined, options);
      await firstPage;
      headers["X-Tenant"] = "b";
      values[mark] = "b";
      (options as { configure?: (r: Request) => void }).configure = () => { configured++; };
      release();
      const items = await walk;

      expect(items.map((p) => p.id)).toEqual([1, 2]);
      expect(seen).toEqual([
        { page: "1", header: "a", value: "a", configure: false },
        { page: "2", header: "a", value: "a", configure: false },
      ]);
      expect(configured).toBe(0);
    });
  });
}
