/**
 * Offline tests for the live-canary schema validator.
 *
 * The live canary path itself requires real Basecamp credentials, so these
 * tests exercise the validator with crafted payloads to catch wiring bugs
 * (Ajv $ref resolution, extras-collection on arrays + nested objects, etc.)
 * without needing live access.
 */

import { describe, it, expect } from "vitest";
import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";
import { validateResponse } from "./schema-validator.js";

const FIXTURES_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../../spec/fixtures");

function sharedFixture(name: string): any {
  return JSON.parse(fs.readFileSync(path.join(FIXTURES_DIR, name), "utf-8"));
}

// =============================================================================
// ListProjects (array response — Project[])
// =============================================================================

const conformantProject = {
  id: 1,
  status: "active",
  created_at: "2026-01-01T00:00:00Z",
  updated_at: "2026-01-02T00:00:00Z",
  name: "Test Project",
  url: "https://3.basecampapi.com/999/projects/1.json",
  app_url: "https://3.basecamp.com/999/projects/1",
  people: { team: { count: 0, sample: [] } },
};

describe("validateResponse — ListProjects (array root)", () => {
  it("compiles with $ref resolved against the registered OpenAPI doc", () => {
    // This is the exact bug the reviewer flagged: pre-fix, Ajv tried to
    // resolve "#/components/schemas/ListProjectsResponseContent" against
    // the fragment root and threw `can't resolve reference ... from id #`.
    const result = validateResponse("ListProjects", [conformantProject]);
    expect(result.errors).toEqual([]);
    expect(result.ok).toBe(true);
  });

  it("flags missing required fields", () => {
    const broken = { ...conformantProject } as Record<string, unknown>;
    delete broken.name;
    const result = validateResponse("ListProjects", [broken]);
    expect(result.ok).toBe(false);
    expect(result.errors.some((e) => e.includes("name"))).toBe(true);
  });

  it("permits extra fields without failing (forward-compat)", () => {
    const withExtras = { ...conformantProject, future_field: "BC5 addition" };
    const result = validateResponse("ListProjects", [withExtras]);
    expect(result.ok).toBe(true);
  });

  it("collects item-level extras with [] path prefix", () => {
    const withExtras = { ...conformantProject, future_field: "BC5 addition" };
    const result = validateResponse("ListProjects", [withExtras]);
    // Path convention: "[]" segment for array items, then ".field" for keys.
    expect(result.extras).toContain("[].future_field");
  });

  it("emits known-property paths so nested extras stay visible", () => {
    // Project has no nested object schemas exercised here; this asserts
    // that declared properties don't get reported as extras.
    const result = validateResponse("ListProjects", [conformantProject]);
    expect(result.extras).not.toContain("[].id");
    expect(result.extras).not.toContain("[].status");
  });
});

// =============================================================================
// GetMyNotifications (object response with array properties)
// =============================================================================

describe("validateResponse — GetMyNotifications (object root, array fields)", () => {
  // The counts and four of the lists are @required on the output, so every
  // valid payload carries them; scheduled_bubble_ups alone can be absent.
  const required = {
    bubble_ups_count: 0,
    scheduled_bubble_ups_count: 0,
    unreads: [],
    reads: [],
    memories: [],
    bubble_ups: [],
  };

  it("validates a minimal payload (scheduled_bubble_ups absent)", () => {
    const result = validateResponse("GetMyNotifications", { ...required });
    expect(result.ok).toBe(true);
  });

  it("flags a missing list", () => {
    const { memories: _memories, ...broken } = required;
    const result = validateResponse("GetMyNotifications", broken);
    expect(result.ok).toBe(false);
    expect(result.errors.some((e) => e.includes("memories"))).toBe(true);
  });

  it("validates with empty arrays", () => {
    const result = validateResponse("GetMyNotifications", {
      ...required,
      scheduled_bubble_ups: [],
    });
    expect(result.ok).toBe(true);
  });

  it("collects extras at the root", () => {
    const result = validateResponse("GetMyNotifications", {
      ...required,
      hypothetical_new_top_level: 42,
    });
    expect(result.ok).toBe(true);
    expect(result.extras).toContain("hypothetical_new_top_level");
  });

  it("collects extras inside array-valued properties", () => {
    const minimalNotification = {
      id: 1,
      created_at: "2026-01-01T00:00:00Z",
      updated_at: "2026-01-02T00:00:00Z",
      section: "inbox",
      unread_count: 0,
      readable_sgid: "s",
      readable_identifier: "r",
      title: "T",
      type: "Message",
      icon_type: "message",
      bucket_name: "B",
      app_url: "https://3.basecamp.com/1",
      unread_url: "https://3.basecampapi.com/1/my/unreads/s.json",
      bookmark_url: "https://3.basecampapi.com/1/my/bookmarks/s.json",
      subscribed: true,
      creator: { id: 1, name: "P" },
    };
    const result = validateResponse("GetMyNotifications", {
      ...required,
      unreads: [{ ...minimalNotification, future_envelope_field: "BC5 addition" }],
    });
    expect(result.ok).toBe(true);
    // Path: <prefix>[].field — here `unreads[].future_envelope_field`.
    expect(result.extras).toContain("unreads[].future_envelope_field");
  });
});

// =============================================================================
// Non-200 success responses
// =============================================================================

describe("validateResponse — non-200 success responses", () => {
  it("resolves a schema for operations that return 201 (Create*)", () => {
    // CreateProject's success status is 201 Created. Pre-fix the lookup
    // checked only "200"/"default" and missed it.
    const result = validateResponse("CreateProject", {
      id: 1,
      status: "active",
      created_at: "2026-01-01T00:00:00Z",
      updated_at: "2026-01-02T00:00:00Z",
      name: "Test",
      url: "https://3.basecampapi.com/999/projects/1.json",
      app_url: "https://3.basecamp.com/999/projects/1",
    });
    // Either ok=true or field-level errors — but never the
    // "No response schema found" sentinel (which would prove the lookup
    // failed entirely).
    expect(result.errors.join("\n")).not.toContain("No response schema found");
  });
});

// =============================================================================
// Unknown operation
// =============================================================================

describe("validateResponse — error paths", () => {
  it("returns ok=false with a clear error for unknown operations", () => {
    const result = validateResponse("DoesNotExist", {});
    expect(result.ok).toBe(false);
    expect(result.errors[0]).toContain("DoesNotExist");
  });
});

// =============================================================================
// Bodyless 2xx (204 No Content)
// =============================================================================

describe("validateResponse — bodyless success responses", () => {
  it("returns ok=true for operations whose only success is 204 No Content", () => {
    // DeleteBoost is documented with only a 204 response — no JSON body
    // ever returns. Pre-fix, the lookup yielded no schema and the
    // validator returned ok=false, blocking such ops from the canary.
    const result = validateResponse("DeleteBoost", null);
    expect(result.ok).toBe(true);
    expect(result.errors).toEqual([]);
  });

  it("treats an empty-string body as bodyless", () => {
    const result = validateResponse("DeleteBoost", "");
    expect(result.ok).toBe(true);
    expect(result.errors).toEqual([]);
  });

  it("fails when a bodyless operation's captured response carries a body", () => {
    // A payload where the spec promises none is contract drift — returning
    // ok here would mask a 204-style operation growing an undocumented body.
    const result = validateResponse("DeleteBoost", { unexpected: "payload" });
    expect(result.ok).toBe(false);
    expect(result.errors.some((e) => e.includes("DeleteBoost"))).toBe(true);
  });
});

// =============================================================================
// Fields bc3 sends as JSON null
// =============================================================================
//
// A live canary run against a local bc3 failed liveSchemaValidate on each of
// these: bc3 writes the key with a null value, and the schema typed it as a
// plain string or integer. Each case takes a shared fixture, puts in the null
// the wire carried (synthetic values, the real shape), and must validate. On a
// schema without the nullable marks, every case here fails.

describe("validateResponse — fields bc3 sends as null", () => {
  it("GetProject: a project with no description, and a dock tool with no position", () => {
    const project = sharedFixture("projects/get.json");
    project.description = null;
    project.dock[0].position = null;
    const result = validateResponse("GetProject", project);
    expect(result.errors).toEqual([]);
  });

  it("GetMyAssignments: an assignment with neither a start nor a due date", () => {
    const [project] = sharedFixture("my_assignments/by_project.json");
    const undated = { ...project.lists[0].assignments[0], starts_on: null, due_on: null };
    const result = validateResponse("GetMyAssignments", { priorities: [], non_priorities: [undated] });
    expect(result.errors).toEqual([]);
  });

  it("GetForward: a forward with no from address", () => {
    const forward = sharedFixture("forwards/get.json");
    forward.from = null;
    const result = validateResponse("GetForward", forward);
    expect(result.errors).toEqual([]);
  });

  it("GetMyNotifications: an unread reading has no read_at; a read one, created by the system actor, has no unread_at and no attachable_sgid", () => {
    const body = sharedFixture("my_notifications/get.json");
    body.unreads[0].read_at = null;
    const read = structuredClone(body.unreads[0]);
    read.read_at = "2026-01-02T00:00:00Z";
    read.unread_at = null;
    read.creator.attachable_sgid = null;
    body.reads = [read];
    const result = validateResponse("GetMyNotifications", body);
    expect(result.errors).toEqual([]);
  });

  it("GetProjectTimeline: an event with no target and no summary excerpt", () => {
    const result = validateResponse("GetProjectTimeline", [
      { id: 1, kind: "todo_created", target: null, summary_excerpt: null },
    ]);
    expect(result.errors).toEqual([]);
  });

  it("ListRecordings: a door with no description", () => {
    const recording = sharedFixture("recordings/list.json")[0];
    recording.type = "Door";
    recording.description = null;
    const result = validateResponse("ListRecordings", [recording]);
    expect(result.errors).toEqual([]);
  });
});
