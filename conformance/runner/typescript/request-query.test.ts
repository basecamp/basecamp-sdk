/**
 * requestQueryAbsent and foreignRequestCount (SPEC §19). Their failing branches
 * are unreachable from a compliant SDK's fixture run, so they are pinned here.
 */
import { describe, it, expect } from "vitest";
import { checkForeignRequestCount, checkForeignRequestHeaderAbsent, checkRequestQueryAbsent } from "./request-query.js";

describe("checkRequestQueryAbsent", () => {
  const queries = [
    new URLSearchParams(""),
    new URLSearchParams("page=2"),
    new URLSearchParams("page="),
  ];

  it("passes when the parameter is absent", () => {
    expect(checkRequestQueryAbsent(queries, "page", 0)).toBeUndefined();
  });

  it("fails when the parameter carries a value", () => {
    expect(checkRequestQueryAbsent(queries, "page", 1)).toMatch(/absent on request index 1/);
  });

  it("counts an empty value as present", () => {
    expect(checkRequestQueryAbsent(queries, "page", -1)).toBeDefined();
    expect(checkRequestQueryAbsent([new URLSearchParams("page")], "page", 0)).toBeDefined();
  });

  it("fails an index past the recorded requests instead of passing vacuously", () => {
    expect(checkRequestQueryAbsent(queries, "page", 3)).toMatch(/only 3 requests/);
    expect(checkRequestQueryAbsent(queries, "page", -4)).toBeDefined();
    expect(checkRequestQueryAbsent([], "page", 0)).toBeDefined();
  });
});

describe("checkForeignRequestCount", () => {
  it("passes an exact count", () => {
    expect(checkForeignRequestCount(0, 0, undefined)).toBeUndefined();
  });

  it("fails a count other than the exact one", () => {
    expect(checkForeignRequestCount(1, 0, undefined)).toBeDefined();
  });

  it("prefers expected over max", () => {
    expect(checkForeignRequestCount(1, 0, 1)).toBeDefined();
  });

  it("passes a count at or under max", () => {
    expect(checkForeignRequestCount(1, undefined, 1)).toBeUndefined();
    expect(checkForeignRequestCount(0, undefined, 1)).toBeUndefined();
  });

  it("fails a count over max", () => {
    expect(checkForeignRequestCount(2, undefined, 1)).toBeDefined();
  });

  it("fails a non-integer expected", () => {
    expect(checkForeignRequestCount(0, "0", undefined)).toBeDefined();
    expect(checkForeignRequestCount(0, 0.5, undefined)).toBeDefined();
    expect(checkForeignRequestCount(0, true, undefined)).toBeDefined();
  });

  it("fails with neither expected nor max", () => {
    expect(checkForeignRequestCount(0, undefined, undefined)).toBeDefined();
  });
});

describe("checkForeignRequestHeaderAbsent", () => {
  it("passes when no foreign request carried the header, or there was none", () => {
    expect(checkForeignRequestHeaderAbsent([], "Authorization")).toBeUndefined();
    expect(checkForeignRequestHeaderAbsent([{ accept: "application/json" }], "Authorization")).toBeUndefined();
  });

  it("fails when any foreign request carried it, whatever its case or value", () => {
    expect(checkForeignRequestHeaderAbsent([{ accept: "*/*" }, { authorization: "Bearer t" }], "Authorization")).toBeDefined();
    expect(checkForeignRequestHeaderAbsent([{ "X-Api-Key": "" }], "x-api-key")).toBeDefined();
  });
});
