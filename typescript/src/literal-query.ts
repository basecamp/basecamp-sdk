import type { Middleware } from "openapi-fetch";

/**
 * Joins a URL's query parts into one query. openapi-fetch appends the
 * serialized query parameters after a `?` whatever the path key holds, so an
 * operation whose path carries a literal query (UngroupTodolistGroup's
 * `?ungroup=true`) and takes parameters too would send
 * `?ungroup=true?parent_id=1`: one parameter whose value swallowed the rest.
 * A serialized value never holds a bare `?` (it is percent-encoded), so every
 * `?` after the first starts another part. Returns the URL unchanged when it
 * has one query or none.
 */
export function joinQueryParts(url: string): string {
  const hash = url.indexOf("#");
  const head = hash === -1 ? url : url.slice(0, hash);
  const first = head.indexOf("?");
  if (first === -1 || head.indexOf("?", first + 1) === -1) return url;
  const query = head
    .slice(first + 1)
    .split("?")
    .filter((part) => part !== "")
    .join("&");
  return head.slice(0, first) + (query === "" ? "" : `?${query}`) + (hash === -1 ? "" : url.slice(hash));
}

/**
 * Rewrites a request whose URL carries more than one query part into one, for
 * an operation whose path key holds a literal query and no other: a raw call
 * elsewhere may send a value with a bare `?` (`allowReserved`), and joining
 * there would split that value.
 */
export const literalQueryMiddleware: Middleware = {
  onRequest({ request, schemaPath }) {
    if (!schemaPath.includes("?")) return undefined;
    const url = joinQueryParts(request.url);
    return url === request.url ? undefined : new Request(url, request);
  },
};
