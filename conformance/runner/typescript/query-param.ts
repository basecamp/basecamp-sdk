/**
 * The `requestQueryParam` assertion contract, kept apart from the runner so
 * its failing branches are unit-testable (query-param.test.ts): every committed
 * fixture passes, so none of them reaches a failure.
 */

/**
 * Validates one assertion against a request's query, returning `undefined`
 * when it holds and a failure message otherwise. A string `expected` compares
 * the parameter's first value, an array compares every value in order, and a
 * parameter the request did not carry fails (`get` would answer null, and a
 * present-but-empty one "", so presence is decided on `getAll`).
 */
export function checkQueryParam(query: URLSearchParams, name: string, expected: unknown): string | undefined {
  const actual = query.getAll(name);
  if (actual.length === 0) {
    return `Expected query parameter ${JSON.stringify(name)}, but the request did not carry it`;
  }
  if (Array.isArray(expected)) {
    const want = expected.map(String);
    const same = want.length === actual.length && want.every((v, i) => v === actual[i]);
    return same
      ? undefined
      : `Expected query parameter ${JSON.stringify(name)} = ${JSON.stringify(want)}, got ${JSON.stringify(actual)}`;
  }
  const want = String(expected);
  return actual[0] === want
    ? undefined
    : `Expected query parameter ${JSON.stringify(name)} = ${JSON.stringify(want)}, got ${JSON.stringify(actual[0])}`;
}
