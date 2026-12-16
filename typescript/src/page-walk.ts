/**
 * Page walks (SPEC §13 "Cache Policy and Reactive Reads", "Page walks").
 *
 * A store keeps one entry per URL, so the pages a cache pass reads were each
 * stored by whichever read last wrote that URL. A page walk records which read
 * stored each page, so `observePages`' cache pass never joins two reads, and
 * lets a store that stages hold a walk's writes until it ends.
 *
 * This module imports nothing, so the options snapshot, the cache and the
 * services can all read it without a cycle.
 */

/**
 * The request-options key a walk's page requests carry their {@link PageWalk}
 * under. The SDK sets it on the network pass of `observePages` and on each
 * page of a full `list()` walk, and removes it from every other request,
 * whatever the caller set. An executor that keeps walk tags reads it.
 *
 * @example
 * ```ts
 * const walk = request.requestOptions.values?.[PAGE_WALK] as PageWalk | undefined;
 * if (walk) entry.walkTag = walk.tag;
 * ```
 */
export const PAGE_WALK: unique symbol = Symbol.for("@37signals/basecamp.pageWalk");

/** One page of a walk, as a request carries it under {@link PAGE_WALK}. */
export interface PageWalk {
  /** Fresh per walk (a UUID); never contains "/". */
  readonly id: string;
  /** 1 for the first page, k for the k-th. */
  readonly page: number;
  /** `id + "/" + page`: what a store keeps with the entry the request stores or refreshes. */
  readonly tag: string;
}

/**
 * An executor's optional staging of walks (SPEC §13 "Page walks"): set
 * `beginWalk` and `finishWalk` as properties on the executor function. The
 * SDK calls `finishWalk` exactly once for each `beginWalk`, cancellation
 * included; both may return a promise, and anything they throw is ignored.
 */
export interface PageWalkStaging {
  /** Starts holding the stores and refreshes of requests carrying this walk id. */
  beginWalk(id: string): void | Promise<void>;
  /**
   * Ends the walk: `commit` writes what it held (each over the entry stored
   * now, unless a staged walk begun after it wrote that entry); otherwise drops it.
   */
  finishWalk(id: string, commit: boolean): void | Promise<void>;
}

/** The walk values the SDK made: the only ones it honors. */
const minted = new WeakSet<PageWalk>();

let fallbackIds = 0;

/**
 * A fresh walk id: a UUID where the platform has `crypto.randomUUID` (Node,
 * and browsers in a secure context); elsewhere one unique to this process,
 * which is all a walk id needs to be.
 */
export function newWalkId(): string {
  const random = globalThis.crypto?.randomUUID;
  if (typeof random === "function") return random.call(globalThis.crypto);
  return `walk-${Date.now().toString(36)}-${(++fallbackIds).toString(36)}-${Math.random().toString(36).slice(2)}`;
}

/** Page `page` of walk `id`. */
export function pageWalk(id: string, page: number): PageWalk {
  const walk: PageWalk = Object.freeze({ id, page, tag: `${id}/${page}` });
  minted.add(walk);
  return walk;
}

/** The walk a set of option values carries, when the SDK made it. */
export function walkIn(values: Readonly<Record<string | symbol, unknown>> | undefined): PageWalk | undefined {
  const value = values?.[PAGE_WALK];
  return typeof value === "object" && value !== null && minted.has(value as PageWalk) ? (value as PageWalk) : undefined;
}

/** The walk id a tag "W/1" names as its first page, if it is one. */
export function firstPageWalkId(tag: string | undefined): string | undefined {
  if (!tag?.endsWith("/1")) return undefined;
  const id = tag.slice(0, -2);
  return id.length > 0 && !id.includes("/") ? id : undefined;
}

/**
 * What a client walks with: `staging` when its store stages walks (the SDK
 * store always; an app executor implementing {@link PageWalkStaging}).
 * Registered per raw client; a client with neither a store nor an executor
 * has none, and walks nothing.
 */
export interface PageWalks {
  staging?: PageWalkStaging;
}

const registry = new WeakMap<object, PageWalks>();

/** Records that `client` walks, and how. */
export function registerPageWalks(client: object, walks: PageWalks): void {
  registry.set(client, walks);
}

/** How `client` walks, or undefined when it has no store and no executor. */
export function pageWalksFor(client: object): PageWalks | undefined {
  return registry.get(client);
}

/**
 * One begun walk: begins it on the staging store, if any, and finishes it
 * exactly once. `finish` waits for the begin to settle first, so a store never
 * sees a finish before its begin, and neither call's failure reaches the read.
 */
export class WalkSession {
  readonly id = newWalkId();
  #begun: Promise<void>;
  #finished = false;

  constructor(private readonly staging: PageWalkStaging | undefined) {
    this.#begun = staging ? quietly(() => staging.beginWalk(this.id)) : Promise.resolve();
  }

  /** Settles when the begin has (the SDK sends page 1 only after it). */
  begun(): Promise<void> {
    return this.#begun;
  }

  /** The options value for page `page` of this walk. */
  page(page: number): PageWalk {
    return pageWalk(this.id, page);
  }

  /** Finishes the walk once; later calls do nothing. */
  async finish(commit: boolean): Promise<void> {
    if (this.#finished) return;
    this.#finished = true;
    const staging = this.staging;
    if (!staging) return;
    await this.#begun;
    await quietly(() => staging.finishWalk(this.id, commit));
  }
}

async function quietly(call: () => void | Promise<void>): Promise<void> {
  try {
    await call();
  } catch {
    // Staging calls never fail the read (SPEC §13 "Page walks").
  }
}
