/**
 * The runner's guard against a case whose `requestOptions` its operation arm
 * never forwards (SPEC §13 request-options cases). Without it such a case runs
 * option-less and can pass on assertions that never looked at the options.
 */

import { describe, expect, it } from "vitest";
import { RequestOptionsForwarding } from "./request-options-forwarding.js";

describe("RequestOptionsForwarding", () => {
  it("fails a case that carries requestOptions its arm never forwarded", () => {
    const forwarding = new RequestOptionsForwarding();
    const tc = { name: "c", operation: "ListPings", requestOptions: { headers: { "X-Tag": "t" } } };
    expect(forwarding.check(tc)).toMatch(/ListPings arm .* does not forward them/);
  });

  it("passes a case whose arm forwarded its requestOptions", () => {
    const forwarding = new RequestOptionsForwarding();
    const tc = { name: "c", operation: "GetProject", requestOptions: { probe: "p" } };
    forwarding.mark(tc);
    expect(forwarding.check(tc)).toBeUndefined();
  });

  it("passes a case without requestOptions, forwarded or not", () => {
    const forwarding = new RequestOptionsForwarding();
    expect(forwarding.check({ name: "c", operation: "ListPings" })).toBeUndefined();
  });

  it("marks per case, not per operation", () => {
    const forwarding = new RequestOptionsForwarding();
    const a = { name: "a", operation: "GetProject", requestOptions: {} };
    const b = { name: "b", operation: "GetProject", requestOptions: {} };
    forwarding.mark(a);
    expect(forwarding.check(b)).toBeDefined();
  });
});
