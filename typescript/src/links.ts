/**
 * Server-provided links (SPEC section 24): the runtime half.
 *
 * The link value types and their constructors are generated
 * (`src/generated/links.ts`); the link siblings that send a link are generated
 * onto each service. What lives here is what every sibling shares: the
 * validation algorithm of SPEC section 24 "Link Validation" and the per-client
 * context it validates against. A sibling's request names its operation as
 * every executor-bound request does (`bindOperation`), which the retry loop
 * reads.
 */

import { BasecampError, truncateErrorMessage } from "./errors.js";
import type { LinkKind } from "./generated/links.js";

/** What a link is checked against: the configured base URL and the client's account. */
export interface LinkContext {
  /** The configured base URL (its origin is the only one a link may name). */
  baseUrl: string;
  /** The account the client acts for; a link's first path segment must be it. */
  accountId: string;
}

// Keyed by the raw openapi-fetch client every service of one
// createBasecampClient() shares, so the services need no extra constructor
// argument and a service built by hand around a bare client has no context
// (and refuses links with a usage error rather than guessing an account).
const contexts = new WeakMap<object, LinkContext>();

/** Records the link context of a raw client. Called once by createBasecampClient. */
export function registerLinkContext(client: object, context: LinkContext): void {
  contexts.set(client, Object.freeze({ ...context }));
}

/** The link context of a raw client, or undefined when it was not built by createBasecampClient. */
export function linkContextOf(client: object): LinkContext | undefined {
  return contexts.get(client);
}

/**
 * The one other origin Basecamp writes links on (SPEC section 24 appOrigin):
 * `https://<label>.basecamp.com` for a base URL on `<label>.basecampapi.com`,
 * otherwise none.
 */
export function appOrigin(baseUrl: string): string | null {
  let host: string;
  try {
    host = new URL(baseUrl).hostname;
  } catch {
    return null;
  }
  const m = /^([^.]+)\.basecampapi\.com$/.exec(host);
  return m ? `https://${m[1]}.basecamp.com` : null;
}

/**
 * The part of a link a refusal may name (SPEC section 24, section 9): its
 * scheme, host and path, never its userinfo, query or fragment, which can
 * carry a signature or a credential. A string that does not even look like
 * `scheme://authority/path` is named not at all.
 */
function printable(link: string): string {
  const m = /^([A-Za-z][A-Za-z0-9+.-]*:\/\/)([^/?#]*)([^?#]*)/.exec(link);
  if (!m) return "";
  const authority = m[2]!;
  const host = authority.slice(authority.lastIndexOf("@") + 1);
  return truncateErrorMessage(`${m[1]}${host}${m[3]}`.replace(/[^\x21-\x7e]/g, "?"));
}

function refuse(message: string, link: string, hint: string): never {
  const shown = printable(link);
  throw new BasecampError("usage", shown ? `${message}: ${shown}` : message, { hint });
}

/**
 * Whether one path segment matches one pattern segment. `*` matches exactly
 * one real segment: not empty and not `.json` alone (links.json's wildcard
 * cases); anything else matches itself. The caller strips the last segment's
 * one optional `.json` first.
 */
function segmentMatches(segment: string, pattern: string): boolean {
  return pattern === "*" ? segment.length > 0 && segment !== ".json" : segment === pattern;
}

/** A path part that is `.` or `..` in any letter case or percent-encoding. */
function isDotPart(part: string): boolean {
  const dots = part.replace(/%2e/gi, ".");
  return dots === "." || dots === "..";
}

/**
 * SPEC section 24 "Link Validation": checks a link before anything is sent and
 * returns the URL to send to, rewritten from the app origin to the API origin
 * when step 2 applies. Every refusal is a BasecampError with code "usage".
 *
 * @param link - The link string exactly as received (or persisted)
 * @param kind - The kind the calling operation acts on (named in refusals)
 * @param pathSuffix - The operation's declared path suffix, e.g. `my/bookmarks/*`
 * @param context - The client's configured base URL and account id
 */
export function validateLink(
  link: string,
  kind: LinkKind,
  pathSuffix: string,
  context: LinkContext | undefined,
): URL {
  if (typeof link !== "string") {
    throw new BasecampError("usage", `A ${kind} link must be a string, got ${typeof link}`);
  }
  if (!context) {
    throw new BasecampError(
      "usage",
      `Cannot use a ${kind} link: this service has no configured base URL and account to check it against`,
      { hint: "Use a service from createBasecampClient()." },
    );
  }

  // Step 1: the string as written, before any parser repairs it. WHATWG
  // parsing trims leading and trailing spaces and controls, drops tabs and
  // newlines, reads "\\" as "/" and "https:host" as absolute, punycodes a
  // non-ASCII host, encodes a stray "%", drops an empty "?", "#" or "@", and
  // resolves dot segments -- each would make the request differ from what was
  // checked, and other SDKs' parsers refuse where this one repairs.
  const hint = "Pass the link exactly as the API returned it.";
  if (/[\x00-\x20\x7f]/.test(link)) {
    refuse(`${kind} link contains whitespace or a control character`, link, hint);
  }
  if (/[^\x00-\x7f]/.test(link)) {
    refuse(`${kind} link contains a non-ASCII character`, link, hint);
  }
  if (/%(?![0-9A-Fa-f]{2})/.test(link)) {
    refuse(`${kind} link has a % that is not a percent-escape`, link, hint);
  }
  const written = /^([A-Za-z][A-Za-z0-9+.-]*):\/\/([^/?#\\]*)(.*)$/.exec(link);
  if (!written) {
    refuse(`${kind} link is not an absolute URL`, link, hint);
  }
  const authority = written[2]!;
  const rest = written[3]!;
  if (rest.startsWith("\\")) {
    refuse(`${kind} link has a backslash before its path`, link, hint);
  }
  if (authority.includes("@")) {
    refuse(`${kind} link carries userinfo`, link, hint);
  }
  if (rest.includes("?")) {
    refuse(`${kind} link carries a query`, link, hint);
  }
  if (rest.includes("#")) {
    refuse(`${kind} link carries a fragment`, link, hint);
  }
  if (rest.includes("\\")) {
    refuse(`${kind} link has a backslash in its path`, link, hint);
  }
  // A written port is plain decimal digits (":+443" and "0x1bb" are not, and
  // an empty one names nothing); the host may be a bracketed IPv6 literal.
  const hostEnd = authority.startsWith("[") ? authority.indexOf("]") + 1 : 0;
  const colon = authority.indexOf(":", hostEnd);
  if (colon >= 0 && !/^[0-9]+$/.test(authority.slice(colon + 1))) {
    refuse(`${kind} link names a port that is not decimal digits`, link, hint);
  }
  const path = rest;
  let url: URL;
  try {
    url = new URL(link);
  } catch {
    refuse(`${kind} link is not an absolute URL`, link, hint);
  }
  if (!url.host || authority === "" || colon === 0) {
    refuse(`${kind} link has no host`, link, hint);
  }

  // Step 2: the app origin the base URL implies stands for the API origin.
  // Origins compare as URL origins do: scheme, host and port, so an http://
  // app link is not the https:// app origin.
  const base = new URL(context.baseUrl);
  const app = appOrigin(context.baseUrl);
  const linkOrigin = app !== null && url.origin === app ? base.origin : url.origin;

  // Step 3: same origin as the configured base URL (letter case and a written
  // default port aside). What is sent is the configured origin with the path
  // as written, never the link's spelling of the origin.
  if (linkOrigin !== base.origin) {
    refuse(`${kind} link is not on the configured origin ${base.origin}`, link,
      "A link is only valid on a client configured for the host that issued it.");
  }

  // Step 4: the path as written, split on "/", has no empty segment, no dot
  // segment in any case or percent-encoding, and no %5C (a literal backslash
  // was refused in step 1), any of which a client, proxy or server that
  // normalises or decodes before routing could carry into another account's
  // path after the account check below has passed. An encoded slash is step
  // 6's to judge.
  const segments = path.split("/").slice(1);
  if (!path.startsWith("/") || segments.some((s) => s === "" || isDotPart(s) || /%5c/i.test(s))) {
    refuse(`${kind} link has an empty, dot or encoded-backslash path segment`, link, hint);
  }

  // Step 5: the first path segment is the client's account.
  if (segments[0] !== context.accountId) {
    refuse(`${kind} link is not for account ${context.accountId}`, link,
      "Use the client for the account the link belongs to.");
  }

  // Step 6: the segments after the account end with the operation's suffix.
  // The last loses at most one ".json" before it is judged. An encoded slash
  // is allowed only inside a * that is the suffix's last segment (a Base64
  // sgid, whose "/" Rails writes as %2F), and even there no part between
  // encoded slashes may be empty or a dot segment, so a hop that decodes %2F
  // cannot walk out of the account. Anywhere else it is refused.
  const pattern = pathSuffix.split("/");
  const after = segments.slice(1);
  const last = pattern.length - 1;
  const matches = after.length >= pattern.length &&
    pattern.every((p, i) => {
      const segment = after[after.length - pattern.length + i]!;
      const judged = i === last && segment.endsWith(".json") ? segment.slice(0, -".json".length) : segment;
      if (!/%2f/i.test(judged)) {
        return segmentMatches(judged, p) || (i === last && segmentMatches(segment, p) && p !== "*");
      }
      return i === last && p === "*" && segmentMatches(judged, p) &&
        judged.split(/%2f/i).every((part) => part !== "" && !isDotPart(part));
    });
  if (!matches || after.slice(0, after.length - pattern.length).some((s) => /%2f/i.test(s)) || /%2f/i.test(segments[0]!)) {
    refuse(`Not a ${kind} link: its path does not end in ${pathSuffix}`, link,
      "Pass the link to the method of the kind it was read as.");
  }

  // Step 7: the configured origin, the path as written. WHATWG URL keeps the
  // path's percent-escapes, but would encode a printable it dislikes (a quote,
  // a brace); a link it would reshape is refused rather than sent reshaped.
  const target = new URL(path, base.origin);
  if (target.pathname !== path) {
    refuse(`${kind} link's path would not be sent as written`, link, hint);
  }
  return target;
}
