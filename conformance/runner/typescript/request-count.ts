/**
 * The `requestCount` assertion contract, kept apart from the runner so its
 * bounds branches are unit-testable (request-count.test.ts).
 */

/**
 * Validates one assertion, returning `undefined` when it holds and a failure
 * message otherwise.
 *
 * EXACT, always — including the auto-paginating fixtures. The runner used to
 * relax this to a lower bound whenever any mock response carried
 * `Link: rel="next"`, on the theory that an auto-paginating SDK would
 * legitimately make more requests than the fixture named. That is backwards for
 * the fixtures the relaxation covered: in conformance/tests/pagination.json,
 * "Pagination stops at maxPages safety cap" and "maxItems caps results across
 * pages" each queue THREE pages and expect TWO requests, because stopping early
 * is the behavior under test. `>=` passes an SDK that ignored the cap and
 * walked every page. "Auto-pagination follows Link headers across multiple
 * pages" is the exposed case: its only assertions are requestCount and noError,
 * so an over-fetch has nothing else to catch it — the other two happen to carry
 * a `responseMeta` truncated assertion that fires instead, coverage by luck.
 *
 * The one fixture where the count genuinely does not apply to an
 * auto-paginating SDK — "List operation returns first page with Link header",
 * which asserts a single request — carries the `link-header` tag, and
 * `requestCountApplies` returns false for it. Nothing that still reaches this
 * function needs the relaxation.
 *
 * Swift took this in #558; #573 is the same fix for the other five runners.
 */
export function checkRequestCount(actual: number, expected: number): string | undefined {
  return actual === expected ? undefined : `Expected ${expected} requests, got ${actual}`;
}

/**
 * Marks a fixture whose requestCount counts first-page requests only, which an
 * auto-paginating SDK cannot satisfy.
 */
export const LINK_HEADER_TAG = "link-header";

/**
 * Whether a fixture's `requestCount` assertion is meaningful for this SDK.
 *
 * SCOPE: this suppresses ONE ASSERTION, not the whole test case. An earlier
 * revision skipped the entire `link-header` case in every runner, which took
 * its `statusCode: 200` and `noError` assertions down with the inapplicable
 * `requestCount` — Kotlin and Swift had always skipped the case wholesale, so
 * once Go, Python, Ruby and TypeScript joined them the fixture was executed by
 * nothing at all while still sitting in conformance/tests/pagination.json,
 * passing conformance-fixtures-check and check-fixture-coverage. That is the
 * #572 shape ("present, run by nothing") one layer down. Only the count is
 * inapplicable; the status code and the absence of an error are not, and they
 * are the assertions that catch an auto-paginating SDK that walked the Link
 * header into an error.
 */
export function requestCountApplies(tags: string[] | undefined): boolean {
  const all = tags ?? [];
  return all.includes(PAGE_READ_TAG) || !all.includes(LINK_HEADER_TAG);
}

/**
 * Marks a single-page-read fixture (SPEC section 8, "Single-Page Reads"). A page
 * sibling never follows Link, so its requestCount applies even when the case
 * also carries `link-header`: the count is the point of those cases, and
 * suppressing it would let a page read that walked the Link pass.
 */
export const PAGE_READ_TAG = "page-read";

/**
 * Validates one `urlOrigin` assertion, returning undefined when it holds and a
 * failure message otherwise.
 *
 * "rejected" always means the foreign link was not followed: one request.
 * For a walk that is the whole contract. A page read (SPEC §8 "Single-Page
 * Reads", step 5) owes more: it must RAISE when the next link is off the
 * request's origin, since the continuation it would otherwise return is the
 * foreign URL itself. One request alone cannot tell that sibling from a correct
 * one, so a page-read case also requires that the operation raised (any error;
 * the fixture does not pin which).
 */
export function checkUrlOrigin(
  tags: string[] | undefined,
  expected: string,
  requestCount: number,
  raised: boolean,
): string | undefined {
  if (expected !== "rejected") return undefined;
  if (requestCount !== 1) {
    return `Expected cross-origin URL rejection (1 request), but ${requestCount} requests were made`;
  }
  if ((tags ?? []).includes(PAGE_READ_TAG) && !raised) {
    return "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error";
  }
  return undefined;
}
