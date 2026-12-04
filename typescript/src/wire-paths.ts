/**
 * The `paths` type openapi-fetch is instantiated with.
 *
 * An open enum in schema.d.ts is a literal union widened with `(string & {})`
 * (SPEC.md §10, Open Enums): any string is assignable and an editor still
 * completes the known values. openapi-fetch cannot carry that member: its
 * `Readable`/`Writable` helpers recurse into anything that `extends object`,
 * which `string & {}` does, and turn it into a structural copy of String's
 * methods that no string-typed model accepts back. So the raw client sees each
 * open enum as plain `string`, which is what it was before the enums were typed,
 * and the service layer, typed against `components`, keeps the literal union.
 * A plain `string` is assignable to every open union, so nothing is lost
 * between the two.
 */
import type { paths } from "./generated/schema.js";

/**
 * `T` with every `(string & {})` (and so every open-enum union containing it)
 * widened to `string`. Closed literal unions, objects, arrays and optionality
 * are left as they are.
 */
export type ClosedOverOpenEnums<T> = T extends string
  ? string extends T
    ? string
    : T
  : T extends (infer E)[]
    ? ClosedOverOpenEnums<E>[]
    : T extends object
      ? { [K in keyof T]: ClosedOverOpenEnums<T[K]> }
      : T;

/** The operation map the raw openapi-fetch client is typed with. */
export type WirePaths = ClosedOverOpenEnums<paths>;
