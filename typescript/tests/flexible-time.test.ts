import { describe, expect, it } from "vitest";
import { parseFlexibleTime } from "../src/index.js";

// Schedule entry bounds: a date for an all-day entry, an instant otherwise
// (SPEC.md §10). The generated reads keep the string; this reads its form.
describe("parseFlexibleTime", () => {
  it("reads a full-date as a calendar day", () => {
    expect(parseFlexibleTime("2026-06-08")).toEqual({ kind: "date", date: "2026-06-08", wireValue: "2026-06-08" });
  });

  it("reads a date-time, any offset, as its instant and keeps the spelling", () => {
    for (const text of ["2026-06-05T06:00:00Z", "2026-06-05T06:00:00.000Z", "2026-06-05T08:00:00+02:00"]) {
      const bound = parseFlexibleTime(text);
      expect(bound.kind).toBe("dateTime");
      expect(bound.kind === "dateTime" && bound.instant.getTime()).toBe(Date.UTC(2026, 5, 5, 6));
      expect(bound.wireValue).toBe(text);
    }
  });

  it("refuses a value that is neither", () => {
    for (const text of ["", "next tuesday", "2026-02-30", "2026-06-05 06:00", "2026-06-05T06:00:00", "2026-06-05T25:00:00Z", "2026-02-30T06:00:00Z", "2026-06-05T24:00:00Z", "2026-06-05T06:60:00Z", "2026-06-05T08:00:00+02:60", "2026-06-05T08:00:00+24:00"]) {
      expect(() => parseFlexibleTime(text), text).toThrow(TypeError);
    }
  });
});
