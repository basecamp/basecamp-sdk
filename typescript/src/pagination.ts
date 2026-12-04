/**
 * Pagination types and utilities for the Basecamp SDK.
 *
 * Provides ListResult (an Array subclass with metadata), pagination options,
 * and header parsing utilities used by generated service methods.
 */

/**
 * Metadata about a paginated list response.
 */
export interface ListMeta {
  /** Total number of items across all pages (from X-Total-Count header). */
  readonly totalCount: number;
  /**
   * True when the result was cut short: items beyond maxItems were dropped,
   * or a next-page link was left unfetched (maxItems met at a page boundary,
   * or the page safety cap). False means the result is complete.
   */
  readonly truncated: boolean;
}

/**
 * Options for controlling pagination behavior.
 */
export interface PaginationOptions {
  /**
   * Maximum number of items to return across all pages.
   * When undefined or 0, all pages are fetched.
   */
  maxItems?: number;

  /**
   * Selects a single page. A positive `page` returns exactly that page in
   * exactly one request: the `Link: rel="next"` header is not followed, and
   * `.meta.truncated` reports whether a further page existed. When undefined,
   * 0, or negative, auto-pagination walks the whole collection.
   *
   * Only meaningful for operations whose endpoint honors `?page=`; the handful
   * of list endpoints that return their whole collection at once never emit a
   * next link, so pinning a page there changes nothing. See SPEC section 8.
   */
  page?: number;
}

/**
 * An array of results with pagination metadata.
 *
 * Extends Array<T> so it's fully backwards-compatible: works with
 * .forEach(), .map(), spread, .length, indexing, and Array.isArray().
 * Additional metadata is accessible via the `.meta` property.
 *
 * @example
 * ```ts
 * const todos = await client.todos.list(todolistId);
 * console.log(`Showing ${todos.length} of ${todos.meta.totalCount} todos`);
 * todos.forEach(todo => console.log(todo.content));
 * ```
 */
export class ListResult<T> extends Array<T> {
  readonly meta: ListMeta;

  /**
   * Array species methods (map, filter, slice, etc.) should return plain
   * Arrays, not ListResult instances. Without this override, those methods
   * would call `new ListResult(length)` which fails because our constructor
   * expects (items[], meta).
   */
  static get [Symbol.species](): ArrayConstructor {
    return Array;
  }

  constructor(items: T[], meta: ListMeta) {
    // Use super(0) + length + indexed assignment to avoid:
    // 1. The single-number-argument trap (super(5) creates 5 empty slots)
    // 2. The ...spread limit (push(...items) throws RangeError on ~300k+ items)
    super(0);
    if (items.length > 0) {
      this.length = items.length;
      for (let i = 0; i < items.length; i++) {
        this[i] = items[i]!;
      }
    }
    this.meta = meta;
  }
}

/**
 * One page of a link-paginated list, read by an operation's page sibling
 * (`listPage`, `personProgressPage`, ...). SPEC section 8, "Single-Page Reads".
 *
 * A page read sends exactly one request and never follows `Link: rel="next"`.
 * To read the page after this one, pass `next` back as the sibling's
 * `continuation` option — now, or later from storage: it is a plain string.
 *
 * @example
 * ```ts
 * const first = await client.projects.listPage();
 * save(first.next); // string | null
 * const second = await client.projects.listPage({ continuation: load() });
 * ```
 */
export interface Page<T> {
  /**
   * This page's items, decoded as the walking method decodes them. Frozen, as
   * is the Page itself. A Page is always truthy, even with no items: an empty
   * page can still carry a `next`.
   */
  readonly items: readonly T[];
  /**
   * The continuation for the page after this one: the absolute URL of this
   * response's `Link: rel="next"` target, resolved against the URL the
   * response answered. `null` on the last page. Opaque: persist it as is and
   * hand it back only to the page sibling of the operation that produced it.
   */
  readonly next: string | null;
  /**
   * X-Total-Count as a non-negative decimal integer (digits only, optionally
   * surrounded by whitespace), or `null` when the header is absent or anything
   * else (`-3`, `+3`, `1_000`, `abc`). Unlike `ListMeta.totalCount`, absent is not reported as 0.
   */
  readonly totalCount: number | null;
  /** `next !== null`. */
  readonly hasNext: boolean;
}

/**
 * The option every page sibling adds to its walking method's options (minus
 * `maxItems`: a page read takes no item cap).
 */
export interface PageReadOptions {
  /**
   * A `Page.next` from an earlier call. Absent or empty reads the first page
   * (from `page`, where the operation declares one). When set, the request is
   * a GET to exactly this URL and the other query options are ignored. It must
   * be an absolute URL on the client's configured origin, or the call fails
   * with a `usage` error before any request is sent.
   */
  continuation?: string;
}

/**
 * Parses X-Total-Count for a page read: the integer, or `null` when the
 * header is absent or not a non-negative integer.
 */
export function parseOptionalTotalCount(response: Response): number | null {
  const header = response.headers.get("X-Total-Count")?.trim();
  if (!header || !/^\d+$/.test(header)) return null;
  const parsed = Number(header);
  return Number.isSafeInteger(parsed) ? parsed : null;
}

/**
 * Parses the X-Total-Count header from a Response.
 * Returns 0 if the header is missing or invalid.
 */
export function parseTotalCount(response: Response): number {
  const header = response.headers.get("X-Total-Count");
  if (!header) return 0;
  const parsed = parseInt(header, 10);
  return isNaN(parsed) ? 0 : parsed;
}
