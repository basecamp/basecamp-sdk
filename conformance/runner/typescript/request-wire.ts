/**
 * The two raw per-request assertions (SPEC §19): `requestBodyRaw` compares a
 * captured request's body bytes, and `requestHeaderValue` one request header's
 * value. Pure, so their verdicts are unit-tested apart from the runner.
 */

const CANONICAL_BASE64 = /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/;

/**
 * Decodes standard, padded base64, refusing anything else. Node's decoder
 * skips characters outside the alphabet ("!!!" decodes to zero bytes), so a
 * malformed fixture value would otherwise pass against an empty body; the
 * round trip also refuses non-zero padding bits ("AR==").
 */
function decodeBase64Strict(expected: string): Uint8Array {
  const bytes = Buffer.from(expected, "base64");
  if (!CANONICAL_BASE64.test(expected) || bytes.toString("base64") !== expected) {
    throw new Error(`requestBodyRaw: expected ${JSON.stringify(expected)} is not canonical base64`);
  }
  return Uint8Array.from(bytes);
}

/** A fixture's `expected`, which these assertions take only as a string. */
function expectedString(type: string, expected: unknown): string {
  if (typeof expected !== "string") {
    throw new Error(`${type}: expected must be a string, got ${JSON.stringify(expected)}`);
  }
  return expected;
}

/** The bytes `expected` names under `encoding` (`utf8` by default, or `base64`). */
export function expectedRawBytes(expected: string, encoding: string | undefined): Uint8Array {
  switch (encoding ?? "utf8") {
    case "utf8":
      return new TextEncoder().encode(expected);
    case "base64":
      return decodeBase64Strict(expected);
    default:
      throw new Error(`requestBodyRaw: unknown encoding "${encoding}" (utf8 or base64)`);
  }
}

/**
 * Why a body's bytes fail a `requestBodyRaw` assertion, or undefined when they
 * pass. A request that sent no body compares as zero bytes.
 */
export function requestBodyRawFailure(
  actual: Uint8Array | undefined,
  expected: unknown,
  encoding: string | undefined,
): string | undefined {
  const want = expectedRawBytes(expectedString("requestBodyRaw", expected), encoding);
  const got = actual ?? new Uint8Array();
  if (got.length === want.length && got.every((byte, i) => byte === want[i])) return undefined;
  return `expected raw request body ${describe(want)}, got ${describe(got)}`;
}

function describe(bytes: Uint8Array): string {
  return `${bytes.length} bytes (utf8 ${JSON.stringify(new TextDecoder().decode(bytes))}, base64 ${Buffer.from(bytes).toString("base64")})`;
}

/**
 * Why a request's headers fail a `requestHeaderValue` assertion, or undefined
 * when they pass. `headers` is keyed by lowercased name, as fetch's `Headers`
 * iterates them; the name is matched case-insensitively. Fetch joins a
 * repeated header into one comma-separated value, which is compared whole: the
 * schema keeps commas out of `expected`, so a repeated header fails here as it
 * does in the runners that count values (SPEC §19).
 */
export function requestHeaderValueFailure(
  headers: Record<string, string>,
  name: string,
  expectedValue: unknown,
): string | undefined {
  const expected = expectedString("requestHeaderValue", expectedValue);
  const actual = headers[name.toLowerCase()];
  if (actual === undefined) return `expected request header ${name}: ${JSON.stringify(expected)}, but it was missing`;
  if (actual === expected) return undefined;
  return `expected request header ${name}: ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`;
}

/**
 * Why two requests' headers fail a `requestHeaderSame` assertion, or undefined
 * when they pass: the header must be on both exactly once, and `expected` (a
 * boolean) says whether the two values are equal. Headers are keyed by
 * lowercased name, as in {@link requestHeaderValueFailure}. fetch's `Headers`
 * joins a repeated header into one value with ", ", so a value holding a
 * comma is refused as a repeat: the minted keys this pins hold none.
 */
export function requestHeaderSameFailure(
  headers: Record<string, string>,
  otherHeaders: Record<string, string>,
  name: string,
  expectedValue: unknown,
): string | undefined {
  if (typeof expectedValue !== "boolean") {
    throw new Error(`requestHeaderSame needs a boolean expected, got ${JSON.stringify(expectedValue)}`);
  }
  const key = name.toLowerCase();
  const value = headers[key];
  const other = otherHeaders[key];
  if (value === undefined) return `expected request header ${name} on the first request, but it was missing`;
  if (other === undefined) return `expected request header ${name} on the other request, but it was missing`;
  if (value.includes(",")) return `expected request header ${name} once on the first request, but it was repeated: ${JSON.stringify(value)}`;
  if (other.includes(",")) return `expected request header ${name} once on the other request, but it was repeated: ${JSON.stringify(other)}`;
  if ((value === other) === expectedValue) return undefined;
  return expectedValue
    ? `expected request header ${name} to be the same on both requests, got ${JSON.stringify(value)} and ${JSON.stringify(other)}`
    : `expected request header ${name} to differ between the requests, but both were ${JSON.stringify(value)}`;
}
