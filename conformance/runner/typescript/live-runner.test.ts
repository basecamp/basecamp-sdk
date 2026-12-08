/**
 * Live-mode conformance runner.
 *
 * Loads only mode="live" tests from conformance/tests/, dispatches each
 * through the SDK against a real Basecamp backend, captures raw wire
 * responses, validates them against the OpenAPI response schema, and
 * reports per-test pass/skip/fail.
 *
 * Gating: opt-in via BASECAMP_LIVE=1. Without it, the entire suite skips
 * — make check stays fully offline.
 *
 * This runner is the canonical wire-capturer (per §5f of the BC5-readiness
 * plan); other-language runners replay these snapshots in PR 3.
 */

import { describe, it, beforeAll, expect } from "vitest";
import { createBasecampClient } from "@37signals/basecamp";
import type { BasecampClient } from "@37signals/basecamp";
import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";

import {
  installWireCapture,
  type WireSnapshot,
  type WirePage,
  type PersistedWireSnapshot,
} from "./wire-capture.js";
import { validateResponse, type ValidationResult } from "./schema-validator.js";
import {
  LIVE_OPERATIONS,
  assertDispatchCoverage,
} from "./live-dispatch.js";
import { resolveFixtureId, type Backend, type FixtureContext } from "./fixtures.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const TESTS_DIR = path.resolve(__dirname, "../../tests");

const LIVE_ENABLED = process.env.BASECAMP_LIVE === "1";
const TOKEN = process.env.BASECAMP_TOKEN;
const ACCOUNT_ID = process.env.BASECAMP_ACCOUNT_ID;
// BASECAMP_HOST is origin-only (e.g. https://3.basecampapi.com); we append
// /{accountId} to mirror createBasecampClient's default URL composition.
const HOST = process.env.BASECAMP_HOST?.replace(/\/$/, "");
const RECORD_DIR = process.env.LIVE_RECORD_DIR;
// Backend label namespaces snapshots so BC4 and BC5 runs don't collide.
const BACKEND: Backend = (process.env.BASECAMP_BACKEND ?? "unknown") as Backend;
// Per-test budget. Vitest's 5 s default is too short for a live call: a
// paginated feed or a 429 retry backoff runs past it, and the test fails.
// LIVE_TEST_TIMEOUT_MS overrides the default; it is read only in live mode, so
// a stray value can't break the offline suite.
const DEFAULT_LIVE_TEST_TIMEOUT_MS = 120_000;
// Node runs a timer past 2^31 - 1 ms after 1 ms instead.
const MAX_TIMER_MS = 2_147_483_647;
const LIVE_TEST_TIMEOUT_MS = LIVE_ENABLED
  ? parseTimeout(process.env.LIVE_TEST_TIMEOUT_MS)
  : DEFAULT_LIVE_TEST_TIMEOUT_MS;

function parseTimeout(raw: string | undefined): number {
  if (raw === undefined || raw === "") return DEFAULT_LIVE_TEST_TIMEOUT_MS;
  const ms = Number(raw);
  if (!Number.isInteger(ms) || ms <= 0 || ms > MAX_TIMER_MS) {
    throw new Error(
      `LIVE_TEST_TIMEOUT_MS must be a whole number of milliseconds from 1 to ${MAX_TIMER_MS}, got ${JSON.stringify(raw)}`,
    );
  }
  return ms;
}

// Live tests share the one global fetch that installWireCapture wraps. When a
// test times out, Vitest fails it and moves on, but it can't stop the test's
// body: its late requests would run through the next test's wrapper and land
// in that test's snapshot. So each body waits for the one before it to end,
// timed out or not, before it makes a request of its own.
let captureChain: Promise<void> = Promise.resolve();

function serialized<T>(body: () => Promise<T>): Promise<T> {
  const run = captureChain.then(body);
  captureChain = run.then(
    () => undefined,
    () => undefined,
  );
  return run;
}

interface LiveAssertion {
  type: "liveCallSucceeds" | "liveResponseFieldsRequired" | "liveResponseFieldsExpected" | "liveSchemaValidate";
  fields?: string[];
  enabled?: boolean;
}

interface LiveTestCase {
  mode: "live";
  name: string;
  description?: string;
  operation: string;
  fixtureIds?: Record<string, string>;
  liveAssertions: LiveAssertion[];
  tags?: string[];
}

interface RawTestCase {
  mode?: string;
  operation?: string;
}

function loadLiveTests(): { filename: string; tests: LiveTestCase[] }[] {
  const files = fs
    .readdirSync(TESTS_DIR)
    .filter((f) => f.endsWith(".json"))
    .sort();

  return files
    .map((filename) => {
      const content = fs.readFileSync(path.join(TESTS_DIR, filename), "utf-8");
      const all = JSON.parse(content) as RawTestCase[];
      const tests = all.filter((tc) => tc.mode === "live") as LiveTestCase[];
      return { filename, tests };
    })
    .filter((suite) => suite.tests.length > 0);
}

interface RunSummary {
  /** Field paths seen on raw wire bodies but not declared in the OpenAPI schema. */
  extrasObserved: Map<string, Set<string>>;
}

const summary: RunSummary = {
  extrasObserved: new Map(),
};

function recordExtras(operation: string, extras: string[]): void {
  if (extras.length === 0) return;
  let bucket = summary.extrasObserved.get(operation);
  if (!bucket) {
    bucket = new Set();
    summary.extrasObserved.set(operation, bucket);
  }
  for (const e of extras) bucket.add(e);
}

function persistSnapshot(testName: string, operation: string, snapshot: WireSnapshot): void {
  if (!RECORD_DIR) return;
  const wireDir = path.join(RECORD_DIR, BACKEND, "wire");
  fs.mkdirSync(wireDir, { recursive: true });
  const safeName = testName.replace(/[^a-z0-9_-]+/gi, "_");
  const file = path.join(wireDir, `${safeName}.json`);
  // Top-level `operation` lets replay runners (PR 3) dispatch without
  // re-parsing the live-my-surface fixture. Spread `snapshot` first so
  // `operation` stays authoritative even if WireSnapshot ever grows a
  // colliding key.
  const payload: PersistedWireSnapshot = { ...snapshot, operation };
  fs.writeFileSync(file, JSON.stringify(payload, null, 2));
}

/**
 * Persist a skip-marker snapshot for a test that skipped before wire capture
 * (fixture-ID not resolvable). Downstream replay runners require a snapshot
 * file for every live fixture entry; the marker satisfies that completeness
 * gate while recording — machine-readably — that there is nothing to decode.
 */
function persistSkipMarker(testName: string, operation: string, reason: string): void {
  if (!RECORD_DIR) return;
  const wireDir = path.join(RECORD_DIR, BACKEND, "wire");
  fs.mkdirSync(wireDir, { recursive: true });
  const safeName = testName.replace(/[^a-z0-9_-]+/gi, "_");
  const file = path.join(wireDir, `${safeName}.json`);
  const payload: PersistedWireSnapshot = {
    operation,
    skipped: true,
    skip_reason: reason,
    pages: [],
    pages_count: 0,
  };
  fs.writeFileSync(file, JSON.stringify(payload, null, 2));
}

function checkRequiredFields(page: WirePage, fields: string[]): string[] {
  const errors: string[] = [];
  const body = page.body;
  for (const fieldPath of fields) {
    if (!fieldExists(body, fieldPath)) {
      errors.push(`required field absent: ${fieldPath}`);
    }
  }
  return errors;
}

function fieldExists(value: unknown, fieldPath: string): boolean {
  const parts = fieldPath.split(".");
  let cur: unknown = value;
  for (let i = 0; i < parts.length; i++) {
    const part = parts[i];
    if (cur === null || cur === undefined) return false;
    if (typeof cur !== "object") return false;
    if (Array.isArray(cur)) {
      // Array path means "every item must have this field". Empty arrays count as present.
      // Pass the suffix from the current segment (`i`), not `parts.indexOf(part)`:
      // the latter returns the first occurrence and misroutes paths with repeated
      // segment names (e.g. `a.b.b.x`).
      if (cur.length === 0) return true;
      const remaining = parts.slice(i).join(".");
      return cur.every((item) => fieldExists(item, remaining));
    }
    if (!(part in (cur as Record<string, unknown>))) return false;
    cur = (cur as Record<string, unknown>)[part];
  }
  return true;
}

const LIVE_DESCRIBE = LIVE_ENABLED ? describe : describe.skip;

LIVE_DESCRIBE("conformance live runner", () => {
  const suites = LIVE_ENABLED ? loadLiveTests() : [];
  let client: BasecampClient | null = null;

  beforeAll(() => {
    if (!LIVE_ENABLED) return;

    const missing: string[] = [];
    if (!TOKEN) missing.push("BASECAMP_TOKEN");
    if (!ACCOUNT_ID) missing.push("BASECAMP_ACCOUNT_ID");
    if (missing.length > 0) {
      throw new Error(
        `Live mode requires env vars: ${missing.join(", ")}. ` +
          `BASECAMP_HOST is origin-only (e.g. https://3.basecampapi.com); the runner appends /{accountId}.`,
      );
    }

    const allOperations = suites.flatMap((suite) => suite.tests.map((t) => t.operation));
    assertDispatchCoverage(allOperations);

    const baseUrl = HOST ? `${HOST}/${ACCOUNT_ID}` : undefined;
    client = createBasecampClient({
      accountId: ACCOUNT_ID!,
      accessToken: TOKEN!,
      baseUrl,
    });
  });

  if (!LIVE_ENABLED) {
    it.skip("BASECAMP_LIVE not set — live canary skipped", () => {});
    return;
  }

  for (const { filename, tests } of suites) {
    describe(`live/${filename}`, () => {
      for (const tc of tests) {
        it(tc.name, (testCtx) => serialized(async () => {
          const spec = LIVE_OPERATIONS[tc.operation];
          // Coverage is enforced in beforeAll, but this guards against races.
          if (!spec) {
            throw new Error(`No dispatch for operation ${tc.operation}`);
          }
          if (!client) {
            throw new Error("Live client not constructed");
          }

          const ctx: FixtureContext = { client, backend: BACKEND };

          // Pre-resolve fixture-IDs OUTSIDE the wire-capture window so
          // discovery traffic (e.g. ListProjects → first project) doesn't
          // bleed into the snapshot for the operation under test.
          const resolvedIds: Record<string, string> = {};
          for (const fixture of spec.fixtures) {
            const value = await resolveFixtureId(ctx, fixture);
            if (!value) {
              const reason = `Fixture ID for \${${fixture}} not available`;
              // Replay runners require a snapshot file per live fixture
              // entry; leave a skip marker so a fixture-level skip doesn't
              // read as a capture failure downstream.
              persistSkipMarker(tc.name, tc.operation, reason);
              testCtx.skip(reason);
              return;
            }
            resolvedIds[fixture] = value;
          }

          const capture = installWireCapture();
          let dispatchError: Error | undefined;

          try {
            await spec.call(ctx, resolvedIds);
          } catch (err) {
            dispatchError = err instanceof Error ? err : new Error(String(err));
          } finally {
            capture.restore();
          }

          const snapshot = capture.drain();
          persistSnapshot(tc.name, tc.operation, snapshot);

          if (dispatchError) {
            throw new Error(`SDK dispatch threw: ${dispatchError.message}`);
          }

          const failures: string[] = [];
          const assertions = tc.liveAssertions ?? [];
          // liveSchemaValidate defaults to enabled — ensure it runs even if absent.
          const hasExplicitSchema = assertions.some((a) => a.type === "liveSchemaValidate");
          const effective = hasExplicitSchema
            ? assertions
            : [...assertions, { type: "liveSchemaValidate" } as LiveAssertion];

          for (const a of effective) {
            if (a.enabled === false) continue;

            if (a.type === "liveCallSucceeds") {
              if (snapshot.pages_count === 0) {
                failures.push("liveCallSucceeds: no pages captured");
                continue;
              }
              const firstStatus = snapshot.pages[0].status;
              if (firstStatus < 200 || firstStatus >= 300) {
                failures.push(`liveCallSucceeds: first page returned HTTP ${firstStatus}`);
              }
            }

            if (a.type === "liveSchemaValidate") {
              const result = validatePages(tc.operation, snapshot.pages);
              recordExtras(tc.operation, result.extras);
              if (!result.ok) {
                for (const err of result.errors) failures.push(`liveSchemaValidate: ${err}`);
              }
            }

            if (a.type === "liveResponseFieldsRequired") {
              const fields = a.fields ?? [];
              for (let i = 0; i < snapshot.pages.length; i++) {
                const errors = checkRequiredFields(snapshot.pages[i], fields);
                for (const e of errors) failures.push(`liveResponseFieldsRequired (page ${i + 1}): ${e}`);
              }
            }

            if (a.type === "liveResponseFieldsExpected") {
              const fields = a.fields ?? [];
              for (let i = 0; i < snapshot.pages.length; i++) {
                const errors = checkRequiredFields(snapshot.pages[i], fields);
                for (const e of errors) {
                  // eslint-disable-next-line no-console
                  console.warn(`[live-canary] ${tc.name}: liveResponseFieldsExpected (page ${i + 1}) ${e}`);
                }
              }
            }
          }

          if (failures.length > 0) {
            throw new Error(failures.join("\n"));
          }
        }), LIVE_TEST_TIMEOUT_MS);
      }
    });
  }
});

function validatePages(operation: string, pages: WirePage[]): ValidationResult {
  if (pages.length === 0) {
    return { ok: false, errors: ["no pages to validate"], extras: [] };
  }
  const errors: string[] = [];
  const extras = new Set<string>();
  let allOk = true;
  for (let i = 0; i < pages.length; i++) {
    const result = validateResponse(operation, pages[i].body);
    if (!result.ok) {
      allOk = false;
      for (const e of result.errors) errors.push(`page ${i + 1}: ${e}`);
    }
    for (const e of result.extras) extras.add(e);
  }
  return { ok: allOk, errors, extras: [...extras] };
}

// After-all summary: emit extras observed so absorption planning has signal.
if (LIVE_ENABLED) {
  // Vitest hooks at module scope: this fires after the file finishes.
  process.on("beforeExit", () => {
    if (summary.extrasObserved.size === 0) return;
    // eslint-disable-next-line no-console
    console.log("\n[live-canary] Extras observed (raw wire fields not in OpenAPI schema):");
    for (const [op, fields] of summary.extrasObserved) {
      // eslint-disable-next-line no-console
      console.log(`  ${op}: ${[...fields].sort().join(", ")}`);
    }
  });
}

// Suppress unused-import warnings for type-only imports under noUnusedLocals.
export const _types: typeof expect = expect;
