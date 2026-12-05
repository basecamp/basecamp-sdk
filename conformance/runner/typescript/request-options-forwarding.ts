/**
 * Tracks which conformance cases had their `requestOptions` forwarded to the
 * SDK call, kept apart from the runner so the guard is unit-testable
 * (request-options-forwarding.test.ts).
 *
 * Only some operation arms in the runner's executeOperation pass
 * `requestOptionsOf(tc)` to their SDK call. A case carrying `requestOptions`
 * on any other arm would run without them, and its assertions could pass for
 * the wrong reason (a `noError`-only case would). The runner marks a case when
 * its arm builds the options, and fails a case that carried options but was
 * never marked.
 */

export interface ForwardableCase {
  name: string;
  operation: string;
  requestOptions?: unknown;
}

export class RequestOptionsForwarding<T extends ForwardableCase> {
  readonly #forwarded = new WeakSet<T>();

  /** Records that `tc`'s request options were handed to its SDK call. */
  mark(tc: T): void {
    this.#forwarded.add(tc);
  }

  /**
   * A failure message when `tc` carries request options its arm never
   * forwarded; undefined otherwise.
   */
  check(tc: T): string | undefined {
    return tc.requestOptions !== undefined && !this.#forwarded.has(tc)
      ? `${tc.name}: the case carries requestOptions, but the ${tc.operation} arm of executeOperation ` +
        "does not forward them (pass requestOptionsOf(tc) to its SDK call)"
      : undefined;
  }
}
