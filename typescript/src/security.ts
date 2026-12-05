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
 * Refuses a base URL a client may not send credentials to: unparseable, or
 * not HTTPS off localhost (a dev or test server). Usage, at construction.
 */
export function assertCredentialBaseUrl(baseUrl: string): void {
  let parsed: URL;
  try {
    parsed = new URL(baseUrl);
  } catch {
    throw new BasecampError("usage", `Invalid base URL: ${baseUrl}`);
  }
  if (parsed.protocol !== "https:" && !isLocalhost(parsed.hostname)) {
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
