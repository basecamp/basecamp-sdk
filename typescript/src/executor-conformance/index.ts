/**
 * Executor conformance: checks a {@link RequestExecutor} against the contract
 * the SDK relies on (SPEC §13 "Request Executor"), over a loopback HTTP server.
 *
 * Node only (it listens with node:http), and a subpath of its own so the main
 * entry never loads it:
 *
 * ```ts
 * import { runExecutorConformance } from "@37signals/basecamp/executor-conformance";
 * const report = await runExecutorConformance(myExecutor);
 * if (report.failed.length) throw new Error(report.failed.join(", "));
 * ```
 *
 * The executor is driven directly, as the SDK would drive it, with requests to
 * the loopback origin, and through a client built on it for the mapping halves. One that adds credentials, a cache or retries of its
 * own still passes, so long as it keeps the fifteen promises below (the two
 * page-walk cases pass an executor that keeps no tags or doesn't stage,
 * `read-your-writes` and `fresh-after-store` one with no store, and
 * `late-304` one that stores nothing or sends no validators). The sixteenth case,
 * `errors-pass-through`, checks the SDK's side of the seam instead: it
 * runs on an executor of its own and never calls the one given.
 */
import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import type { AddressInfo } from "node:net";
import {
  CacheMissError,
  isNotModified,
  retryPolicyFor,
  stagingOf,
  walkTagOf,
  type ExecutorRequest,
  type ExecutorRequestBody,
  type RequestExecutor,
} from "../executor.js";
import { PAGE_WALK, newWalkId, pageWalk, type PageWalk } from "../page-walk.js";
import { createBasecampClient } from "../client.js";
import { BasecampError, renderThrown } from "../errors.js";
import { CACHE_POLICY } from "../cache.js";
import type { RequestOptions } from "../request-options.js";

/** The case names, in the order they run. */
export const EXECUTOR_CONFORMANCE_CASES = [
  "sends-as-given",
  "statuses-pass-through",
  "non-idempotent-once",
  "write-redirect-not-followed",
  "cache-miss",
  "revalidation",
  "error-keeps-stored",
  "redirected-read-whole",
  "streaming-body",
  "cancellation",
  "page-walk-tag",
  "page-walk-staging",
  "read-your-writes",
  "fresh-after-store",
  "late-304",
  "errors-pass-through",
] as const;

export type ExecutorConformanceCaseName = (typeof EXECUTOR_CONFORMANCE_CASES)[number];

/**
 * How long one case may take by default, in milliseconds. An executor may
 * resend an idempotent request under its own retry policy (SPEC §13 rule 2),
 * and spends that policy's backoff inside the case: a read-retry policy like
 * Ktor's default (three retries at 1, 2 and 4 s plus up to 1 s of jitter
 * each, ~10 s per failing read) spends ~20 s in `error-keeps-stored`, which
 * reads two 5xx, and less in `statuses-pass-through` and
 * `non-idempotent-once`, whose client reads a 500 or 503. 60 s leaves room
 * for that. An executor whose policy waits longer shortens its backoff for the
 * conformance run (keep the retry rule, shorten the wait), or passes a larger
 * {@link ExecutorConformanceOptions.caseTimeoutMs}.
 */
export const EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS = 60_000;

export interface ExecutorConformanceResult {
  name: ExecutorConformanceCaseName;
  passed: boolean;
  /** Why it failed (absent when it passed). */
  detail?: string;
}

export interface ExecutorConformanceReport {
  cases: ExecutorConformanceResult[];
  passed: ExecutorConformanceCaseName[];
  failed: ExecutorConformanceCaseName[];
}

export interface ExecutorConformanceOptions {
  /** Run only these cases. */
  only?: readonly ExecutorConformanceCaseName[];
  /**
   * How long one case may take before it fails, in milliseconds (default
   * {@link EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS}, 60000). An executor that
   * retries an idempotent 5xx on its own spends its backoff inside the case:
   * `error-keeps-stored` reads two, and the client halves of
   * `statuses-pass-through` and `non-idempotent-once` three more, and the
   * budget covers all three cases. When your policy waits longer, shorten its
   * backoff for the conformance run (keep the retry rule, shorten the wait)
   * or pass more.
   */
  caseTimeoutMs?: number;
}

interface Received {
  method: string;
  path: string;
  headers: IncomingMessage["headers"];
  /** Name/value pairs as they arrived, duplicates kept. */
  rawHeaders: string[];
  body: Buffer;
}

type Handler = (received: Received, res: ServerResponse) => void;

class Loopback {
  readonly received: Received[] = [];
  #handler: Handler = (_r, res) => res.writeHead(500).end();
  readonly #server = createServer((req, res) => {
    const chunks: Buffer[] = [];
    req.on("data", (c: Buffer) => chunks.push(c));
    req.on("end", () => {
      const received = { method: req.method ?? "", path: req.url ?? "", headers: req.headers, rawHeaders: req.rawHeaders, body: Buffer.concat(chunks) };
      this.received.push(received);
      this.#handler(received, res);
    });
  });
  #origin = "";

  async start(): Promise<void> {
    await new Promise<void>((resolve) => this.#server.listen(0, "127.0.0.1", resolve));
    const { port } = this.#server.address() as AddressInfo;
    this.#origin = `http://127.0.0.1:${port}`;
  }

  reset(handler: Handler): void {
    this.received.length = 0;
    this.#handler = handler;
  }

  url(path: string): string {
    return this.#origin + path;
  }

  async stop(): Promise<void> {
    this.#server.closeAllConnections();
    await new Promise<void>((resolve) => this.#server.close(() => resolve()));
  }
}

class Failure extends Error {}

function check(condition: unknown, detail: string): asserts condition {
  if (!condition) throw new Failure(detail);
}

function request(
  loopback: Loopback,
  init: {
    method: string;
    path: string;
    headers?: Record<string, string>;
    body?: ExecutorRequestBody | null;
    idempotent?: boolean;
    signal?: AbortSignal;
    values?: RequestOptions["values"];
  },
): ExecutorRequest {
  const method = init.method;
  const idempotent = init.idempotent ?? (method === "GET" || method === "PUT" || method === "DELETE");
  return {
    operation: { service: "Conformance", operation: `Conformance${method}`, resourceType: "conformance", isMutation: method !== "GET" },
    method,
    url: loopback.url(init.path),
    headers: new Headers({ Accept: "application/json", "User-Agent": "basecamp-executor-conformance", ...init.headers }),
    body: init.body ?? null,
    idempotent,
    retryPolicy: retryPolicyFor(`Conformance${method}`, idempotent),
    requestOptions: { ...(init.signal ? { signal: init.signal } : {}), ...(init.values ? { values: init.values } : {}) },
    signal: init.signal,
  };
}

/** Every value a header arrived with, one entry per header line. */
function arrivals(received: Received, name: string): string[] {
  const values: string[] = [];
  for (let i = 0; i < received.rawHeaders.length; i += 2) {
    if (received.rawHeaders[i]!.toLowerCase() === name.toLowerCase()) values.push(received.rawHeaders[i + 1]!);
  }
  return values;
}

/** The body sends-as-given's server answers with, to be returned byte for byte. */
const AS_SENT = { ok: true, echo: "as sent", n: 1 };

/**
 * True when a header value is a comma-joined list: a comma outside a
 * parenthesised comment (RFC 9110 §5.6.5), where a User-Agent's product
 * comments may carry their own.
 */
function isJoinedList(value: string): boolean {
  let depth = 0;
  for (const character of value) {
    if (character === "(") depth++;
    else if (character === ")") depth = Math.max(0, depth - 1);
    else if (character === "," && depth === 0) return true;
  }
  return false;
}

const reply = (status: number, body: unknown = {}, headers: Record<string, string> = {}): Handler => (_r, res) => {
  res.writeHead(status, { "Content-Type": "application/json", ...headers });
  res.end(JSON.stringify(body));
};

/** A client on the executor, against the loopback origin (account 999 unless another is named). */
function clientOn(executor: RequestExecutor, loopback: Loopback, accountId = "999") {
  return createBasecampClient({ accountId, baseUrl: loopback.url(`/${accountId}`), executor });
}

/** A status reply as statuses-pass-through's server sends it, with a request id (and Retry-After on a 429 or 503). */
const statusReply = (status: number): Handler =>
  reply(status, { error: `status ${status}` }, {
    "X-Request-Id": `req-${status}`,
    ...(status === 429 || status === 503 ? { "Retry-After": "1" } : {}),
  });

/** How many requests at a path (query excluded) reached the server since the last reset. */
function countAt(loopback: Loopback, path: string): number {
  return loopback.received.filter((r) => r.path.split("?")[0] === path).length;
}

/** The SDK error's code and status, for a failure message. */
function surfaced(error: unknown): string {
  return error instanceof BasecampError
    ? `${error.code} (HTTP ${error.httpStatus ?? "none"})`
    : describe(error);
}

/** Collected failures, reported together, so one run names every half that failed. */
function failWith(failures: string[]): void {
  if (failures.length > 0) throw new Failure(failures.join("\n"));
}

// write-redirect-not-followed: every write here is answered with a
// same-origin redirect to WRITE_REDIRECT_LANDED, which answers anything (so a
// followed hop succeeds, and is counted there).
const WRITE_REDIRECT_LANDED = "/write-redirect/landed";
/** The account (and project id) of write-redirect-not-followed's client call, a project update answered 302. */
const WRITE_REDIRECT_ACCOUNT = 302;

/** The resource error-keeps-stored reads: 200 with an ETag until the case turns its failure on. */
const STORED_PROJECT_ID = 9;
const STORED_ETAG = '"v9"';
const STORED_NAME = "Stored";
const STORED_BODY =
  '{"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", ' +
  '"updated_at": "2025-01-01T00:00:00Z", "name": "Stored", ' +
  '"url": "https://3.basecampapi.com/1/projects/9.json", ' +
  '"app_url": "https://3.basecamp.com/1/projects/9"}';
/** The path error-keeps-stored's client reads (account 1). */
const STORED_PROJECT_PATH = `/1/projects/${STORED_PROJECT_ID}.json`;
/** The 5xx statuses error-keeps-stored answers the read with, in order. */
const FAILING_STATUSES = [503, 500] as const;

/** read-your-writes: a project no other case reads (account 1), and the token its update earns. */
const RYW_PROJECT_ID = 42;
const RYW_PROJECT_PATH = `/1/projects/${RYW_PROJECT_ID}.json`;
const RYW_TOKEN = "v1.conformance-ryw";
const RYW_NAME = "Read your writes";
const RYW_BODY =
  '{"id": 42, "status": "active", "created_at": "2025-01-01T00:00:00Z", ' +
  '"updated_at": "2025-01-01T00:00:00Z", "name": "Read your writes", ' +
  '"url": "https://3.basecampapi.com/1/projects/42.json", ' +
  '"app_url": "https://3.basecamp.com/1/projects/42"}';

/** fresh-after-store: a URL no other case reads, the token its reads carry, and the one its server mints. */
const FAS_PATH = "/fresh-after-store/item.json";
const FAS_SENT_TOKEN = "v1.conformance-fas-sent";
const FAS_MINTED_TOKEN = "v1.conformance-fas-minted";
/** Fresh for an hour: a store that answers a GET carrying Fresh-After from storage does so here. */
const FAS_CACHE_CONTROL = "private, max-age=3600";

/** One fresh-after-store execute, read whole. */
type FasAnswer =
  | { kind: "answer"; status: number; fetched: number | undefined; freshness: string | null; freshAfter: string | null }
  | { kind: "miss" }
  | { kind: "threw"; what: string };

async function fasRead(
  executor: RequestExecutor,
  loopback: Loopback,
  headers: Record<string, string>,
  policy?: "cache-only" | "network-only",
): Promise<FasAnswer> {
  let response: Response;
  try {
    response = await executor(
      request(loopback, { method: "GET", path: FAS_PATH, headers, ...(policy ? { values: { [CACHE_POLICY]: policy } } : {}) }),
    );
  } catch (error) {
    const missed = error instanceof CacheMissError || (error instanceof Error && error.name === "CacheMissError")
      || (error instanceof BasecampError && error.code === "cache_miss");
    if (policy === "cache-only" && missed) return { kind: "miss" };
    return { kind: "threw", what: describe(error) };
  }
  if (policy === "cache-only" && response.status === 504) {
    void response.body?.cancel().catch(() => {});
    return { kind: "miss" };
  }
  let fetched: number | undefined;
  try {
    const body = (await response.json()) as { fetched?: unknown };
    fetched = typeof body.fetched === "number" ? body.fetched : undefined;
  } catch {
    fetched = undefined;
  }
  return {
    kind: "answer",
    status: response.status,
    fetched,
    freshness: response.headers.get("Freshness"),
    freshAfter: response.headers.get("Fresh-After"),
  };
}

function describeFas(answer: FasAnswer): string {
  if (answer.kind === "miss") return "missed";
  if (answer.kind === "threw") return `threw ${answer.what}`;
  return `came back ${answer.status} with version ${answer.fetched ?? "unknown"}`;
}

/** The freshness claims an answer carries, named, or undefined when it carries none. */
function fasClaims(answer: FasAnswer): string | undefined {
  if (answer.kind !== "answer") return undefined;
  const claims = [
    answer.freshness !== null ? `Freshness: ${answer.freshness}` : undefined,
    answer.freshAfter !== null ? `Fresh-After: ${answer.freshAfter}` : undefined,
  ].filter((claim) => claim !== undefined);
  return claims.length > 0 ? claims.join(" and ") : undefined;
}

const isSuccess = (answer: FasAnswer): answer is Extract<FasAnswer, { kind: "answer" }> =>
  answer.kind === "answer" && answer.status >= 200 && answer.status <= 299;

/** redirected-read-whole: a download's hop 1, answered with a long-lived 302 and no body, to the file on the same origin. */
const DOWNLOAD_PATH = "/download/hop1";
const DOWNLOAD_FILE_PATH = "/download/file";
/** Where the download's redirect leads: the file, with a signed-style query the file route requires. */
const DOWNLOAD_FILE_TARGET = `${DOWNLOAD_FILE_PATH}?sig=conformance`;
/** The file the download's redirect leads to: never empty, so an empty body is never the file. */
const DOWNLOAD_FILE = new TextEncoder().encode("conformance download file");

/** What a cache-only read through a client came back with. */
type CachedRead = { kind: "hit"; name: string; stored: boolean; body: string } | { kind: "miss" } | { kind: "other"; what: string };

/**
 * Keeps the body bytes the executor returned for the stored resource, so a
 * hit is judged by the whole body, byte for byte, not by a decoded field.
 */
function recordingStoredBody(executor: RequestExecutor) {
  let last: Uint8Array | undefined;
  const recording: RequestExecutor = async (r) => {
    const response = await executor(r);
    if (new URL(r.url).pathname === STORED_PROJECT_PATH) last = new Uint8Array(await response.clone().arrayBuffer());
    return response;
  };
  return { executor: recording, take: () => { const body = last; last = undefined; return body; } };
}

const STORED_BYTES = new TextEncoder().encode(STORED_BODY);

async function cachedRead(client: ReturnType<typeof clientOn>, bodies: ReturnType<typeof recordingStoredBody>): Promise<CachedRead> {
  bodies.take();
  try {
    const project = await client.projects.get(STORED_PROJECT_ID, { values: { [CACHE_POLICY]: "cache-only" } });
    const body = bodies.take();
    const stored = body !== undefined && body.length === STORED_BYTES.length && body.every((b, i) => b === STORED_BYTES[i]);
    const text = body === undefined ? "no body" : JSON.stringify(new TextDecoder().decode(body).slice(0, 200));
    return { kind: "hit", name: String(project.name), stored, body: text };
  } catch (error) {
    if (error instanceof BasecampError && error.code === "cache_miss") return { kind: "miss" };
    return { kind: "other", what: error instanceof BasecampError ? `surfaced ${surfaced(error)}` : `threw ${describe(error)}` };
  }
}

/** True when the request's Cache-Control carries the only-if-cached directive. */
function carriesOnlyIfCached(received: Received): boolean {
  return String(received.headers["cache-control"] ?? "")
    .toLowerCase()
    .split(",")
    .some((directive) => directive.trim() === "only-if-cached");
}

/** Every request that reached the server carried only-if-cached. */
function checkAllOnlyIfCached(loopback: Loopback): void {
  for (const received of loopback.received) {
    check(carriesOnlyIfCached(received), `${received.path} reached the server without only-if-cached`);
  }
}

async function rejection(promise: Promise<unknown>): Promise<unknown> {
  try {
    await promise;
  } catch (error) {
    return error;
  }
  return undefined;
}

/** The URL page-walk-tag reads. */
const WALK_TAG_PATH = "/walk/tag.json";
/** The URL page-walk-staging reads, which the server changes on every fetch. */
const WALK_STAGE_PATH = "/walk/stage.json";

/** A networked GET as a walk's page (or no walk's) sends it; its body read and dropped. */
async function networkRead(executor: RequestExecutor, loopback: Loopback, path: string, walk: PageWalk | undefined): Promise<void> {
  const response = await executor(
    request(loopback, {
      method: "GET",
      path,
      headers: { "Cache-Control": "no-cache" },
      values: { [CACHE_POLICY]: "network-only", ...(walk ? { [PAGE_WALK]: walk } : {}) },
    }),
  );
  await response.arrayBuffer();
}

/** What a cache-only read of a page-walk case's URL came back with. */
type WalkCachedRead =
  | { kind: "hit"; tag: string | undefined; fetched: number | undefined }
  | { kind: "miss" }
  | { kind: "other"; what: string };

async function walkCachedRead(executor: RequestExecutor, loopback: Loopback, path: string): Promise<WalkCachedRead> {
  let response: Response;
  try {
    response = await executor(
      request(loopback, { method: "GET", path, headers: { "Cache-Control": "only-if-cached" }, values: { [CACHE_POLICY]: "cache-only" } }),
    );
  } catch (error) {
    if (error instanceof CacheMissError || (error instanceof Error && error.name === "CacheMissError")) return { kind: "miss" };
    if (error instanceof BasecampError && error.code === "cache_miss") return { kind: "miss" };
    return { kind: "other", what: `threw ${describe(error)}` };
  }
  if (response.status === 504) return { kind: "miss" };
  if (response.status < 200 || response.status > 299) return { kind: "other", what: `returned ${response.status}` };
  let fetched: number | undefined;
  try {
    const body = (await response.json()) as { fetched?: unknown };
    fetched = typeof body.fetched === "number" ? body.fetched : undefined;
  } catch {
    fetched = undefined;
  }
  return { kind: "hit", tag: walkTagOf(response), fetched };
}

/** The URLs late-304 reads: one outside any walk, one as a begun walk's page. */
const LATE_PLAIN_PATH = "/late-304/plain.json";
const LATE_WALK_PATH = "/late-304/walk.json";
/** How long late-304 waits for a read to reach the server or come back before it stops waiting. */
const LATE_WAIT_MS = 5000;

/** Resolves with the value, or with `undefined` once `ms` have passed. */
function within<T>(promise: Promise<T>, ms: number): Promise<T | undefined> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const expired = new Promise<undefined>((resolve) => {
    timer = setTimeout(() => resolve(undefined), ms);
  });
  return Promise.race([promise, expired]).finally(() => clearTimeout(timer));
}

type CaseFn = (executor: RequestExecutor, loopback: Loopback) => Promise<void>;

const CASES: Record<ExecutorConformanceCaseName, CaseFn> = {
  /** Method, URL (query included), caller headers and a JSON body arrive as handed over, once; the response comes back readable. */
  async "sends-as-given"(executor, loopback) {
    loopback.reset(reply(200, AS_SENT, { "X-Conformance-Echo": "back" }));
    const body = new TextEncoder().encode('{"name":"as given"}');
    const response = await executor(
      request(loopback, {
        method: "PUT",
        path: "/conformance/items/1.json?page=2&q=a%20b",
        headers: { "X-Conformance": "kept", "Content-Type": "application/json" },
        body: { source: body, length: body.length, contentType: "application/json" },
      }),
    );
    check(loopback.received.length === 1, `expected 1 request at the server, saw ${loopback.received.length}`);
    const got = loopback.received[0]!;
    check(got.method === "PUT", `method arrived as ${got.method}`);
    check(got.path === "/conformance/items/1.json?page=2&q=a%20b", `path arrived as ${got.path}`);
    check(got.headers["x-conformance"] === "kept", "the caller header X-Conformance did not arrive");
    // The request's headers are the complete set: each is set, never appended to.
    // Accept and Content-Type arrive exactly once and unchanged.
    for (const [name, value] of [
      ["Accept", "application/json"],
      ["Content-Type", "application/json"],
    ] as const) {
      const seen = arrivals(got, name);
      check(
        seen.length === 1 && seen[0] === value,
        `${name} should arrive exactly once as ${JSON.stringify(value)}, arrived as ${JSON.stringify(seen)}`,
      );
    }
    // User-Agent arrives exactly once. The executor may replace it with the
    // app's own (ideally keeping the SDK's token), but not add a second one,
    // which a fetch stack folds into one comma-joined line.
    const agents = arrivals(got, "User-Agent");
    check(
      agents.length === 1 && agents[0] !== "" && !isJoinedList(agents[0]!),
      `User-Agent should arrive exactly once, arrived as ${JSON.stringify(agents)}`,
    );
    check(String(got.headers["content-type"]).startsWith("application/json"), `Content-Type arrived as ${got.headers["content-type"]}`);
    check(got.body.toString("utf8") === '{"name":"as given"}', `body arrived as ${JSON.stringify(got.body.toString("utf8"))}`);
    check(response.status === 200, `returned status ${response.status}`);
    check(response.headers.get("X-Conformance-Echo") === "back", "the response header X-Conformance-Echo did not come back");
    const text = await response.text();
    check(text === JSON.stringify(AS_SENT), `the response body came back as ${JSON.stringify(text.slice(0, 200))}, not as sent`);
  },

  /**
   * Each status comes back as a Response with its status and headers, not
   * thrown; and a client on the executor maps each as SPEC §6 does.
   */
  async "statuses-pass-through"(executor, loopback) {
    for (const status of [304, 401, 403, 404, 422, 429, 500, 503]) {
      const headers: Record<string, string> = status === 429 || status === 503 ? { "Retry-After": "7" } : {};
      loopback.reset((_r, res) => {
        res.writeHead(status, { "Content-Type": "application/json", ...headers });
        res.end(status === 304 ? undefined : JSON.stringify({ error: `status ${status}` }));
      });
      let response: Response;
      try {
        // Not idempotent, so an executor that retries on its own still answers on the first reply.
        response = await executor(request(loopback, { method: "GET", path: `/conformance/status/${status}`, idempotent: false }));
      } catch (error) {
        throw new Failure(`a ${status} was thrown (${describe(error)}) instead of returned`);
      }
      check(response.status === status, `a ${status} came back as ${response.status}`);
      if (headers["Retry-After"]) {
        check(response.headers.get("Retry-After") === "7", `a ${status}'s Retry-After did not come back`);
      }
    }

    const client = clientOn(executor, loopback);
    // A 304 is api_error: the SDK over an executor sent no validator of its
    // own, so an executor with a cache answers its own revalidation as the stored 200.
    const expected: Array<[number, string]> = [
      [304, "api_error"], [401, "auth_required"], [403, "forbidden"], [404, "not_found"], [422, "validation"],
      [429, "rate_limit"], [500, "api_error"], [503, "api_error"],
    ];
    // Retry-After rides along at every status (SPEC §6). One second on 429
    // and 503, so an executor that retries an idempotent GET on its own
    // waits briefly; seven on a 403, which nothing retries.
    const retryAfter: Record<number, number> = { 403: 7, 429: 1, 503: 1 };
    for (const [status, code] of expected) {
      const after = retryAfter[status];
      loopback.reset((_r, res) => {
        res.writeHead(status, { "Content-Type": "application/json", ...(after ? { "Retry-After": String(after) } : {}) });
        res.end(status === 304 ? undefined : JSON.stringify({ error: `status ${status}` }));
      });
      const error = await rejection(client.projects.get(1));
      check(error instanceof BasecampError, `a client on the executor did not raise a BasecampError for a ${status} (${describe(error)})`);
      check(error.code === code, `a client on the executor mapped a ${status} to ${error.code}, expected ${code}`);
      check(error.httpStatus === status, `a client on the executor reported http status ${error.httpStatus} for a ${status}`);
      check(
        error.retryAfter === after,
        `a client on the executor reported retryAfter ${error.retryAfter} for a ${status}, expected ${after}`,
      );
    }
  },

  /** A request marked not idempotent reaches the server once, whatever comes back, and its 503 comes back as a response. */
  async "non-idempotent-once"(executor, loopback) {
    loopback.reset(reply(503, { error: "busy" }, { "Retry-After": "0" }));
    let outcome = "returned";
    let status: number | undefined;
    try {
      status = (await executor(request(loopback, { method: "POST", path: "/conformance/create", idempotent: false }))).status;
    } catch (error) {
      outcome = `threw ${describe(error)}`;
    }
    check(loopback.received.length === 1, `a non-idempotent POST answered 503 reached the server ${loopback.received.length} times (${outcome})`);
    // The server received the write: a throw would surface as the executor's
    // own error instead of the 503 the server sent, hiding that it arrived.
    check(status === 503, `a non-idempotent POST the server answered 503 should come back as a 503 response, but ${outcome === "returned" ? `came back as ${status}` : outcome}`);

    let executes = 0;
    const counted: RequestExecutor = (r) => {
      executes++;
      return executor(r);
    };
    loopback.reset(reply(503, { error: "busy" }, { "Retry-After": "0" }));
    const getError = await rejection(clientOn(counted, loopback).projects.get(1));
    check(executes === 1, `a client on the executor made ${executes} executes for one idempotent GET answered 503`);
    check(
      getError instanceof BasecampError && getError.httpStatus === 503,
      `a client on the executor should fail an idempotent GET the server kept answering 503 with its 503, but ${getError === undefined ? "it succeeded" : `it surfaced ${describe(getError)}`}`,
    );
  },

  /**
   * A write answered by a same-origin redirect, direct (a PUT answered 302, a
   * POST answered 307) and through a client (a project update answered 302).
   * The executor returns the 3xx (or rejects with the SDK's own `api_error`
   * carrying it, as `defaultExecutor` does) and sends nothing to its Location (SPEC §13
   * "Request Executor" rule 4, "Redirect Handling"): a followed write is a
   * different write (bc3 302s a recurring entry's PUT to its occurrence) or a
   * bodiless GET whose 200 reads as the write's success. Any request at the
   * Location counts, whatever its method.
   */
  async "write-redirect-not-followed"(executor, loopback) {
    const clientPath = `/${WRITE_REDIRECT_ACCOUNT}/projects/${WRITE_REDIRECT_ACCOUNT}.json`;
    loopback.reset((received, res) => {
      const path = received.path.split("?")[0];
      if (path === "/write-redirect/put" || path === clientPath) {
        res.writeHead(302, { Location: WRITE_REDIRECT_LANDED, "X-Request-Id": "req-302" });
        res.end();
      } else if (path === "/write-redirect/post") {
        res.writeHead(307, { Location: WRITE_REDIRECT_LANDED, "X-Request-Id": "req-307" });
        res.end();
      } else if (path === WRITE_REDIRECT_LANDED) {
        res.writeHead(200, { "Content-Type": "application/json" });
        res.end(STORED_BODY);
      } else {
        res.writeHead(404).end();
      }
    });
    const failures: string[] = [];
    for (const [method, path, status] of [["PUT", "/write-redirect/put", 302], ["POST", "/write-redirect/post", 307]] as const) {
      const before = countAt(loopback, WRITE_REDIRECT_LANDED);
      const body = new TextEncoder().encode('{"name":"redirected"}');
      const idempotent = method === "PUT";
      const built = request(loopback, {
        method,
        path,
        headers: { "Content-Type": "application/json" },
        body: { source: body, length: body.length, contentType: "application/json" },
        idempotent,
      });
      const redirected = `Redirected${method}`;
      try {
        const response = await executor({
          ...built,
          operation: { service: "Conformance", operation: redirected, resourceType: "conformance", isMutation: true },
          retryPolicy: retryPolicyFor(redirected, idempotent),
        });
        await response.arrayBuffer().catch(() => undefined);
        if (response.status !== status) {
          failures.push(`${method} answered ${status}: executor returned ${response.status}, not the ${status}`);
        }
      } catch (error) {
        // The SDK's own verdict on an unfollowed write redirect (defaultExecutor
        // rejects rather than resolves, since a browser hides a write's
        // redirect), which a client surfaces as it is. Any other throw fails.
        if (!(error instanceof BasecampError && error.code === "api_error" && error.httpStatus === status)) {
          failures.push(`${method} answered ${status}: executor threw ${describe(error)} instead of returning the ${status}`);
        }
      }
      const sent = countAt(loopback, path);
      if (sent !== 1) failures.push(`${method} answered ${status} reached the server ${sent} times, not once`);
      const followed = countAt(loopback, WRITE_REDIRECT_LANDED) - before;
      if (followed !== 0) {
        failures.push(`${method} answered ${status} was followed: ${followed} request(s) reached its Location; a write's redirect is returned, never followed`);
      }
    }

    let executes = 0;
    const counted: RequestExecutor = (r) => {
      executes++;
      return executor(r);
    };
    const before = countAt(loopback, WRITE_REDIRECT_LANDED);
    try {
      await clientOn(counted, loopback, String(WRITE_REDIRECT_ACCOUNT)).projects.update(WRITE_REDIRECT_ACCOUNT, { name: "redirected" });
      failures.push("client: a project update answered 302 succeeded");
    } catch (error) {
      if (!(error instanceof BasecampError)) {
        failures.push(`client: a project update answered 302 threw ${describe(error)}, not api_error 302`);
      } else if (error.code !== "api_error" || error.httpStatus !== 302) {
        failures.push(`client: a project update answered 302 surfaced as ${surfaced(error)}, not api_error 302`);
      }
    }
    if (executes !== 1) failures.push(`client: ${executes} executes for one update, not 1`);
    const sent = countAt(loopback, clientPath);
    if (sent !== 1) failures.push(`client: the update reached the server ${sent} times, not once`);
    const followed = countAt(loopback, WRITE_REDIRECT_LANDED) - before;
    if (followed !== 0) failures.push(`client: the update's 302 was followed: ${followed} request(s) reached its Location`);
    failWith(failures);
  },

  /**
   * An only-if-cached request the executor cannot answer ends in CacheMissError
   * or a 504, sent at most once, and any send that reaches the server carries
   * only-if-cached. An executor may answer a miss from its own store without
   * sending; one that sends the read without the directive fails even if it
   * then reports the miss, since the server answered it as a full read.
   */
  async "cache-miss"(executor, loopback) {
    // The server answers 504 only to a request carrying only-if-cached, so an
    // executor that drops the directive gets a 200 back and fails.
    const onlyIfCachedMiss: Handler = (received, res) => {
      if (carriesOnlyIfCached(received)) {
        reply(504, { error: "not cached" })(received, res);
      } else {
        reply(200, { id: 1, name: "sent without only-if-cached", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" })(received, res);
      }
    };
    loopback.reset(onlyIfCachedMiss);
    let outcome: string;
    try {
      const response = await executor(
        request(loopback, {
          method: "GET",
          path: `/conformance/uncached/${Date.now()}`,
          headers: { "Cache-Control": "only-if-cached" },
          values: { [CACHE_POLICY]: "cache-only" },
        }),
      );
      outcome = `returned ${response.status}`;
      check(response.status === 504, `an uncached only-if-cached request ${outcome}, expected 504 or CacheMissError`);
    } catch (error) {
      if (error instanceof Failure) throw error;
      check(
        error instanceof CacheMissError || (error instanceof Error && error.name === "CacheMissError"),
        `an uncached only-if-cached request threw ${describe(error)}, expected CacheMissError or a 504`,
      );
    }
    check(loopback.received.length <= 1, `an only-if-cached request reached the server ${loopback.received.length} times`);
    checkAllOnlyIfCached(loopback);

    loopback.reset(onlyIfCachedMiss);
    const error = await rejection(
      clientOn(executor, loopback).projects.get(Date.now(), { values: { [CACHE_POLICY]: "cache-only" } }),
    );
    check(
      error instanceof BasecampError && error.code === "cache_miss",
      `a client on the executor surfaced ${error instanceof BasecampError ? error.code : describe(error)} for a cache-only miss, expected cache_miss`,
    );
    check(loopback.received.length <= 1, `a client's cache-only read reached the server ${loopback.received.length} times`);
    checkAllOnlyIfCached(loopback);
    // A miss is final: resending a cache-only read finds the same empty cache.
    check(!(error instanceof BasecampError) || !error.retryable, "a client on the executor surfaced its cache-only miss as retryable");
  },

  /**
   * The server answers a read with 200 and ETag "v1", and the same read carrying
   * If-None-Match: "v1" with a bodiless 304. A client on the executor reads it
   * twice, and both reads succeed with the body: an executor that sends
   * validators resolves the 304 from its own cache as the stored 200.
   *
   * Then a second resource (ETag "v8") is executed twice directly. The flag
   * (`markNotModified`) is never required, but a response carrying it must be
   * a revalidation: during that execute the server received a request, the
   * last of them carried the resource's ETag as If-None-Match (so it was
   * answered 304), and the response is the 200 with the stored body.
   */
  async revalidation(executor, loopback) {
    const project = { id: 7, name: "Revalidated", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };
    const probed = { id: 8, name: "Probed", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };
    const PROBE_PATH = "/999/projects/8.json";
    loopback.reset((received, res) => {
      const [etag, body] = received.path === PROBE_PATH ? ['"v8"', probed] : ['"v1"', project];
      if (received.headers["if-none-match"] === etag) {
        res.writeHead(304, { ETag: etag });
        res.end();
      } else {
        res.writeHead(200, { "Content-Type": "application/json", ETag: etag });
        res.end(JSON.stringify(body));
      }
    });
    const client = clientOn(executor, loopback);
    for (const read of ["first", "second"]) {
      let got: { id?: number; name?: string };
      try {
        got = await client.projects.get(7);
      } catch (error) {
        const how = error instanceof BasecampError ? `${error.code} (http ${error.httpStatus})` : describe(error);
        throw new Failure(`the ${read} read failed with ${how}; an executor that sends If-None-Match must answer its 304 with the stored 200`);
      }
      check(got.id === 7 && got.name === "Revalidated", `the ${read} read came back without the body (${JSON.stringify(got)})`);
    }

    for (const probe of ["first", "second"]) {
      const before = loopback.received.length;
      const response = await executor(request(loopback, { method: "GET", path: PROBE_PATH }));
      if (!isNotModified(response)) continue;
      // A flag hides a change from observe, so it must mean the origin answered this execute 304.
      // Only the probe's own GETs: a validator sent to another resource proves nothing about this one.
      const during = loopback.received.slice(before).filter((r) => r.method === "GET" && r.path === PROBE_PATH);
      check(during.length > 0, `the ${probe} probe was flagged notModified, but no request reached the server during it`);
      const validator = during.at(-1)!.headers["if-none-match"];
      check(
        validator === '"v8"',
        `the ${probe} probe was flagged notModified, but the server's last request carried If-None-Match ${JSON.stringify(validator ?? null)}, not the resource's ETag "v8"`,
      );
      check(response.status === 200, `the ${probe} probe was flagged notModified with status ${response.status}, not the stored 200`);
      const text = await response.text();
      check(
        text === JSON.stringify(probed),
        `the ${probe} probe was flagged notModified, but came back with ${JSON.stringify(text.slice(0, 200))}, not the stored body`,
      );
    }
  },

  /**
   * SPEC §13 "Read-Your-Writes Tokens", through a client: an update answered
   * with a Fresh-After token, then a read of the same project, which must
   * reach the server carrying that token exactly once. The server answers it
   * 200 with an ETag, `Freshness: stale` and `Cache-Control: private,
   * no-store`, and the read returns that body. A cache-only read of the
   * project must then miss: an executor that stored the stale answer fails.
   * One with no store, or one that honours no-store, passes.
   */
  async "read-your-writes"(executor, loopback) {
    loopback.reset((received, res) => {
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      if (received.path.split("?")[0] !== RYW_PROJECT_PATH) return void res.writeHead(404).end();
      if (received.method === "PUT") {
        res.writeHead(200, { "Content-Type": "application/json", "Fresh-After": RYW_TOKEN });
        return void res.end(RYW_BODY);
      }
      res.writeHead(200, {
        "Content-Type": "application/json",
        ETag: '"ryw-stale"',
        Freshness: "stale",
        "Cache-Control": "private, no-store",
      });
      res.end(RYW_BODY);
    });
    const client = clientOn(executor, loopback, "1");
    try {
      await client.projects.update(RYW_PROJECT_ID, { name: RYW_NAME });
    } catch (error) {
      throw new Failure(`the update failed: ${surfaced(error)}`);
    }
    const failures: string[] = [];
    try {
      const project = await client.projects.get(RYW_PROJECT_ID);
      if (project.name !== RYW_NAME) failures.push(`the read came back as ${project.name}, not the body the server sent`);
    } catch (error) {
      throw new Failure(`the read failed: ${surfaced(error)}`);
    }
    const reads = loopback.received.filter((r) => r.method === "GET" && r.path.split("?")[0] === RYW_PROJECT_PATH);
    const read = reads[0];
    if (!read) {
      failures.push("the read never reached the server");
    } else {
      const tokens = arrivals(read, "fresh-after");
      if (tokens.length !== 1 || tokens[0] !== RYW_TOKEN) {
        failures.push(`the read reached the server with Fresh-After ${JSON.stringify(tokens)}, not ${RYW_TOKEN} exactly once`);
      }
    }
    try {
      const cached = await client.projects.get(RYW_PROJECT_ID, { values: { [CACHE_POLICY]: "cache-only" } });
      failures.push(`the cache-only read after it was a hit (${String(cached.name)}): the executor stored an answer that said Freshness: stale`);
    } catch (error) {
      if (!(error instanceof BasecampError && error.code === "cache_miss")) {
        failures.push(`the cache-only read after it surfaced ${surfaced(error)}, not cache_miss`);
      }
    }
    failWith(failures);
  },

  /**
   * A GET carrying `Fresh-After` goes to the origin, revalidates and is
   * stored, and no freshness claim is stored (SPEC §13 "Cache Policy and
   * Reactive Reads", "Reads that carry `Fresh-After`"). Six direct executes
   * on a URL no other case reads, whose server answers a matching
   * `If-None-Match` with a bare 304 and anything else 200 with the current
   * version, fresh for an hour: (1) a plain GET stores version 1; (2) a
   * network-only GET shows whether the executor sends validators; (3) a
   * cache-only GET whether it has a store; (4) a default-policy GET carrying
   * `Fresh-After` and `Cache-Control: no-cache`, as the SDK sends it, must
   * reach the server whatever the policy in its options says (with version
   * 1's validator, for an executor that sends them), answered 200 with
   * version 2, `Freshness: fresh` and a token, and come back as that 200,
   * both headers included; (5) a cache-only GET must answer version 2
   * carrying neither header; (6) a GET carrying `Fresh-After` and `Cache-Control: no-cache`
   * must reach the server (with version 2's validator), and its answer, the
   * stored 200 for the bare 304, must carry neither. An executor with no store
   * passes by missing in (3) and (5).
   */
  async "fresh-after-store"(executor, loopback) {
    let version = 1;
    let claim = false;
    const etagOf = (v: number) => `"fresh-after-store-${v}"`;
    loopback.reset((received, res) => {
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      if (received.path.split("?")[0] !== FAS_PATH) return void res.writeHead(404).end();
      if (received.headers["if-none-match"] === etagOf(version)) {
        res.writeHead(304, { ETag: etagOf(version), "Cache-Control": FAS_CACHE_CONTROL });
        return void res.end();
      }
      res.writeHead(200, {
        "Content-Type": "application/json",
        ETag: etagOf(version),
        "Cache-Control": FAS_CACHE_CONTROL,
        ...(claim ? { Freshness: "fresh", "Fresh-After": FAS_MINTED_TOKEN } : {}),
      });
      res.end(JSON.stringify({ fetched: version }));
    });
    /** The reads that reached the server, cache-only ones (answered 504) aside. */
    const reached = () => loopback.received.filter((r) => r.method === "GET" && !carriesOnlyIfCached(r));
    const validatorOf = (received: Received | undefined) => {
      const value = received?.headers["if-none-match"];
      return value === undefined ? "none" : String(value);
    };

    // (1) Version 1, stored by a plain read.
    const first = await fasRead(executor, loopback, {});
    if (!isSuccess(first) || first.fetched !== 1) throw new Failure(`step 1: the plain GET ${describeFas(first)}, not version 1`);

    // (2) Whether the executor sends validators.
    const beforeSecond = reached().length;
    const second = await fasRead(executor, loopback, { "Cache-Control": "no-cache" }, "network-only");
    if (!isSuccess(second) || second.fetched !== 1) throw new Failure(`step 2: the networkOnly GET ${describeFas(second)}, not version 1`);
    const secondSent = reached()[beforeSecond];
    if (!secondSent) throw new Failure("step 2: the networkOnly GET never reached the server");
    const validates = validatorOf(secondSent) === etagOf(1);

    // (3) Whether it has a store.
    const third = await fasRead(executor, loopback, { "Cache-Control": "only-if-cached" }, "cache-only");
    if (third.kind === "threw" || (third.kind === "answer" && !isSuccess(third))) {
      throw new Failure(`step 3: the cache-only GET ${describeFas(third)}`);
    }
    const stores = third.kind === "answer";
    if (stores && third.fetched !== 1) throw new Failure(`step 3: the cache-only GET ${describeFas(third)}, not version 1`);

    const failures: string[] = [];
    // (4) A default-policy GET carrying Fresh-After and no-cache, as the SDK
    // sends a read after a write, its copy fresh for an hour: a store keyed on
    // the policy option alone would answer it from storage.
    version = 2;
    claim = true;
    const beforeFourth = reached().length;
    let fourth: FasAnswer;
    try {
      fourth = await fasRead(executor, loopback, { "Fresh-After": FAS_SENT_TOKEN, "Cache-Control": "no-cache" });
    } finally {
      claim = false;
    }
    const fourthSent = reached()[beforeFourth];
    if (!fourthSent) {
      failures.push("step 4: a GET carrying Fresh-After never reached the server: it was answered from storage");
    } else {
      if (validates && validatorOf(fourthSent) !== etagOf(1)) {
        failures.push(
          `step 4: a GET carrying Fresh-After reached the server with If-None-Match ${validatorOf(fourthSent)}, not ${etagOf(1)} as the networkOnly GET did: the store stepped aside for it`,
        );
      }
      if (!isSuccess(fourth) || fourth.status !== 200 || fourth.fetched !== 2) {
        failures.push(`step 4: a GET carrying Fresh-After ${describeFas(fourth)}, not the server's 200 with version 2`);
      } else if (fourth.freshness !== "fresh" || fourth.freshAfter !== FAS_MINTED_TOKEN) {
        // The 200 comes back whole: the SDK captures its token and reads its
        // Freshness for require from what the executor returns.
        failures.push(
          `step 4: the 200 for a GET carrying Fresh-After came back with Freshness ${fourth.freshness ?? "absent"} and Fresh-After ${fourth.freshAfter ?? "absent"}, not the server's fresh and ${FAS_MINTED_TOKEN}: the store stripped them from the answer it returned`,
        );
      }
    }

    // (5) The store holds version 2, with no freshness claim.
    const fifth = await fasRead(executor, loopback, { "Cache-Control": "only-if-cached" }, "cache-only");
    if (fifth.kind === "threw" || (fifth.kind === "answer" && !isSuccess(fifth))) {
      failures.push(`step 5: the cache-only GET ${describeFas(fifth)}`);
    } else if (fifth.kind === "answer") {
      if (fifth.fetched !== 2) {
        failures.push(`step 5: the cache-only GET after a GET carrying Fresh-After answered version ${fifth.fetched ?? "unknown"}, not version 2: the store did not store that GET's answer`);
      }
      const claims = fasClaims(fifth);
      if (claims) failures.push(`step 5: the cache-only GET carried ${claims}: the store kept a freshness claim`);
    } else if (stores) {
      failures.push("step 5: the cache-only GET missed after a GET carrying Fresh-After, though step 3's was answered: the store dropped what it held");
    }

    // (6) Fresh-After and no-cache, as the SDK sends a read after a write.
    const beforeSixth = reached().length;
    const sixth = await fasRead(executor, loopback, { "Fresh-After": FAS_SENT_TOKEN, "Cache-Control": "no-cache" });
    const sixthSent = reached()[beforeSixth];
    if (!sixthSent) {
      failures.push("step 6: a GET carrying Fresh-After and Cache-Control: no-cache never reached the server");
    } else {
      // Judged only against a store that holds version 2: one that holds
      // version 1 already failed above, and sends that one's validator.
      if (validates && isSuccess(fifth) && fifth.fetched === 2 && validatorOf(sixthSent) !== etagOf(2)) {
        failures.push(
          `step 6: a GET carrying Fresh-After reached the server with If-None-Match ${validatorOf(sixthSent)}, not ${etagOf(2)}`,
        );
      }
      if (!isSuccess(sixth) || sixth.fetched !== 2) {
        failures.push(`step 6: a GET carrying Fresh-After ${describeFas(sixth)}, not version 2`);
      } else {
        const claims = fasClaims(sixth);
        const answeredBy = validatorOf(sixthSent) === etagOf(2) ? "a bare 304" : "a 200 that carried none";
        if (claims) failures.push(`step 6: the answer to a GET carrying Fresh-After, answered by ${answeredBy}, carried ${claims}: the store carried a stored freshness claim into it`);
      }
    }
    failWith(failures);
  },

  /**
   * A read stored, then the same read answered 503 (then 500), through a
   * client, as `observe` reads: network-only to fetch, cache-only to read what
   * is stored. The 5xx surfaces as `api_error` and leaves the stored copy
   * alone (SPEC §13 "Request Executor" rule 3): an executor that answered the
   * cache-only read before the 5xx answers it the same after, not with the
   * error and not with a miss. A hit is the body the server sent, byte for
   * byte, as the executor returned it. One that stores nothing (a cache-only miss
   * after the first read) must still miss after the 5xx, not serve the error
   * it stored.
   */
  async "error-keeps-stored"(executor, loopback) {
    let failingStatus: number | undefined;
    loopback.reset((received, res) => {
      // RFC 9111 §5.2.1.7: nothing is stored here, so only-if-cached is a 504.
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      if (received.path.split("?")[0] !== STORED_PROJECT_PATH) return void res.writeHead(404).end();
      // Once the case says so, every read that reaches the server is a 5xx, conditional or not.
      if (failingStatus !== undefined) return statusReply(failingStatus)(received, res);
      if (received.headers["if-none-match"] === STORED_ETAG) {
        res.writeHead(304, { ETag: STORED_ETAG });
        return void res.end();
      }
      res.writeHead(200, { "Content-Type": "application/json", ETag: STORED_ETAG, "Cache-Control": "max-age=3600" });
      res.end(STORED_BODY);
    });
    const bodies = recordingStoredBody(executor);
    const client = clientOn(bodies.executor, loopback, "1");
    const networkOnly = { values: { [CACHE_POLICY]: "network-only" } } as const;
    const failures: string[] = [];
    try {
      try {
        const project = await client.projects.get(STORED_PROJECT_ID, networkOnly);
        if (project.name !== STORED_NAME) failures.push(`the first read came back as ${project.name}`);
      } catch (error) {
        throw new Failure(`the first read failed: ${surfaced(error)}`);
      }
      let stores: boolean;
      const first = await cachedRead(client, bodies);
      if (first.kind === "hit") {
        stores = true;
        if (first.name !== STORED_NAME) failures.push(`the cache-only read after the first read came back as ${first.name}`);
        else if (!first.stored) failures.push(`the cache-only read after the first read came back with ${first.body}, not the stored body the server sent`);
      } else if (first.kind === "miss") {
        stores = false;
      } else {
        failWith([...failures, `the cache-only read after the first read ${first.what}, not the stored copy or cache_miss`]);
        return;
      }
      for (const status of FAILING_STATUSES) {
        failingStatus = status;
        try {
          await client.projects.get(STORED_PROJECT_ID, networkOnly);
          failures.push(`${status}: the read answered ${status} succeeded`);
        } catch (error) {
          if (!(error instanceof BasecampError)) {
            failures.push(`${status}: the read threw ${describe(error)}, not api_error ${status}`);
          } else if (error.code !== "api_error" || error.httpStatus !== status) {
            failures.push(`${status}: the read surfaced ${surfaced(error)}, not api_error ${status}`);
          }
        }
        const after = await cachedRead(client, bodies);
        if (after.kind === "hit" && (!stores || after.name !== STORED_NAME)) {
          failures.push(`${status}: the cache-only read after it came back as ${after.name}, not the stored copy`);
        } else if (after.kind === "hit" && !after.stored) {
          failures.push(`${status}: the cache-only read after it came back with ${after.body}, not the stored body the server sent`);
        } else if (after.kind === "miss" && stores) {
          failures.push(`${status}: the cache-only read after it missed: the ${status} removed the stored copy, which a 5xx leaves alone`);
        } else if (after.kind === "other") {
          failures.push(`${status}: the cache-only read after it ${after.what}: the ${status} replaced the stored copy`);
        }
      }
    } finally {
      failingStatus = undefined;
    }
    failWith(failures);
  },

  /**
   * A download's hop 1 (SPEC §14) as the SDK sends it (a GET carrying only
   * User-Agent, default policy), answered with a long-lived 302 and no body to
   * a file on the same origin, executed three times, so an executor that
   * stores the first answer serves the later ones from its store. Each answer
   * is the redirect itself (the SDK reads its Location and fetches the file)
   * or the file (the executor followed it). A 2xx with any other body is what
   * the SDK hands the caller as the file: an executor that keeps the
   * redirect's empty body under the download's URL as a 2xx serves an empty
   * file.
   */
  async "redirected-read-whole"(executor, loopback) {
    loopback.reset((received, res) => {
      const path = received.path.split("?")[0];
      if (path === DOWNLOAD_PATH) {
        res.writeHead(302, { Location: DOWNLOAD_FILE_TARGET, "Cache-Control": "max-age=31536000", "Content-Length": "0" });
        res.end();
      } else if (received.path === DOWNLOAD_FILE_TARGET) {
        res.writeHead(200, { "Content-Type": "application/octet-stream", "Cache-Control": "max-age=31536000", ETag: '"vfile"' });
        res.end(Buffer.from(DOWNLOAD_FILE));
      } else {
        res.writeHead(404).end();
      }
    });
    const file = Buffer.from(DOWNLOAD_FILE);
    const failures: string[] = [];
    for (const read of [1, 2, 3]) {
      const label = `read ${read}`;
      // As the client's downloadURL builds hop 1 for an executor: its
      // operation, User-Agent alone, the hop-1 retry policy, no options.
      const hop1: ExecutorRequest = {
        operation: { service: "Client", operation: "DownloadURL", resourceType: "download", isMutation: false },
        method: "GET",
        url: loopback.url(DOWNLOAD_PATH),
        headers: new Headers({ "User-Agent": "basecamp-executor-conformance" }),
        body: null,
        idempotent: true,
        retryPolicy: retryPolicyFor("DownloadURL", true),
        requestOptions: {},
        signal: undefined,
      };
      let response: Response;
      try {
        response = await executor(hop1);
      } catch (error) {
        failures.push(`${label}: execute threw ${describe(error)}`);
        continue;
      }
      const body = Buffer.from(await response.arrayBuffer().catch(() => new ArrayBuffer(0)));
      if (response.status >= 300 && response.status <= 399) {
        // The redirect as the server sent it: its 302, and a Location that
        // resolves, against hop 1's URL, to the file on this origin, query included.
        const location = response.headers.get("Location") ?? "";
        let resolved: string | undefined;
        try {
          resolved = location === "" ? undefined : new URL(location, hop1.url).href;
        } catch {
          resolved = undefined;
        }
        if (response.status !== 302 || resolved !== new URL(loopback.url(DOWNLOAD_FILE_TARGET)).href) {
          failures.push(`${label}: returned ${response.status} with Location ${location === "" ? "missing" : location}, not the redirect the server sent`);
        }
      } else if (response.status >= 200 && response.status <= 299) {
        if (!body.equals(file)) {
          failures.push(`${label}: returned ${response.status} with ${body.length} bytes that are not the file; a redirect's empty body kept as a ${response.status} is handed to the caller as the file`);
        }
      } else {
        failures.push(`${label}: returned ${response.status}, not the redirect or the file`);
      }
    }
    failWith(failures);
  },

  /**
   * A 1 MiB stream body is pulled and sent whole and in order, with its content
   * type; progress is checked only when the executor declares
   * `supportsUploadProgress`.
   */
  async "streaming-body"(executor, loopback) {
    loopback.reset(reply(201, { stored: true }));
    const chunks = Array.from({ length: 16 }, (_, i) => new Uint8Array(64 * 1024).fill(i + 1)); // 1 MiB, in order
    const total = chunks.reduce((n, c) => n + c.length, 0);
    let opened = 0;
    const reports: number[] = [];
    const source = (): ReadableStream<Uint8Array> => {
      opened++;
      let i = 0;
      return new ReadableStream<Uint8Array>({
        pull(controller) {
          const next = chunks[i++];
          if (next) controller.enqueue(next);
          else controller.close();
        },
      });
    };
    const response = await executor(
      request(loopback, {
        method: "POST",
        path: "/conformance/upload",
        headers: { "Content-Type": "application/octet-stream" },
        idempotent: false,
        body: { source, length: total, contentType: "application/octet-stream", onProgress: (sent) => reports.push(sent) },
      }),
    );
    check(response.status === 201, `the upload returned ${response.status}`);
    check(loopback.received.length === 1, `the upload reached the server ${loopback.received.length} times`);
    const got = loopback.received[0]!;
    check(got.body.length === total, `the server received ${got.body.length} of ${total} bytes`);
    const expected = Buffer.concat(chunks.map((c) => Buffer.from(c)));
    check(got.body.equals(expected), "the bytes the server received differ from the stream's");
    check(got.headers["content-type"] === "application/octet-stream", `Content-Type arrived as ${got.headers["content-type"]}`);
    check(opened >= 1, "the stream source was never opened");
    // Progress is a declared capability: checked only when the executor says it reports.
    if (executor.supportsUploadProgress === true) {
      check(reports.length > 0, "the executor declares supportsUploadProgress and never called onProgress");
      check(reports.at(-1) === total, `the last progress report said ${reports.at(-1)} of ${total} bytes sent`);
    }
  },

  /**
   * Aborting the request's signal while the server holds the answer rejects the
   * call promptly, nothing resolves, and the exchange ends at the server: an
   * executor that only stops waiting, leaving its send running, still holds
   * the connection and whatever the server does with the request.
   */
  async cancellation(executor, loopback) {
    let arrived!: () => void;
    const arrival = new Promise<void>((resolve) => { arrived = resolve; });
    // Counted per arrival: an executor that sends the held request more than
    // once must end every send, not just one.
    let arrivals = 0;
    let closures = 0;
    let closedOne = () => {};
    const held: ServerResponse[] = [];
    loopback.reset((received, res) => {
      held.push(res);
      if (received.path === "/conformance/hang") {
        arrivals++;
        // 'close' before the reply ended: the client gave up the exchange.
        res.on("close", () => { if (!res.writableEnded) { closures++; closedOne(); } });
        arrived();
      }
    });
    const controller = new AbortController();
    try {
      const pending = executor(request(loopback, { method: "GET", path: "/conformance/hang", signal: controller.signal })).then(
        (response) => ({ settled: "resolved" as const, detail: `status ${response.status}` }),
        (error: unknown) => ({ settled: "rejected" as const, detail: describe(error), error }),
      );
      // Bounded inside the case, so a send that never arrives still reaches the finally below.
      await withTimeout(arrival, 5000, "the held request never reached the server");
      controller.abort();
      const outcome = await withTimeout(pending, 2000, "the call was still pending 2s after its signal aborted");
      check(outcome.settled === "rejected", `the aborted call resolved (${outcome.detail})`);
      const error = "error" in outcome ? outcome.error : undefined;
      check(
        error === controller.signal.reason || (error instanceof Error && error.name === "AbortError"),
        `the aborted call rejected with ${outcome.detail}, not the platform's cancellation`,
      );
      const allClosed = new Promise<void>((resolve) => {
        closedOne = () => { if (closures >= arrivals) resolve(); };
        closedOne();
      });
      await withTimeout(allClosed, 2000, "executor: cancelling the call left the request open at the server");
      // Nothing is in flight here: the signal is aborted before the call, so there is nothing to hold.
      const mapped = await rejection(clientOn(executor, loopback).projects.get(1, { signal: AbortSignal.abort() }));
      check(mapped !== undefined, "a client on the executor resolved a call whose signal was already aborted");
      check(!(mapped instanceof BasecampError), `a client on the executor wrapped a cancellation as ${describe(mapped)}`);
    } finally {
      controller.abort();
      // Released only after the verdict, so an executor's detached send finishes instead of leaking.
      for (const res of held) {
        if (!res.writableEnded && !res.destroyed) reply(200, {})({} as Received, res);
      }
    }
  },

  /**
   * Networked GETs of one URL carrying a {@link PageWalk} the executor was
   * never told to begin, then cache-only reads of it (SPEC §13 "Page walks").
   * An executor that keeps no tags (or stores nothing) passes. One that
   * returns a tag must return the tag of the request that last stored or
   * refreshed the entry: a 200 under walk A's, a bare 304 under walk B's
   * (retagged though nothing else changed), and none after a 200 from a
   * request carrying no walk.
   */
  async "page-walk-tag"(executor, loopback) {
    let version = 1;
    let fresh = false;
    loopback.reset((received, res) => {
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      if (received.path !== WALK_TAG_PATH) return void res.writeHead(404).end();
      if (fresh) version++;
      const etag = `"walk-tag-${version}"`;
      if (received.headers["if-none-match"] === etag) {
        res.writeHead(304, { ETag: etag });
        return void res.end();
      }
      res.writeHead(200, { "Content-Type": "application/json", ETag: etag });
      res.end(JSON.stringify({ version }));
    });
    const walkA = pageWalk(newWalkId(), 1);
    const walkB = pageWalk(newWalkId(), 1);
    const steps: Array<{ what: string; walk: PageWalk | undefined; fresh: boolean; expected: string | undefined }> = [
      { what: "a 200 under walk A", walk: walkA, fresh: false, expected: walkA.tag },
      { what: "a 304 under walk B", walk: walkB, fresh: false, expected: walkB.tag },
      { what: "a 200 carrying no walk", walk: undefined, fresh: true, expected: undefined },
    ];
    const seen: Array<{ what: string; tag: string | undefined; expected: string | undefined }> = [];
    for (const step of steps) {
      fresh = step.fresh;
      await networkRead(executor, loopback, WALK_TAG_PATH, step.walk);
      const read = await walkCachedRead(executor, loopback, WALK_TAG_PATH);
      if (read.kind === "miss") return; // it stores nothing: no tag to check
      if (read.kind === "other") throw new Failure(`the cache-only read after ${step.what} ${read.what}`);
      seen.push({ what: step.what, tag: read.tag, expected: step.expected });
    }
    // An executor that keeps no tags answers every one with none.
    if (seen.every((s) => s.tag === undefined)) return;
    failWith(
      seen
        .filter((s) => s.tag !== s.expected)
        .map((s) => `after ${s.what}, the cache-only read's walkTag was ${JSON.stringify(s.tag ?? null)}, not ${JSON.stringify(s.expected ?? null)}`),
    );
  },

  /**
   * For an executor that implements `beginWalk` and `finishWalk` (one that
   * doesn't passes), through those calls and cache-only reads of one URL the
   * server changes on every fetch (SPEC §13 "Page walks"): a begun walk's 200
   * is not seen until it commits; an abandoned walk leaves the entry stored
   * before it; a committed one is answered with its body and tag; of two
   * overlapping walks committed in the opposite order to their begins, the
   * later-begun one's entry stands. An executor that removes an entry on a 404
   * must not bring it back when a walk that stored it before the 404 commits.
   */
  async "page-walk-staging"(executor, loopback) {
    const staging = stagingOf(executor);
    if (!staging) return;
    let fetched = 0;
    let gone = false;
    loopback.reset((received, res) => {
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      if (received.path !== WALK_STAGE_PATH || gone) return reply(404, { error: "gone" })(received, res);
      fetched++;
      res.writeHead(200, { "Content-Type": "application/json", ETag: `"walk-stage-${fetched}"` });
      res.end(JSON.stringify({ fetched }));
    });
    const failures: string[] = [];
    const read = () => walkCachedRead(executor, loopback, WALK_STAGE_PATH);
    /** Checks the cache-only answer is the fetch numbered `fetch`, with `tag` when it returns one. */
    const expect = async (when: string, fetch: number, tag?: string): Promise<void> => {
      const got = await read();
      if (got.kind === "miss") failures.push(`${when}: the cache-only read missed, not fetch ${fetch}`);
      else if (got.kind === "other") failures.push(`${when}: the cache-only read ${got.what}`);
      else if (got.fetched !== fetch) failures.push(`${when}: the cache-only read answered fetch ${got.fetched ?? "unknown"}, not fetch ${fetch}`);
      else if (tag !== undefined && got.tag !== undefined && got.tag !== tag) {
        failures.push(`${when}: the cache-only read's walkTag was ${JSON.stringify(got.tag)}, not ${JSON.stringify(tag)}`);
      }
    };

    // The entry before any walk: fetch 1, stored with no walk.
    await networkRead(executor, loopback, WALK_STAGE_PATH, undefined);
    const before = await read();
    if (before.kind === "miss") return; // it stores nothing: nothing to stage
    if (before.kind === "other") throw new Failure(`the cache-only read after the first fetch ${before.what}`);

    // Abandoned: unseen while held, and gone after.
    const abandoned = newWalkId();
    await staging.beginWalk(abandoned);
    await networkRead(executor, loopback, WALK_STAGE_PATH, pageWalk(abandoned, 1));
    await expect("a begun walk's 200, before it finished", 1);
    await staging.finishWalk(abandoned, false);
    await expect("a walk abandoned after its 200", 1);

    // Committed: unseen while held, then its body and tag.
    const committed = newWalkId();
    await staging.beginWalk(committed);
    await networkRead(executor, loopback, WALK_STAGE_PATH, pageWalk(committed, 1));
    await expect("a begun walk's 200, before it committed", 1);
    await staging.finishWalk(committed, true);
    await expect("a walk committed after its 200", 3, `${committed}/1`);

    // Overlapping: X begins, then Y; each fetches; Y commits, then X. Y's stands.
    const x = newWalkId();
    const y = newWalkId();
    await staging.beginWalk(x);
    await staging.beginWalk(y);
    await networkRead(executor, loopback, WALK_STAGE_PATH, pageWalk(x, 1));
    await networkRead(executor, loopback, WALK_STAGE_PATH, pageWalk(y, 1));
    await staging.finishWalk(y, true);
    await staging.finishWalk(x, true);
    await expect("two overlapping walks committed in the opposite order to their begins", 5, `${y}/1`);

    // A removal during a held walk: the walk's commit does not bring the entry back.
    const removed = newWalkId();
    await staging.beginWalk(removed);
    await networkRead(executor, loopback, WALK_STAGE_PATH, pageWalk(removed, 1));
    gone = true;
    await networkRead(executor, loopback, WALK_STAGE_PATH, undefined);
    gone = false;
    const afterRemoval = await read();
    await staging.finishWalk(removed, true);
    if (afterRemoval.kind === "miss") {
      const afterCommit = await read();
      if (afterCommit.kind !== "miss") {
        failures.push("a walk that stored the entry before a 404 removed it brought it back when it committed");
      }
    }
    failWith(failures);
  },

  /**
   * A 304 that arrives after a newer response was stored refreshes only the
   * entry its own request validated (SPEC §13 "Page walks", §17 step 2): it
   * never writes the older entry back over the newer one. Read A, network-only,
   * goes out carrying `If-None-Match` for version 1, and the server holds it; meanwhile
   * read B stores version 2 under another ETag; then A is answered with a bare
   * 304. A cache-only read must still answer version 2. Run outside any walk,
   * and, for an executor that stages walks, with A as a begun walk's page,
   * checked again after that walk commits. An executor that stores nothing,
   * sends no validator, or never lets B past the held A passes.
   */
  async "late-304"(executor, loopback) {
    let version = 1;
    let holdNext = false;
    let held: ServerResponse | undefined;
    let arrived: () => void = () => {};
    const etagOf = (v: number) => `"late-304-${v}"`;
    loopback.reset((received, res) => {
      if (carriesOnlyIfCached(received)) return reply(504, { error: "not cached" })(received, res);
      const path = received.path.split("?")[0];
      if (path !== LATE_PLAIN_PATH && path !== LATE_WALK_PATH) return reply(404, { error: "not found" })(received, res);
      const validator = received.headers["if-none-match"];
      if (holdNext && validator === etagOf(1)) {
        holdNext = false;
        held = res;
        return arrived();
      }
      if (validator === etagOf(version)) {
        res.writeHead(304, { ETag: etagOf(version) });
        return void res.end();
      }
      res.writeHead(200, { "Content-Type": "application/json", ETag: etagOf(version) });
      res.end(JSON.stringify({ fetched: version }));
    });
    const release = () => {
      const res = held;
      held = undefined;
      if (res && !res.writableEnded && !res.destroyed) res.writeHead(304, { ETag: etagOf(1) }).end();
    };
    const staging = stagingOf(executor);
    const failures: string[] = [];

    const half = async (label: string, path: string, walked: boolean): Promise<boolean> => {
      version = 1;
      holdNext = false;
      const read = () => walkCachedRead(executor, loopback, path);
      const describeRead = (got: WalkCachedRead) =>
        got.kind === "miss" ? "missed" : got.kind === "other" ? got.what : `answered version ${got.fetched ?? "unknown"}`;
      // Version 1, stored by a plain read.
      const first = await executor(request(loopback, { method: "GET", path }));
      await first.arrayBuffer();
      const stored = await read();
      if (stored.kind === "miss") return false; // it stores nothing: no store to overwrite
      if (stored.kind === "other") throw new Failure(`${label}: the cache-only read after the first read ${stored.what}`);

      const walkId = walked ? newWalkId() : undefined;
      let finished = false;
      if (walkId) await staging!.beginWalk(walkId);
      try {
        // A: the read whose 304 arrives late.
        const arrival = new Promise<"held">((resolve) => { arrived = () => resolve("held"); });
        holdNext = true;
        // network-only, as a walk's pages and observe's network reads go: an
        // executor with a store still sends its validator, where a plain read
        // of a fresh entry may be answered from the store and never reach here.
        const a = executor(
          request(loopback, {
            method: "GET",
            path,
            headers: { "Cache-Control": "no-cache" },
            values: { [CACHE_POLICY]: "network-only", ...(walkId ? { [PAGE_WALK]: pageWalk(walkId, 1) } : {}) },
          }),
        )
          .then(async (response) => ({ status: response.status, body: await response.text() }))
          // catch, not then's second argument: a body that fails to read is A's outcome too.
          .catch((error: unknown) => ({ status: 0, body: describe(error) }));
        let aEnded = false;
        void a.then(() => { aEnded = true; });
        const outcome = await within(Promise.race([arrival, a.then(() => "done" as const)]), LATE_WAIT_MS);
        holdNext = false;
        if (outcome === undefined) throw new Failure(`${label}: read A neither reached the server nor came back within ${LATE_WAIT_MS}ms`);
        if (outcome === "done") return true; // it sent no If-None-Match for version 1: nothing comes back late

        // B: version 2, under another ETag, stored while A's 304 is held.
        version = 2;
        const b = networkRead(executor, loopback, path, undefined);
        // B failing (a pool that would not give it a connection, say) stores
        // nothing newer, which the cache-only read below sees: not a failure here.
        const bDone = await within(b.then(() => true, () => true), LATE_WAIT_MS);
        if (bDone === undefined) {
          // B waits on A (one connection, or coalesced reads): no newer entry can land first.
          release();
          await Promise.allSettled([a, b]);
          return true;
        }
        const newer = await read();
        if (newer.kind !== "hit" || newer.fetched !== 2) {
          // B's 200 was not stored: nothing newer for A's 304 to overwrite.
          release();
          await a;
          return true;
        }

        if (aEnded) {
          // A ended before its reply was released (its own timeout, say): nothing can reach it late.
          release();
          return true;
        }
        release();
        const answered = await a;
        if (answered.status < 200 || answered.status > 299) {
          failures.push(`${label}: read A, answered 304 after a newer 200 was stored, came back ${answered.status ? `with ${answered.status}` : `as ${answered.body}`}`);
        }
        const after = await read();
        if (after.kind !== "hit" || after.fetched !== 2) {
          failures.push(`${label}: after a 304 for version 1 arrived late, the cache-only read ${describeRead(after)}, not version 2`);
        }
        if (walkId) {
          finished = true;
          await staging!.finishWalk(walkId, true);
          const committed = await read();
          if (committed.kind !== "hit" || committed.fetched !== 2) {
            failures.push(`${label}: after the walk committed, the cache-only read ${describeRead(committed)}, not version 2`);
          }
        }
        return true;
      } finally {
        release();
        if (walkId && !finished) await staging!.finishWalk(walkId, false);
      }
    };

    const stores = await half("outside a walk", LATE_PLAIN_PATH, false);
    if (stores && staging) await half("a begun walk's page", LATE_WALK_PATH, true);
    failWith(failures);
  },

  /**
   * An error of the suite's own type, thrown by a suite-owned executor, reaches
   * the caller of a client on it as that same instance, unwrapped (SPEC §13
   * "The executor's own errors are the app's"). The SDK's side of the seam, as
   * the app links it: the given executor is not called.
   */
  async "errors-pass-through"(_executor, loopback) {
    const thrown = new SuiteExecutorError();
    const throwing: RequestExecutor = async () => { throw thrown; };
    const error = await rejection(clientOn(throwing, loopback).projects.get(1));
    check(error !== undefined, "a client on an executor that throws resolved the call");
    check(
      error === thrown,
      `a client on the executor surfaced ${describe(error)} for the executor's own error, not that same instance${
        error instanceof BasecampError && error.cause === thrown ? " (it was wrapped)" : ""
      }`,
    );
  },
};

/** The suite's private error type, which no SDK code can recognise. */
class SuiteExecutorError extends Error {
  constructor() {
    super("the conformance suite's own executor error");
    this.name = "SuiteExecutorError";
  }
}

function describe(error: unknown): string {
  return error instanceof Error ? `${error.name}: ${error.message}` : renderThrown(error);
}

async function withTimeout<T>(promise: Promise<T>, ms: number, detail: string): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const expired = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Failure(detail)), ms);
  });
  try {
    return await Promise.race([promise, expired]);
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Runs the conformance cases against an executor and reports each one. It
 * never throws for a failing case; read {@link ExecutorConformanceReport.failed}.
 */
export async function runExecutorConformance(
  executor: RequestExecutor,
  options: ExecutorConformanceOptions = {},
): Promise<ExecutorConformanceReport> {
  const names = EXECUTOR_CONFORMANCE_CASES.filter((name) => !options.only || options.only.includes(name));
  const timeoutMs = options.caseTimeoutMs ?? EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS;
  const loopback = new Loopback();
  await loopback.start();
  const cases: ExecutorConformanceResult[] = [];
  try {
    for (const name of names) {
      try {
        await withTimeout(CASES[name](executor, loopback), timeoutMs, `the case did not finish within ${timeoutMs}ms`);
        cases.push({ name, passed: true });
      } catch (error) {
        cases.push({ name, passed: false, detail: error instanceof Failure ? error.message : `threw ${describe(error)}` });
      }
    }
  } finally {
    await loopback.stop();
  }
  return {
    cases,
    passed: cases.filter((c) => c.passed).map((c) => c.name),
    failed: cases.filter((c) => !c.passed).map((c) => c.name),
  };
}
