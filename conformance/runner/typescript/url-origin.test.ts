/**
 * urlOrigin "rejected" on a page read (SPEC section 8, "Single-Page Reads",
 * step 5). One request is all the old check asked, and a page sibling that
 * hands the cross-origin next link back as its continuation makes exactly one,
 * so it passed. A page read must raise; a walk only must not follow the link.
 */

import { describe, expect, it } from "vitest";
import { checkUrlOrigin } from "./request-count.js";

const PAGE_READ = ["pagination", "page-read", "cross-origin"];
const WALK = ["security", "ssrf", "cross-origin", "pagination"];

describe("checkUrlOrigin", () => {
  it("fails a page read that returned without an error", () => {
    expect(checkUrlOrigin(PAGE_READ, "rejected", 1, false)).toBeDefined();
  });

  it("passes a page read that raised", () => {
    expect(checkUrlOrigin(PAGE_READ, "rejected", 1, true)).toBeUndefined();
  });

  it("still passes a walk that stopped without an error", () => {
    expect(checkUrlOrigin(WALK, "rejected", 1, false)).toBeUndefined();
  });

  it("fails a followed link either way", () => {
    expect(checkUrlOrigin(WALK, "rejected", 2, true)).toBeDefined();
    expect(checkUrlOrigin(PAGE_READ, "rejected", 2, true)).toBeDefined();
  });
});
