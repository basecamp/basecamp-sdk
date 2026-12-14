/**
 * Security utilities for the Basecamp SDK.
 *
 * Provides helpers for safely logging HTTP requests without exposing
 * sensitive information like tokens and cookies.
 */

import { isSameOrigin } from "./pagination-utils.js";
import { BasecampError, truncateErrorMessage } from "./errors.js";

/**
 * Headers that contain sensitive values and should be redacted.
 */
const SENSITIVE_HEADERS = [
  "authorization",
  "cookie",
  "set-cookie",
  "x-csrf-token",
];

/**
 * Returns a copy of the headers with sensitive values replaced by "[REDACTED]".
 *
 * This is useful for safely logging HTTP requests and responses without
 * exposing tokens, cookies, or other credentials.
 *
 * Redacted headers:
 * - Authorization
 * - Cookie
 * - Set-Cookie
 * - X-CSRF-Token
 *
 * @example
 * ```ts
 * const safeHeaders = redactHeaders(response.headers);
 * console.log("Response headers:", safeHeaders);
 * // { "content-type": "application/json", "authorization": "[REDACTED]" }
 * ```
 */
export function redactHeaders(headers: Headers): Record<string, string> {
  const result: Record<string, string> = {};

  headers.forEach((value, key) => {
    const lowerKey = key.toLowerCase();
    if (SENSITIVE_HEADERS.includes(lowerKey)) {
      result[key] = "[REDACTED]";
    } else {
      result[key] = value;
    }
  });

  return result;
}

/**
 * Returns a copy of the header record with sensitive values replaced by "[REDACTED]".
 *
 * Similar to redactHeaders, but works with plain objects instead of Headers instances.
 *
 * @example
 * ```ts
 * const headers = { Authorization: "Bearer token", "Content-Type": "application/json" };
 * const safe = redactHeadersRecord(headers);
 * // { Authorization: "[REDACTED]", "Content-Type": "application/json" }
 * ```
 */
export function redactHeadersRecord(
  headers: Record<string, string>
): Record<string, string> {
  const result: Record<string, string> = {};

  for (const [key, value] of Object.entries(headers)) {
    const lowerKey = key.toLowerCase();
    if (SENSITIVE_HEADERS.includes(lowerKey)) {
      result[key] = "[REDACTED]";
    } else {
      result[key] = value;
    }
  }

  return result;
}

/**
 * Checks if a hostname represents localhost for development/testing purposes.
 *
 * Matches:
 * - "localhost" exactly
 * - Any subdomain of localhost (e.g., "api.localhost", "dev.api.localhost")
 * - IPv4 loopback "127.0.0.1"
 * - IPv6 loopback "::1"
 * - The .localhost TLD (RFC 6761) - any hostname ending in ".localhost"
 *
 * This is used to allow HTTP (non-HTTPS) connections during local development
 * while enforcing HTTPS for all production traffic.
 *
 * @param hostname - The hostname to check (without port)
 * @returns true if the hostname represents localhost
 *
 * @example
 * ```ts
 * isLocalhost("localhost");           // true
 * isLocalhost("api.localhost");       // true
 * isLocalhost("myapp.localhost");     // true
 * isLocalhost("127.0.0.1");           // true
 * isLocalhost("::1");                 // true
 * isLocalhost("[::1]");               // true (bracketed IPv6 from URL.hostname)
 * isLocalhost("example.com");         // false
 * isLocalhost("localhost.example.com"); // false
 * ```
 */
export function isLocalhost(hostname: string): boolean {
  // URL.hostname returns IPv6 literals bracketed (e.g. "[::1]"); strip the
  // brackets so the loopback comparison matches.
  const normalized = hostname.toLowerCase().replace(/^\[(.*)\]$/, "$1");
  return (
    normalized === "localhost" ||
    normalized === "127.0.0.1" ||
    normalized === "::1" ||
    normalized.endsWith(".localhost")
  );
}

/**
 * Returns true when `target` shares an origin with `base`, or when `target`
 * is a localhost URL (dev/test carve-out, consistent with the base-URL HTTPS
 * check in createBasecampClient).
 */
export function isSameOriginAllowingLocalhost(target: string, base: string): boolean {
  try {
    if (isSameOrigin(target, base)) return true;
    // The localhost carve-out is limited to HTTP(S) so credentials fail closed
    // on any other scheme.
    const parsed = new URL(target);
    return (
      (parsed.protocol === "https:" || parsed.protocol === "http:") &&
      isLocalhost(parsed.hostname)
    );
  } catch {
    return false;
  }
}

/**
 * Throws a BasecampError unless `target` is same-origin with the configured
 * base URL (localhost carve-out). This keeps the bearer token from being
 * attached to a foreign host on the initial, caller-influenced request —
 * mirroring the same-origin guard already applied to pagination Link headers
 * and cross-origin redirects.
 */
export function requireSameOrigin(target: string, base: string): void {
  if (!isSameOriginAllowingLocalhost(target, base)) {
    throw new BasecampError(
      "validation",
      `Refusing to send credentials to a different origin than the configured base URL: ${truncateErrorMessage(target)}`
    );
  }
}

/**
 * Validates that an endpoint URL is secure: HTTPS everywhere, with plain HTTP
 * permitted only for localhost (RFC 6761) during local development. Any other
 * scheme is rejected. Used to validate caller-supplied authorization endpoint
 * overrides before the bearer token is attached.
 */
export function requireSecureEndpoint(url: string, label: string): void {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    throw new BasecampError("validation", `Invalid ${label}: ${truncateErrorMessage(url)}`);
  }
  const isLocalhostHttp = parsed.protocol === "http:" && isLocalhost(parsed.hostname);
  if (parsed.protocol !== "https:" && !isLocalhostHttp) {
    throw new BasecampError("validation", `${label} must use HTTPS: ${truncateErrorMessage(url)}`);
  }
}

/**
 * The validated, normalized form of a `developmentHttpHosts` option: each
 * entry lowercased, as `URL.hostname` (the parser fetch dials with) spells it.
 */
export type DevelopmentHttpHosts = ReadonlySet<string>;

const NO_DEVELOPMENT_HOSTS: DevelopmentHttpHosts = new Set();

/**
 * A configuration entry a check refused: the entry as given (`String(entry)`
 * for a value that is not a string) and a human-readable reason, e.g.
 * `carries a port; any port is allowed for a listed host`. Plain data, so two
 * refusals are equal when their fields are (`toEqual`); `String(refusal)`
 * reads `"<entry>": <reason>`.
 */
export interface ConfigRefusal {
  readonly entry: string;
  readonly reason: string;
}

/** A frozen refusal whose `toString` (non-enumerable, so equality is the two fields) reads `"<entry>": <reason>`. */
export function configRefusal(entry: unknown, reason: string): ConfigRefusal {
  let text: string;
  try {
    text = String(entry);
  } catch {
    // Formatting must not throw (a revoked proxy throws on both String and
    // Object.prototype.toString); typeof never does.
    try {
      text = Object.prototype.toString.call(entry);
    } catch {
      text = `[${typeof entry}]`;
    }
  }
  const refusal = { entry: text, reason };
  Object.defineProperty(refusal, "toString", {
    value: () => `${JSON.stringify(text)}: ${reason}`,
    enumerable: false,
  });
  return Object.freeze(refusal);
}

/** Why a host fails the bare-host rule, judged on the lowercased entry; null when it passes. */
function developmentHostReason(host: string): string | null {
  // Checked before parsing: the URL parser would read these as a port,
  // userinfo, path, query or fragment, or (a "*") accept it as a host.
  if (host === "") return "is empty";
  if (/\s/.test(host)) return "contains whitespace";
  if (/^[a-z][a-z0-9+.-]*:\/\//.test(host)) return "carries a scheme; give the bare host";
  if (host.includes("@")) return "carries userinfo";
  if (host.includes("*")) return "carries a wildcard; a listed host matches exactly and admits no subdomains";
  if (/[[\]]/.test(host)) return "is a bracketed address literal; give a host name or an IPv4 address";
  if (/[/\\]/.test(host)) return "carries a path";
  if (host.includes("?")) return "carries a query";
  if (host.includes("#")) return "carries a fragment";
  if (/:.*:/.test(host)) return "is an IPv6 address; give a host name or an IPv4 address";
  if (host.includes(":")) return "carries a port; any port is allowed for a listed host";
  let parsed: URL;
  try {
    parsed = new URL(`http://${host}/`);
  } catch {
    return "is not a valid host name";
  }
  return parsed.hostname === host
    ? null
    : `is not a bare host as the URL parser spells it (${JSON.stringify(parsed.hostname)}); give it in that form`;
}

/**
 * SPEC.md section 9 "Development Hosts": checks one `developmentHttpHosts`
 * entry, returning why it is refused, or null when it is accepted. The entry
 * must be a string holding a bare host, compared lowercased: no scheme, port,
 * path, query, fragment, userinfo or wildcard, not empty, and spelled as the
 * URL parser spells the host (so no non-ASCII or shortened IPv4 form). IPv4
 * literals are accepted.
 *
 * `createBasecampClient` and `defaultExecutor` apply exactly this check to
 * every entry and refuse the option with `usage` when it returns a refusal,
 * so an app building the list at run time can filter its candidates with it
 * and cannot drift from the SDK.
 */
export function developmentHttpHostRefusal(entry: unknown): ConfigRefusal | null {
  if (typeof entry !== "string") return configRefusal(entry, "is not a string");
  const reason = developmentHostReason(entry.toLowerCase());
  return reason === null ? null : configRefusal(entry, reason);
}

/**
 * Validates a `developmentHttpHosts` option and returns its normalized set.
 * Each entry must pass {@link developmentHttpHostRefusal}; a malformed entry
 * is refused with `usage`, never ignored.
 */
export function normalizeDevelopmentHttpHosts(hosts: unknown): DevelopmentHttpHosts {
  if (hosts === undefined) return NO_DEVELOPMENT_HOSTS;
  if (!Array.isArray(hosts)) {
    throw new BasecampError("usage", "'developmentHttpHosts' must be an array of host names");
  }
  const normalized = new Set<string>();
  for (const entry of hosts as unknown[]) {
    const refusal = developmentHttpHostRefusal(entry);
    if (refusal !== null) {
      throw new BasecampError(
        "usage",
        typeof entry !== "string"
          ? "'developmentHttpHosts' entries must be strings"
          : `Invalid development HTTP host ${JSON.stringify(entry)}: give a bare host name, with no scheme, port, path or wildcard (it ${refusal.reason})`,
      );
    }
    normalized.add((entry as string).toLowerCase());
  }
  return normalized;
}

/**
 * The development hosts a list amounts to once filtered: the entries
 * {@link developmentHttpHostRefusal} accepts, lowercased. Anything else
 * (including a value that is not an array) contributes none.
 */
export function acceptedDevelopmentHttpHosts(hosts: readonly unknown[] | undefined): DevelopmentHttpHosts {
  if (!Array.isArray(hosts)) return NO_DEVELOPMENT_HOSTS;
  const accepted = new Set<string>();
  for (const entry of hosts as unknown[]) {
    if (developmentHttpHostRefusal(entry) === null) accepted.add((entry as string).toLowerCase());
  }
  return accepted;
}

/**
 * The one cleartext predicate: true iff `url` is http(s) and its host is
 * localhost-class or exactly (case-insensitively) a listed development host.
 * This waives the HTTPS requirement only; it never waives an origin check.
 */
export function permitsCleartext(url: URL, developmentHosts: DevelopmentHttpHosts = NO_DEVELOPMENT_HOSTS): boolean {
  return (
    (url.protocol === "http:" || url.protocol === "https:") &&
    (isLocalhost(url.hostname) || developmentHosts.has(url.hostname.toLowerCase()))
  );
}

/**
 * Refuses a base URL a client may not send credentials to: unparseable, or
 * not HTTPS off localhost (a dev or test server) or a listed development
 * host. Usage, at construction.
 */
export function assertCredentialBaseUrl(baseUrl: string, developmentHosts?: DevelopmentHttpHosts): void {
  let parsed: URL;
  try {
    parsed = new URL(baseUrl);
  } catch {
    throw new BasecampError("usage", `Invalid base URL: ${baseUrl}`);
  }
  // Localhost keeps its long-standing waiver as it was (any scheme); a listed
  // development host gets only the http(s) one permitsCleartext grants.
  if (parsed.protocol !== "https:" && !isLocalhost(parsed.hostname) && !permitsCleartext(parsed, developmentHosts)) {
    throw new BasecampError("usage", `Base URL must use HTTPS: ${baseUrl}`);
  }
}

/** Largest delay a signed 32-bit timer (and so AbortSignal.timeout) carries. */
const MAX_TIMEOUT_MS = 2_147_483_647;

/**
 * Refuses a requestTimeoutMs AbortSignal.timeout cannot carry. Outside a
 * non-negative 32-bit integer Node either throws a bare RangeError per
 * request or silently clamps to 1ms (2^31 .. 2^32-1), aborting every request
 * almost at once; both surface far from the misconfiguration, so it fails at
 * construction instead.
 */
export function assertRequestTimeoutMs(requestTimeoutMs: number): void {
  if (!Number.isInteger(requestTimeoutMs) || requestTimeoutMs < 0 || requestTimeoutMs > MAX_TIMEOUT_MS) {
    throw new BasecampError(
      "usage",
      `'requestTimeoutMs' must be an integer between 0 and ${MAX_TIMEOUT_MS}, got ${requestTimeoutMs}`,
    );
  }
}
