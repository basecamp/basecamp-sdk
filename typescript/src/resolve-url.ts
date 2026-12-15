/**
 * URL resolution (SPEC section 25).
 *
 * `client.resolveUrl` answers one question about a Basecamp URL from outside
 * the program (a tapped deep link, a push notification's target, an
 * `app_url`): which modeled read does it address? It is offline and never
 * guesses. The paths it knows come from the generated route table
 * (`generated/resource-routes.ts`, emitted from the spec's
 * `@basecampResourceRoute` traits); this file is only the matching algorithm.
 * It sends nothing, reads nothing and calls no hook.
 */

import { BasecampError } from "./errors.js";
import {
  RESOURCE_ORIGIN_FAMILIES,
  RESOURCE_ROUTES,
  type ResourceKind,
  type ResourceOperations,
  type ResourceParams,
  type ResourceRoute,
} from "./generated/resource-routes.js";
import {
  acceptedDevelopmentHttpHosts,
  configRefusal,
  isLocalhost,
  type ConfigRefusal,
  type DevelopmentHttpHosts,
} from "./security.js";

export type { ResourceKind, ResourceOperations, ResourceParams } from "./generated/resource-routes.js";

/**
 * A modeled read and the ids it takes, discriminated on `kind`: narrow on it and
 * `params` is typed for that kind's generated method. It is the address the URL
 * spells, not a promise that the record exists; the read finds out.
 */
export type ResourceRef = {
  [K in ResourceKind]: {
    readonly kind: K;
    /** The generated operation id, e.g. `"GetTodo"`. */
    readonly operation: ResourceOperations[K];
    /** The project the URL is scoped by (`{bucketId}`); absent when it names none. A Project's own id is its `projectId` param. */
    readonly bucketId?: number;
    /** The operation's path labels other than accountId, in its order, named as it names them. */
    readonly params: ResourceParams[K];
    /**
     * The recording the page was opened scrolled to (`#__recording_<id>`): an
     * unverified focus id of unknown kind, which `recordings.get` reads.
     * Absent when the URL has none.
     */
    readonly anchor?: number;
    /**
     * True when the URL carried a non-empty query and the read is one a query
     * may filter or page (an account page or a listing): the result names the
     * read unfiltered, so a caller that cannot apply the query itself should
     * open the URL instead (SPEC.md §25 "Unapplied queries"). Absent
     * otherwise. The query itself is never copied into the result.
     */
    readonly hasUnappliedQuery?: true;
  };
}[ResourceKind];

/**
 * What a URL turned out to be. Every outcome is a value; only a malformed
 * `origins` option throws.
 *
 * `accountId` is the account the path names as bc3 writes it in a path: its
 * decimal id, zero-padded to seven digits.
 */
export type ResolvedUrl =
  /** The URL addresses a modeled read. */
  | { readonly outcome: "resource"; readonly accountId: string; readonly resource: ResourceRef }
  /** An address in another account: hand it to that account's client. */
  | { readonly outcome: "other_account"; readonly accountId: string }
  /** This client's Basecamp, but no modeled read; `accountId` is set when the path named this client's account. */
  | { readonly outcome: "unrecognized"; readonly accountId?: string }
  /** Not one of this client's Basecamp origins. */
  | { readonly outcome: "foreign"; readonly accountId?: undefined }
  /** Not a URL the resolver will read. */
  | { readonly outcome: "invalid"; readonly accountId?: undefined };

/** Options for one `resolveUrl` call. */
export interface ResolveUrlOptions {
  /**
   * Origins whose URLs count as this client's Basecamp for this call, beyond
   * the base URL's origin family and the client's `webOrigins`. Each must be a
   * scheme and an authority with no path (a lone trailing `/` is allowed),
   * and use https unless its host may use plain http under the client's
   * configuration (localhost, or a `developmentHttpHosts` entry). A malformed
   * one throws `BasecampError` with code `usage`.
   */
  origins?: readonly string[];
}

/** What the resolver reads from the client's configuration. */
export interface ResolverContext {
  /** The configured base URL; only its origin is read. */
  baseUrl: string;
  /** The client's account id, compared as a decimal value. */
  accountId: string;
  developmentHosts: DevelopmentHttpHosts;
  /** The client's `webOrigins` option as origin keys (`normalizeWebOrigins`). */
  webOrigins?: ReadonlySet<string>;
}

/** 2^53 - 1, the largest id every SDK's generated reads take without rounding (SPEC section 25 "Result"). */
const MAX_RESOLVED_ID = Number.MAX_SAFE_INTEGER;

const FROZEN_UNRECOGNIZED: ResolvedUrl = Object.freeze({ outcome: "unrecognized" });
const FROZEN_FOREIGN: ResolvedUrl = Object.freeze({ outcome: "foreign" });
const FROZEN_INVALID: ResolvedUrl = Object.freeze({ outcome: "invalid" });

/** SPEC section 25 resolveUrl: acceptedOrigins, then steps 1 to 8. */
export function resolveUrl(context: ResolverContext, url: string, options?: ResolveUrlOptions): ResolvedUrl {
  const accepted = acceptedOrigins(context.baseUrl, context.webOrigins);
  const extra: unknown = options?.origins;
  if (extra !== undefined) {
    if (!Array.isArray(extra)) {
      throw new BasecampError("usage", "resolver 'origins' must be an array of origins");
    }
    for (const raw of extra as unknown[]) {
      accepted.add(exactOrigin(raw, context.developmentHosts, "resolver origin refused"));
    }
  }
  if (typeof url !== "string") return FROZEN_INVALID;
  return resolveRaw(url, accepted, context.accountId);
}

/**
 * SPEC section 25 acceptedOrigins, as origin keys: the base URL's origin, its
 * family, and the client's web origins. Section 24's links are checked
 * against the same set.
 */
export function acceptedOrigins(baseUrl: string, webOrigins?: ReadonlySet<string>): Set<string> {
  const accepted = new Set<string>(webOrigins);
  // The base URL's origin is read from its text, not through `new URL`, whose
  // host normalization (`127.1` to `127.0.0.1`) no URL being resolved gets.
  // Its path (TypeScript's carries the account) is ignored.
  const origin = baseOrigin(baseUrl);
  if (origin !== null) {
    accepted.add(origin);
    for (const family of RESOURCE_ORIGIN_FAMILIES) {
      const members = family.map(memberKey);
      if (members.includes(origin)) members.forEach((m) => accepted.add(m));
    }
  }
  return accepted;
}

/** Validates a `webOrigins` option: its origin keys, or a usage error on a malformed entry. */
export function normalizeWebOrigins(origins: unknown, developmentHosts: DevelopmentHttpHosts): ReadonlySet<string> {
  if (origins === undefined) return new Set();
  if (!Array.isArray(origins)) {
    throw new BasecampError("usage", "'webOrigins' must be an array of origins");
  }
  return new Set(origins.map((raw: unknown) => exactOrigin(raw, developmentHosts, "'webOrigins' entry refused")));
}

/** A URL's origin key, read from the string as written; null when it has none. */
export function originOf(url: string): string | null {
  const parts = splitAuthority(url);
  return parts ? originKey(parts.scheme, parts.host, parts.port) : null;
}

/**
 * SPEC.md section 24 "Web Origins": checks one `webOrigins` entry, returning
 * why it is refused, or null when it is accepted. The entry must be a string
 * holding a scheme (http or https) and an authority with no path (a lone
 * trailing `/` is allowed), no userinfo, and a host of ASCII labels; and it
 * must use https unless its host is localhost-class or one of
 * `developmentHttpHosts`.
 *
 * `developmentHttpHosts` (default none) counts only the entries
 * {@link developmentHttpHostRefusal} accepts, compared case-insensitively, so
 * an app may pass its unfiltered candidate list and get the answer for the
 * configuration it builds after filtering it.
 *
 * `createBasecampClient` applies exactly this check to every `webOrigins`
 * entry and refuses the option with `usage` when it returns a refusal.
 */
export function webOriginRefusal(origin: unknown, developmentHttpHosts?: readonly unknown[]): ConfigRefusal | null {
  return originRefusal(origin, acceptedDevelopmentHttpHosts(developmentHttpHosts)).refusal;
}

type OriginCheck = { refusal: ConfigRefusal; key?: undefined } | { refusal: null; key: string };

/** Section 25 acceptedOrigins step 3 over an already-validated development-host set: the origin key, or why not. */
function originRefusal(raw: unknown, developmentHosts: DevelopmentHttpHosts): OriginCheck {
  if (typeof raw !== "string") return { refusal: configRefusal(raw, "is not a string") };
  const parts = hasForbiddenChar(raw) ? null : splitAuthority(raw);
  if (!parts || (parts.rest !== "" && parts.rest !== "/")) {
    return { refusal: configRefusal(raw, "is not a scheme and authority with no path") };
  }
  // The cleartext rule of permitsCleartext, judged on the host as written.
  const host = parts.host.toLowerCase();
  if (parts.scheme !== "https" && !isLocalhost(host) && !developmentHosts.has(host)) {
    return { refusal: configRefusal(raw, "uses plain http, which is allowed only for localhost and development hosts") };
  }
  return { refusal: null, key: originKey(parts.scheme, parts.host, parts.port) };
}

/** The key of one listed origin, or a usage error naming why it is refused. */
function exactOrigin(raw: unknown, developmentHosts: DevelopmentHttpHosts, refused: string): string {
  const check = originRefusal(raw, developmentHosts);
  if (check.refusal !== null) throw new BasecampError("usage", `${refused}: it ${check.refusal.reason}`);
  return check.key;
}

/**
 * The configured base URL's origin (SPEC section 25 "Which configuration it
 * reads"): its authority with any userinfo dropped through the last `@`, the
 * host by step 1b's grammar as written, and the port as a decimal number of
 * any width (`:000443` is 443). An authority holding a step-1a character, a
 * host outside the grammar or a port out of range gives no origin. The path
 * is not read.
 */
function baseOrigin(baseUrl: string): string | null {
  const authority = baseAuthority(baseUrl);
  return authority === null ? null : originOf(authority);
}

/** The base URL's scheme and authority, userinfo dropped and port unpadded, or null. */
function baseAuthority(baseUrl: string): string | null {
  const scheme = /^https?:\/\//i.exec(baseUrl)?.[0];
  if (!scheme) return null;
  const rest = baseUrl.slice(scheme.length);
  const cut = rest.search(/[/?#]/);
  let authority = cut >= 0 ? rest.slice(0, cut) : rest;
  if (hasForbiddenChar(authority)) return null;
  authority = authority.slice(authority.lastIndexOf("@") + 1);
  const colon = authority.indexOf(":");
  if (colon >= 0) {
    const digits = authority.slice(colon + 1);
    if (!DIGITS.test(digits)) return null;
    authority = `${authority.slice(0, colon)}:${digits.replace(/^0+/, "")}`;
  }
  return scheme + authority;
}

function memberKey(origin: string): string {
  return originOf(origin) ?? origin;
}

/** An origin with its scheme and host lowercased and its port always written. */
function originKey(scheme: string, host: string, port: string): string {
  const s = scheme.toLowerCase();
  const p = port === "" ? (s === "https" ? "443" : "80") : String(Number(port));
  return `${s}://${host.toLowerCase()}:${p}`;
}

/** Step 1a: a character at or below U+0020, U+007F or above, or a backslash. */
function hasForbiddenChar(s: string): boolean {
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c <= 0x20 || c >= 0x7f || c === 0x5c) return true;
  }
  return false;
}

interface Authority {
  scheme: "https" | "http";
  host: string;
  port: string;
  rest: string;
}

const LABEL = /^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$/;
const DIGITS = /^[0-9]+$/;

/** Step 1b: the scheme, host and optional port of a string as written, and what follows the authority. */
function splitAuthority(s: string): Authority | null {
  const lower = s.slice(0, 8).toLowerCase();
  let scheme: Authority["scheme"];
  let rest: string;
  if (lower.startsWith("https://")) {
    scheme = "https";
    rest = s.slice(8);
  } else if (lower.startsWith("http://")) {
    scheme = "http";
    rest = s.slice(7);
  } else {
    return null;
  }
  const cut = rest.search(/[/?#]/);
  const authority = cut >= 0 ? rest.slice(0, cut) : rest;
  rest = cut >= 0 ? rest.slice(cut) : "";
  let host = authority;
  let port = "";
  const colon = authority.indexOf(":");
  if (colon >= 0) {
    host = authority.slice(0, colon);
    port = authority.slice(colon + 1);
    if (!validPort(port)) return null;
  }
  if (host === "" || !host.split(".").every((label) => LABEL.test(label))) return null;
  return { scheme, host, port, rest };
}

function validPort(p: string): boolean {
  if (p.length === 0 || p.length > 5 || !DIGITS.test(p)) return false;
  const n = Number(p);
  return n >= 1 && n <= 65535;
}

const HEX = /^[0-9A-Fa-f]{2}$/;

/** SPEC section 25 steps 1 to 8. */
function resolveRaw(raw: string, accepted: Set<string>, accountId: string): ResolvedUrl {
  // Step 1.
  if (hasForbiddenChar(raw)) return FROZEN_INVALID;
  const parts = splitAuthority(raw);
  if (!parts) return FROZEN_INVALID;
  let path = parts.rest;
  let fragment = "";
  const hash = path.indexOf("#");
  if (hash >= 0) {
    fragment = path.slice(hash + 1);
    path = path.slice(0, hash);
  }
  let query = "";
  const question = path.indexOf("?");
  if (question >= 0) {
    query = path.slice(question + 1);
    path = path.slice(0, question);
  }
  for (let i = 0; i < path.length; i++) {
    if (path[i] === "%" && !HEX.test(path.slice(i + 1, i + 3))) return FROZEN_INVALID;
  }

  // Step 2.
  if (!accepted.has(originKey(parts.scheme, parts.host, parts.port))) return FROZEN_FOREIGN;

  // Step 3.
  if (path === "" || path === "/") return FROZEN_UNRECOGNIZED;
  if (path.endsWith("/")) path = path.slice(0, -1);
  const segments = path.slice(1).split("/");
  for (const seg of segments) {
    const lower = seg.toLowerCase();
    const dots = lower.replaceAll("%2e", ".");
    if (seg === "" || dots === "." || dots === ".." || lower.includes("%2f") || lower.includes("%5c")) {
      return FROZEN_INVALID;
    }
  }

  // Step 4.
  const slug = segments[0]!;
  if (slug.length < 7 || !DIGITS.test(slug)) return FROZEN_UNRECOGNIZED;
  const value = slug.replace(/^0+/, "");
  if (value === "") return FROZEN_UNRECOGNIZED;
  const same = value === accountId.replace(/^0+/, "");
  // The id as bc3 writes it in a path, padded to seven digits (AccountSlug's
  // "%07d"), so a client built from it addresses the same account.
  const account = value.padStart(7, "0");
  if (!same) return Object.freeze({ outcome: "other_account", accountId: account });

  // Step 5.
  const rest = segments.slice(1);
  const last = rest.length - 1;
  const hasJson = last >= 0 && rest[last]!.endsWith(".json");
  if (hasJson) rest[last] = rest[last]!.slice(0, -".json".length);

  // Step 6. The table is unambiguous (scripts/check-resource-routes.rb), so the
  // first match is the only one.
  for (const route of RESOURCE_ROUTES) {
    for (const pattern of route.paths) {
      const values = matchPath(pattern, rest, hasJson, route);
      if (!values) continue;
      const params: Record<string, number | string> = {};
      for (const label of route.labels) params[label.name] = values.get(label.name)!;
      const resource: Record<string, unknown> = {
        kind: route.kind,
        operation: route.operation,
      };
      const bucketId = values.get("bucketId");
      if (bucketId !== undefined) resource.bucketId = bucketId;
      resource.params = Object.freeze(params);
      // Step 7. A fragment directive (":~:text=…") is not part of the
      // anchor; browsers append it and strip it again.
      const focus = fragment.split(":~:", 1)[0] ?? "";
      if (focus.startsWith("__recording_")) {
        const anchor = parseId(focus.slice("__recording_".length));
        if (anchor !== null) resource.anchor = anchor;
      }
      // Step 8. The query is never applied; say so where it may have
      // filtered the read.
      if (route.queryFilters && query !== "") resource.hasUnappliedQuery = true;
      return Object.freeze({
        outcome: "resource",
        accountId: account,
        resource: Object.freeze(resource) as ResourceRef,
      });
    }
  }
  return Object.freeze({ outcome: "unrecognized", accountId: account });
}

/** Step 6 for one table path: each label's value by name, or null. */
function matchPath(
  pattern: string,
  segments: readonly string[],
  hasJson: boolean,
  route: ResourceRoute,
): Map<string, number | string> | null {
  const parts = pattern.split("/");
  if (parts.length !== segments.length || (hasJson && pattern.includes("@"))) return null;
  const values = new Map<string, number | string>();
  const bind = (name: string, seg: string): boolean => {
    const isDate = route.labels.some((l) => l.name === name && l.date);
    const value = isDate ? parseDate(seg) : parseId(seg);
    if (value === null) return false;
    values.set(name, value);
    return true;
  };
  for (let i = 0; i < parts.length; i++) {
    const part = parts[i]!;
    const seg = segments[i]!;
    if (!part.startsWith("{")) {
      if (part !== seg) return null;
    } else if (part.includes("@")) {
      const [left, right] = part.split("@") as [string, string];
      const at = seg.indexOf("@");
      if (at < 0) return null;
      const a = seg.slice(0, at);
      const b = seg.slice(at + 1);
      if (b.includes("@") || !bind(left.slice(1, -1), a) || !bind(right.slice(1, -1), b)) return null;
    } else if (!bind(part.slice(1, -1), seg)) {
      return null;
    }
  }
  return values;
}

/** An integer label: ASCII digits, no leading zero, 1 to 2^53 - 1. */
function parseId(s: string): number | null {
  if (s === "" || s.length > 16 || s[0] === "0" || !DIGITS.test(s)) return null;
  const n = Number(s);
  return n <= MAX_RESOLVED_ID ? n : null;
}

/** The date label: YYYYMMDD or YYYY-MM-DD naming a real proleptic Gregorian date, years 0001 to 9999, as YYYY-MM-DD. */
function parseDate(s: string): string | null {
  const m = /^(\d{4})(\d{2})(\d{2})$/.exec(s) ?? /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (!m) return null;
  const [, y, mo, d] = m as unknown as [string, string, string, string];
  const year = Number(y);
  const month = Number(mo);
  const day = Number(d);
  if (year < 1 || month < 1 || month > 12 || day < 1) return null;
  const leap = (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0;
  const days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]!;
  return day <= days ? `${y}-${mo}-${d}` : null;
}
