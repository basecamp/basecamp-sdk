/**
 * requestQueryParam's failing branches, which no committed fixture can reach.
 */
import { describe, it, expect } from "vitest";
import { checkQueryParam } from "./query-param.js";

const QUERY = new URLSearchParams("q=hello&ids%5B%5D=1&ids%5B%5D=2&blank=");

describe("checkQueryParam", () => {
  it.each([
    ["q", "hello", true],
    ["q", "bye", false],
    ["ids[]", ["1", "2"], true],
    ["ids[]", ["2", "1"], false],
    ["ids[]", ["1"], false],
    ["ids[]", "1", true],
    ["blank", "", true],
    ["absent", "", false],
    ["absent", [], false],
  ] as const)("%s = %j passes: %s", (name, expected, passes) => {
    expect(checkQueryParam(QUERY, name, expected) === undefined).toBe(passes);
  });
});
