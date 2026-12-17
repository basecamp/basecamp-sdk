/**
 * Shared plumbing for the `update`/`edit` composites over the four replace
 * operations (to-dos, to-do lists, documents, schedule entries).
 *
 * Basecamp keeps every field an update leaves out (bc3#15113), so `update` is
 * one PUT of the fields the caller set and `edit` is a GET and then a PUT of the
 * fields its callback assigned. Both go through the generated protected
 * `…Partial` sibling of the replace, which sends exactly what it is given.
 */
import { CACHE_POLICY } from "../cache.js";
import { markSdkSetHeaders, snapshotRequestOptions, type RequestOptions } from "../request-options.js";

/**
 * The options for the read an `edit` makes before its write (SPEC §18 rule 7):
 * the caller's headers, values, configure and signal, with the cache policy
 * replaced by network-only and `Cache-Control: no-cache` replacing any caller
 * `Cache-Control`, so every cache beneath (an app executor's included, even one
 * that ignores the policy key) revalidates. The callback sees the record as the
 * server holds it now. The SDK's own ETag store revalidates it too, as any
 * network-only read: the no-cache is the SDK's, not a caller header.
 */
export function editReadOptions(options: RequestOptions | undefined): RequestOptions {
  // The caller's options as given are refused before the read goes out: the
  // copy below drops their Cache-Control names, so validating only the copy
  // would send the read and refuse the write. The read is built from the
  // call's snapshot, never from the caller's object.
  options = snapshotRequestOptions(options);
  const headers: Record<string, string> = {};
  let callerCacheControl = false;
  for (const [name, value] of Object.entries(options?.headers ?? {})) {
    if (name.toLowerCase() !== "cache-control") headers[name] = value;
    else callerCacheControl = true;
  }
  headers["Cache-Control"] = "no-cache";
  const read: RequestOptions = { ...options, headers, values: { ...options?.values, [CACHE_POLICY]: "network-only" } };
  // The no-cache is the SDK's, not a caller header: the SDK's ETag store
  // revalidates the read (validator sent, answer stored, entry evicted on
  // 401/403/404/410) rather than stepping aside. A caller's own
  // Cache-Control, replaced above, was a caller header: the store still
  // steps aside for it, as for any other.
  if (!callerCacheControl) markSdkSetHeaders(read, ["Cache-Control"]);
  return read;
}

/**
 * Wraps `fields` so every assignment to one of its properties is recorded.
 *
 * Assignment is what counts, not a changed value: `t.content = t.content`
 * still sends the content, because a caller who writes the value the read
 * returned still means "write this", and no diff against the read can tell.
 * Mutating a value in place (`t.assigneeIds.push(1)`) is not an assignment
 * and sends nothing; assign a new array instead.
 *
 * Assigning `undefined` or `null` withdraws the field: {@link setMembers}
 * never sends a nullish member, so counting it would let an edit whose only
 * assignment is `t.repetitionScheduleAttributes = maybeSchedule` (undefined)
 * PUT an empty or directive-only body. Deleting a field withdraws it too.
 * The last assignment wins.
 */
export function recordAssignments<T extends object>(fields: T): { view: T; assigned: ReadonlySet<string> } {
  const assigned = new Set<string>();
  const view = new Proxy(fields, {
    set(target, property, value): boolean {
      if (typeof property === "string") {
        if (value == null) assigned.delete(property);
        else assigned.add(property);
      }
      return Reflect.set(target, property, value);
    },
    deleteProperty(target, property): boolean {
      if (typeof property === "string") assigned.delete(property);
      return Reflect.deleteProperty(target, property);
    },
  });
  return { view, assigned };
}

/**
 * Copies each of `keys` from `source` that holds a value into a new object.
 * A member that is `undefined` or `null` is left out: a composite never puts
 * null on the wire (SPEC §18), and Basecamp keeps what the body omits. With
 * `only`, a key is copied only when it is in that set as well.
 */
export function setMembers<T extends object, K extends keyof T & string>(
  source: T,
  keys: readonly K[],
  only?: ReadonlySet<string>,
): Partial<Pick<T, K>> {
  const out: Partial<Pick<T, K>> = {};
  for (const key of keys) {
    if (only && !only.has(key)) continue;
    const value = source[key];
    if (value != null) out[key] = value;
  }
  return out;
}

/**
 * An id list seeded into an edit callback, frozen so that changing it in place
 * (`push`, `splice`, index assignment) throws a TypeError instead of being
 * lost: only an assignment reaches the wire, so a mutation that did not throw
 * would be dropped without a word. Typed as a plain array so the callback's
 * field types stay as they were; callers assign a new array.
 */
export function frozenIds(ids: number[]): number[] {
  return Object.freeze(ids) as number[];
}

/**
 * The person ids of a people list as read, seeded frozen into an edit
 * callback (see {@link frozenIds}). A null person, or one with no `id`, seeds
 * 0, the zero person SPEC §10 ("Person Ids Off the Wire") maps both shapes to,
 * so a callback that reassigns the list writes back the same list it read.
 */
export function seedPersonIds(people: ReadonlyArray<{ id?: number } | null> | null | undefined): number[] {
  return frozenIds((people ?? []).map((person) => (person == null || !("id" in person) ? 0 : (person.id as number))));
}
