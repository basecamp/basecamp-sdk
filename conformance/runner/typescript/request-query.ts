/**
 * The `requestQueryAbsent` and `foreignRequestCount` assertions (SPEC §19,
 * conformance/schema.json), kept apart from the runner so their pass and fail
 * branches are unit-testable (request-query.test.ts).
 */

/**
 * requestQueryAbsent: the request at `index` (0-based; negative counts from
 * the end) carries no query parameter named `name`. A parameter present with
 * an empty value (`page=`) is present. An index past the recorded requests
 * fails rather than passing vacuously. Returns undefined when it holds and a
 * failure message otherwise.
 */
export function checkRequestQueryAbsent(
  queries: URLSearchParams[],
  name: string,
  index: number,
): string | undefined {
  const i = index < 0 ? index + queries.length : index;
  if (i < 0 || i >= queries.length) {
    return `Expected query parameter ${JSON.stringify(name)} absent on request index ${index}, but only ${queries.length} requests were recorded`;
  }
  const query = queries[i]!;
  if (query.has(name)) {
    return `Expected query parameter ${JSON.stringify(name)} absent on request index ${index}, got ${JSON.stringify(query.getAll(name))}`;
  }
  return undefined;
}

/**
 * foreignRequestCount: the runner's second mock origin received exactly
 * `expected` requests or, with no `expected`, at most `max`. A non-integer
 * expected (or max, when it is the bound) fails rather than being coerced.
 */
export function checkForeignRequestCount(
  count: number,
  expected: unknown,
  max: unknown,
): string | undefined {
  if (expected !== undefined) {
    if (typeof expected !== "number" || !Number.isInteger(expected)) {
      return `foreignRequestCount expected must be an integer, got ${JSON.stringify(expected)}`;
    }
    return count === expected
      ? undefined
      : `Expected ${expected} requests to the foreign origin, got ${count}`;
  }
  if (typeof max !== "number" || !Number.isInteger(max)) {
    return `foreignRequestCount needs an integer expected or max, got max ${JSON.stringify(max)}`;
  }
  return count > max
    ? `Expected at most ${max} requests to the foreign origin, got ${count}`
    : undefined;
}

/**
 * foreignRequestHeaderAbsent: no request the runner's second mock origin
 * received carried the header `name` (compared case-insensitively), whatever
 * its value, an empty one included. It holds with no foreign request at all,
 * so a case pairs it with foreignRequestCount to say whether a hop is expected.
 */
export function checkForeignRequestHeaderAbsent(
  foreignHeaders: ReadonlyArray<Readonly<Record<string, string>>>,
  name: string,
): string | undefined {
  const wanted = name.toLowerCase();
  const index = foreignHeaders.findIndex((headers) =>
    Object.keys(headers).some((key) => key.toLowerCase() === wanted));
  return index < 0
    ? undefined
    : `Expected no request to the foreign origin to carry ${name}, but foreign request ${index} did`;
}
