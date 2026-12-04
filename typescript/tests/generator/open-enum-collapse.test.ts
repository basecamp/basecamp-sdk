import { readFileSync } from "fs";
import { describe, expect, it } from "vitest";
import { collapseOpenEnum, collapseOpenEnums } from "../../scripts/open-enum-collapse.js";

// The shared contract every language's collapse meets (SPEC.md §10, Open Enums).
const contract = JSON.parse(
  readFileSync(new URL("../../../openapi-consumers/open-enum-collapse.json", import.meta.url), "utf-8"),
);

describe("open-enum collapse", () => {
  it("reads the anyOf wrapper back as one enum, key order included", () => {
    const out = collapseOpenEnums(contract.wrapped);
    expect(JSON.stringify(out)).toBe(JSON.stringify(contract.collapsed));
  });

  it("leaves the collapsed form as it is", () => {
    expect(JSON.stringify(collapseOpenEnums(contract.collapsed))).toBe(JSON.stringify(contract.collapsed));
  });

  for (const { why, schema } of contract.refused as { why: string; schema: Record<string, unknown> }[]) {
    it(`refuses: ${why}`, () => {
      expect(() => collapseOpenEnum("Bad", schema)).toThrow(/Bad/);
    });
  }

  it("reads every open enum in openapi.json", () => {
    const spec = JSON.parse(readFileSync(new URL("../../../openapi.json", import.meta.url), "utf-8"));
    const out = collapseOpenEnums(spec);
    const open = Object.entries(out.components.schemas as Record<string, Record<string, unknown>>)
      .filter(([, s]) => s["x-basecamp-open-enum"] === true);
    expect(open.length).toBeGreaterThan(0);
    for (const [, s] of open) {
      expect(s.anyOf).toBeUndefined();
      expect(Array.isArray(s.enum)).toBe(true);
    }
  });
});
