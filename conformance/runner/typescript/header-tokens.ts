/**
 * The tokens a fixture header value may carry, `{{httpdate+Ns}}` and
 * `{{foreignOrigin}}` (SPEC §19, conformance/schema.json), kept apart from the
 * runner so they are unit-testable against a frozen instant
 * (header-tokens.test.ts).
 */

const FOREIGN_ORIGIN_TOKEN = "{{foreignOrigin}}";

const HEADER_TOKEN = /^\{\{(.*)\}\}$/;
const HTTPDATE_TOKEN = /^httpdate\+(\d{1,9})s$/;
const ANY_TOKEN = /\{\{\S*/;

/**
 * Resolves `{{httpdate+Ns}}` at the moment the response is served to the
 * IMF-fixdate of floor(now) + N + 1 seconds: the first whole second strictly
 * more than N seconds after the second the response is served in. A compliant
 * SPEC §6 parser sees a remainder in (N − latency, N + 1] and, rounding up,
 * computes at least N whole seconds, so the fixture pairs it with a
 * `delayBetweenRequests` floor of N × 1000 ms. It exists because a static
 * fixture has no clock: a literal past date pins only the fall-through, and a
 * far-future one is differently behaved per host.
 *
 * N is one to nine digits, so the arithmetic is exact everywhere and every
 * runner's date formatter stays in range; a longer N is an unrecognised token.
 *
 * An unrecognised `{{…}}` throws rather than passing through: a typo'd token
 * served verbatim would be an unparseable header, which the SDK answers with
 * its ordinary backoff — the exact outcome the case exists to distinguish
 * from. Every other value passes through untouched.
 *
 * `{{foreignOrigin}}` may sit anywhere in a value (a Link target or a
 * Location) and is replaced by the runner's second mock origin before
 * anything else. Any other `{{`, closed or not, left anywhere in the value throws too, not
 * only a whole one: a typo'd `<{{foreignOrign}}/projects.json?page=3>` served
 * literally resolves as a same-origin path, and a case counting foreign
 * requests then passes having never named the foreign origin.
 */
export function resolveHeaderValue(value: string, nowMs: number, foreignOrigin: string): string {
  value = value.split(FOREIGN_ORIGIN_TOKEN).join(foreignOrigin);
  const token = HEADER_TOKEN.exec(value);
  if (token === null) {
    const stray = ANY_TOKEN.exec(value);
    if (stray !== null) {
      throw new Error(
        `unrecognised header token ${JSON.stringify(stray[0])} in ${JSON.stringify(value)}: only a whole-value {{httpdate+Ns}} and {{foreignOrigin}} anywhere are defined (conformance/schema.json)`,
      );
    }
    return value;
  }
  const inner = HTTPDATE_TOKEN.exec(token[1]!);
  if (inner === null) {
    throw new Error(
      `unrecognised header token ${JSON.stringify(value)}: only {{httpdate+Ns}} and {{foreignOrigin}} are defined (conformance/schema.json)`,
    );
  }
  const seconds = Math.floor(nowMs / 1000) + Number(inner[1]) + 1;
  // Date#toUTCString is specified as the IMF-fixdate shape (ECMA-262 §21.4.4.43).
  return new Date(seconds * 1000).toUTCString();
}
