/**
 * Open enums and dates (SPEC.md §10, Open Enums and Date/Time Fields).
 *
 * Expectations come from openapi.json, never from the generated constants, so a
 * generator that dropped a value or spelled two values as one key fails here.
 * Values stay the strings a read returns: an unknown one reads and re-sends as
 * sent, and dates are never parsed.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { readFileSync } from "fs";
import { resolve } from "path";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient, type BasecampClient } from "../src/index.js";
import * as enums from "../src/generated/enums.js";
import * as root from "../src/index.js";
import { enumKey } from "../scripts/patch-open-enums.js";
import { collapseOpenEnums } from "../scripts/open-enum-collapse.js";

const BASE_URL = "https://3.basecampapi.com/12345";
// Through the generators' collapse: openapi.json writes each as anyOf [known, string].
const openapi = collapseOpenEnums(JSON.parse(readFileSync(resolve(__dirname, "../../openapi.json"), "utf-8")));
const schemas: Record<string, { enum?: string[] }> = openapi.components.schemas;
const specEnums = Object.entries(schemas).filter(([, s]) => Array.isArray(s.enum)) as [string, { enum: string[] }][];
const schemaDts = readFileSync(resolve(__dirname, "../src/generated/schema.d.ts"), "utf-8");

describe("open enum constants", () => {
  it("covers the fourteen open enums the spec declares", () => {
    expect(specEnums.map(([name]) => name).sort()).toEqual([
      "AdmissionsPolicy",
      "DevicePlatform",
      "EmbedStatus",
      "FilingStatus",
      "FirstWeekDay",
      "GoogleDocumentType",
      "NotificationSettingsState",
      "ProjectConstructionStatus",
      "ProjectPurpose",
      "ProjectStatus",
      "RecordingStatus",
      "RecordingType",
      "RecurrenceFrequency",
      "TemplateAnchorKind",
    ]);
    expect(schemas.RecordingType!.enum).toHaveLength(65);
  });

  it.each(specEnums)("%s: one distinct key per spec value, exported from the package root", (name, schema) => {
    const constants = (enums as Record<string, Record<string, string>>)[name]!;
    expect(Object.values(constants)).toEqual(schema.enum);
    expect(new Set(Object.keys(constants)).size).toBe(schema.enum.length);
    for (const [key, value] of Object.entries(constants)) {
      expect(key).toMatch(/^[A-Z][A-Za-z0-9]*$/);
      expect(enumKey(value)).toBe(key);
    }
    expect((root as Record<string, unknown>)[name]).toBe(constants);
  });

  it.each(specEnums)("%s: schema.d.ts widens the union with (string & {})", (name, schema) => {
    const union = schema.enum.map((v) => JSON.stringify(v)).join(" | ");
    expect(schemaDts).toContain(`        ${name}: ${union} | (string & {});\n`);
    expect(schemaDts).not.toContain(`        ${name}: ${union};\n`);
  });

  it("spells awkward values as readable keys", () => {
    expect(enums.RecordingType.KanbanCard).toBe("Kanban::Card");
    expect(enums.RecordingType.ChatLinesText).toBe("Chat::Lines::Text");
    expect(enums.RecordingType.ChatLinesRichText).toBe("Chat::Lines::RichText");
    expect(enums.RecordingType.ClientApprovalResponse).toBe("Client::Approval::Response");
    expect(enums.ProjectPurpose.CompanyHq).toBe("company_hq");
    expect(enums.EmbedStatus.NotFound).toBe("not_found");
    expect(enumKey("2fa")).toBe("V2fa");
  });
});

describe("typed values on the wire", () => {
  let client: BasecampClient;
  const project = {
    id: 42,
    name: "Typed",
    status: "incinerated",
    purpose: "guide",
    start_date: "2024-02-29",
    end_date: "2024-12-31",
    created_at: "2022-10-28T08:23:58.169+05:30",
    updated_at: "2022-11-22T17:56:27Z",
    url: `${BASE_URL}/projects/42.json`,
    app_url: "https://3.basecamp.com/12345/projects/42",
  };

  beforeEach(() => {
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
  });

  it("reads an unknown value and dates as sent, and re-encodes them unchanged", async () => {
    server.use(http.get(`${BASE_URL}/projects/42.json`, () => HttpResponse.json(project)));

    const got = await client.projects.get(42);
    expect(got.status).toBe("incinerated");
    expect(got.purpose).toBe(enums.ProjectPurpose.Guide);
    expect(got.created_at).toBe("2022-10-28T08:23:58.169+05:30");
    expect(JSON.parse(JSON.stringify(got))).toEqual(project);
  });

  it("reads an unknown recording type and a known namespaced parent type", async () => {
    const body = { id: 7, type: "Kanban::Future", status: "copying", parent: { id: 8, type: "Chat::Lines::Text" } };
    server.use(http.get(`${BASE_URL}/recordings/7.json`, () => HttpResponse.json(body)));

    const got = await client.recordings.get(7);
    expect(got.type).toBe("Kanban::Future");
    expect(got.status).toBe(enums.RecordingStatus.Copying);
    expect(got.parent?.type).toBe(enums.RecordingType.ChatLinesText);
  });

  it("reads an unknown status and type on the line a campfire reply quotes", async () => {
    const body = JSON.parse(
      readFileSync(resolve(__dirname, "../../spec/fixtures/campfires/reply_line_unknown_original.json"), "utf-8")
    );
    server.use(http.get(`${BASE_URL}/chats/42/lines/1069479351.json`, () => HttpResponse.json(body)));

    const got = await client.campfires.getLine(42, 1069479351);
    expect(got.original?.status).toBe("frozen");
    expect(got.original?.type).toBe("Chat::Lines::Poll");
    expect(Object.values(enums.RecordingStatus)).not.toContain(got.original?.status);
    expect(Object.values(enums.RecordingType)).not.toContain(got.original?.type);
    expect(JSON.parse(JSON.stringify(got))).toEqual(body);
  });

  it("reads an unknown recurrence frequency as sent", async () => {
    const body = {
      id: 4101,
      recurrence_schedule: {
        frequency: "every_fortnight", days: null, hour: 9, minute: 30, week_instance: null,
        week_interval: null, month_interval: null, start_date: "2026-01-05", end_date: null, duration: null,
      },
    };
    server.use(http.get(`${BASE_URL}/schedule_entries/4101/occurrences/2026-01-05.json`, () => HttpResponse.json(body)));

    const got = await client.schedules.getEntryOccurrence(4101, "2026-01-05");
    expect(got.recurrence_schedule?.frequency).toBe("every_fortnight");
    expect(Object.values(enums.RecurrenceFrequency)).not.toContain(got.recurrence_schedule?.frequency);
    expect(Object.values(enums.RecurrenceFrequency)).toContain("every_weekday");
  });

  it.each([
    [enums.ProjectPurpose.CompanyHq, "company_hq"],
    ["future_purpose", "future_purpose"],
  ])("sends purpose %s as the raw string", async (purpose, wire) => {
    let sent: Record<string, unknown> | undefined;
    server.use(
      http.post(`${BASE_URL}/projects.json`, async ({ request }) => {
        sent = (await request.json()) as Record<string, unknown>;
        return HttpResponse.json(project, { status: 201 });
      })
    );

    await client.projects.create({ name: "Typed", purpose, admissions: enums.AdmissionsPolicy.Team });
    expect(sent?.purpose).toBe(wire);
    expect(sent?.admissions).toBe("team");
  });
});
