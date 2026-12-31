/**
 * Tests for the Schedules service.
 *
 * Notes:
 * - Client-side checks: createEntry() rejects a missing summary, startsAt, or
 *   endsAt; the API validates the rest
 * - No domain-specific trashEntry() (use recordings.trash())
 * - The entry write surface is a triad: `replaceEntry` is the generated PUT of
 *   the whole writable state (an unset summary, description or all-day flag is
 *   sent cleared), `updateEntry` is one PUT of the fields set, and `editEntry`
 *   is a GET and a PUT of the fields its callback assigned
 *   (`services/schedules-extensions.ts`). Basecamp keeps every field an update
 *   leaves out (bc3#15113). The request's `url` is the join link, read back as
 *   `join_url`, never the response's `url` (the entry's own API URL).
 */
import { describe, it, expect, vi, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import type { JsonBodyType } from "msw";
import { server } from "../setup.js";
import type { SchedulesService } from "../../src/services/schedules-extensions.js";
import { BasecampError } from "../../src/errors.js";
import { createBasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

/**
 * A GET-shaped ScheduleEntry carrying every field the triad reads.
 *
 * `url` and `join_url` are deliberately different values: `url` is the entry's
 * own Basecamp API URL and must never reach the request's `url` member, which
 * is the join link.
 */
const sampleEntry = (id = 4101, overrides: Record<string, unknown> = {}) => ({
  id,
  status: "active",
  type: "Schedule::Entry",
  title: "Team Meeting",
  url: `https://3.basecampapi.com/12345/buckets/1/schedule_entries/${id}.json`,
  app_url: `https://3.basecamp.com/12345/buckets/1/schedule_entries/${id}`,
  summary: "Team Meeting",
  description: "<div>Agenda in the doc.</div>",
  description_attachments: [],
  all_day: false,
  starts_at: "2026-06-05T06:00:00Z",
  ends_at: "2026-06-05T08:30:00Z",
  join_url: "https://meet.example.com/team",
  highlighted: true,
  participants: [
    { id: 1049715914, name: "Victor Cooper" },
    { id: 1049715915, name: "Annie Bryan" },
  ],
  ...overrides,
});

describe("SchedulesService", () => {
  let service: SchedulesService;

  beforeEach(() => {
    vi.clearAllMocks();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
    });
    service = client.schedules;
  });

  describe("get", () => {
    it("should return a schedule by ID", async () => {
      const schedule = {
        id: 4001,
        title: "Schedule",
        status: "active",
        include_due_assignments: true,
        entries_count: 15,
      };

      server.use(
        http.get(`${BASE_URL}/schedules/4001.json`, () => {
          return HttpResponse.json(schedule);
        }),
      );

      const result = await service.get(4001);

      expect(result.id).toBe(4001);
      expect(result.title).toBe("Schedule");
      expect(result.include_due_assignments).toBe(true);
    });

    it("should throw not_found error for 404 response", async () => {
      server.use(
        http.get(`${BASE_URL}/schedules/9999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.get(9999)).rejects.toThrow(BasecampError);

      try {
        await service.get(9999);
      } catch (err) {
        expect((err as BasecampError).code).toBe("not_found");
      }
    });
  });

  describe("listEntries", () => {
    it("should return schedule entries", async () => {
      const entries = [
        {
          id: 4101,
          summary: "Team Meeting",
          starts_at: "2024-12-15T09:00:00Z",
          description_attachments: [],
        },
        {
          id: 4102,
          summary: "Project Review",
          starts_at: "2024-12-16T14:00:00Z",
          description_attachments: [],
        },
      ];

      server.use(
        http.get(`${BASE_URL}/schedules/4001/entries.json`, () => {
          return HttpResponse.json(entries);
        }),
      );

      const result = await service.listEntries(4001);

      expect(result).toHaveLength(2);
      expect(result[0].summary).toBe("Team Meeting");
      expect(result[1].summary).toBe("Project Review");
      // The required description_attachments array round-trips through the list.
      expect(result[0].description_attachments).toEqual([]);
    });

    it("should return empty array when no entries", async () => {
      server.use(
        http.get(`${BASE_URL}/schedules/4001/entries.json`, () => {
          return HttpResponse.json([]);
        }),
      );

      const result = await service.listEntries(4001);

      expect(result).toHaveLength(0);
    });
  });

  describe("getEntry", () => {
    it("should return a schedule entry by ID", async () => {
      server.use(
        http.get(`${BASE_URL}/schedule_entries/4101.json`, () => {
          return HttpResponse.json(sampleEntry());
        }),
      );

      const result = await service.getEntry(4101);

      expect(result.id).toBe(4101);
      expect(result.summary).toBe("Team Meeting");
      expect(result.all_day).toBe(false);
      // The join link and the entry's own API URL are separate keys.
      expect(result.join_url).toBe("https://meet.example.com/team");
      expect(result.url).toContain("basecampapi.com");
    });
  });

  describe("createEntry", () => {
    it("should create a new schedule entry", async () => {
      const newEntry = {
        id: 4201,
        summary: "New Event",
        starts_at: "2024-12-20T14:00:00Z",
        ends_at: "2024-12-20T15:00:00Z",
        status: "active",
      };

      server.use(
        http.post(`${BASE_URL}/schedules/4001/entries.json`, () => {
          return HttpResponse.json(newEntry);
        }),
      );

      const result = await service.createEntry(4001, {
        summary: "New Event",
        startsAt: "2024-12-20T14:00:00Z",
        endsAt: "2024-12-20T15:00:00Z",
      });

      expect(result.id).toBe(4201);
      expect(result.summary).toBe("New Event");
    });

    it("sends the recurrence and recurs_until in the request body", async () => {
      const captured: { body?: Record<string, unknown> } = {};
      server.use(
        http.post(`${BASE_URL}/schedules/4001/entries.json`, async ({ request }) => {
          captured.body = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json({ id: 4203, summary: "Monthly review" }, { status: 201 });
        }),
      );

      await service.createEntry(4001, {
        summary: "Monthly review",
        startsAt: "2026-01-27T15:00:00Z",
        endsAt: "2026-01-27T16:00:00Z",
        recurrenceSchedule: { frequency: "every_month", week_instance: -1 },
        recursUntil: "2026-12-31",
      });

      expect(captured.body?.recurrence_schedule).toEqual({ frequency: "every_month", week_instance: -1 });
      expect(captured.body?.recurs_until).toBe("2026-12-31");
    });

    it("sends time_zone_name as given, and omits it when unset", async () => {
      const bodies: Record<string, unknown>[] = [];
      server.use(
        http.post(`${BASE_URL}/schedules/4001/entries.json`, async ({ request }) => {
          bodies.push((await request.json()) as Record<string, unknown>);
          return HttpResponse.json({ id: 4203, summary: "Standup" });
        }),
      );

      await service.createEntry(4001, {
        summary: "Standup",
        startsAt: "2026-03-02T15:00:00Z",
        endsAt: "2026-03-02T15:15:00Z",
        recurrenceSchedule: { frequency: "every_week" },
        timeZoneName: "America/Chicago",
      });
      await service.createEntry(4001, {
        summary: "Standup",
        startsAt: "2026-03-02T15:00:00Z",
        endsAt: "2026-03-02T15:15:00Z",
      });

      expect(bodies[0]?.time_zone_name).toBe("America/Chicago");
      expect(bodies[1]).not.toHaveProperty("time_zone_name");
    });

    it("should pass subscriptions in request body", async () => {
      server.use(
        http.post(
          `${BASE_URL}/schedules/4001/entries.json`,
          async ({ request }) => {
            const body = (await request.json()) as Record<string, unknown>;
            expect(body.subscriptions).toEqual([111, 222]);
            return HttpResponse.json({ id: 4202, summary: "Test" });
          },
        ),
      );

      const result = await service.createEntry(4001, {
        summary: "Quiet Event",
        startsAt: "2024-12-20T14:00:00Z",
        endsAt: "2024-12-20T15:00:00Z",
        subscriptions: [111, 222],
      });
      expect(result.id).toBe(4202);
    });

    it("should send all fields in request body", async () => {
      // Held in an object, not a `let`: control-flow analysis cannot see the
      // assignment inside the handler closure, so a `let ... = null` binding
      // narrows to `null` and every field read below becomes `never`. The
      // optional chaining still makes an unrun handler fail the assertions.
      const captured: { body?: Record<string, unknown> } = {};

      server.use(
        http.post(
          `${BASE_URL}/schedules/4001/entries.json`,
          async ({ request }) => {
            captured.body = (await request.json()) as Record<string, unknown>;
            return HttpResponse.json({ id: 1, summary: "Test" });
          },
        ),
      );

      await service.createEntry(4001, {
        summary: "Test Event",
        startsAt: "2024-12-20T14:00:00Z",
        endsAt: "2024-12-20T15:00:00Z",
        description: "<p>Description</p>",
        participantIds: [1001, 1002],
        allDay: true,
        notify: true,
      });

      expect(captured.body?.summary).toBe("Test Event");
      expect(captured.body?.starts_at).toBe("2024-12-20T14:00:00Z");
      expect(captured.body?.ends_at).toBe("2024-12-20T15:00:00Z");
      expect(captured.body?.description).toBe("<p>Description</p>");
      expect(captured.body?.participant_ids).toEqual([1001, 1002]);
      expect(captured.body?.all_day).toBe(true);
      expect(captured.body?.notify).toBe(true);
    });

    // Client-side validation short-circuits before any HTTP call. No MSW handler
    // is registered here, so a leaked request fails via onUnhandledRequest: "error".
    it("rejects a missing summary, startsAt, or endsAt", async () => {
      await expect(
        service.createEntry(1, { summary: "", startsAt: "2026-01-01T09:00:00Z", endsAt: "2026-01-01T10:00:00Z" })
      ).rejects.toMatchObject({ code: "validation", message: "Summary is required" });
      await expect(
        service.createEntry(1, { summary: "Standup", startsAt: "", endsAt: "2026-01-01T10:00:00Z" })
      ).rejects.toMatchObject({ code: "validation", message: "Starts at is required" });
      await expect(
        service.createEntry(1, { summary: "Standup", startsAt: "2026-01-01T09:00:00Z", endsAt: "" })
      ).rejects.toMatchObject({ code: "validation", message: "Ends at is required" });
    });
  });

  describe("replaceEntry", () => {
    it("sends unset fields cleared and leaves unaddressed carve-outs off, with no GET", async () => {
      const requests: string[] = [];
      let putBody: Record<string, unknown> = {};

      server.use(
        http.get(`${BASE_URL}/schedule_entries/4101.json`, () => {
          requests.push("GET");
          return HttpResponse.json(sampleEntry());
        }),
        http.put(`${BASE_URL}/schedule_entries/4101.json`, async ({ request }) => {
          requests.push("PUT");
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleEntry());
        }),
      );

      const result = await service.replaceEntry(4101, {
        summary: "Team Meeting",
        startsAt: "2026-06-05T06:00:00Z",
        endsAt: "2026-06-05T08:30:00Z",
      });

      expect(result.id).toBe(4101);
      // replace is the deliberate overwrite — it reads nothing first.
      expect(requests).toEqual(["PUT"]);
      expect(putBody.summary).toBe("Team Meeting");
      // Unaddressed carve-outs never appear: BC3 preserves them, and a body
      // that named them with null/[]/false would clear what it is holding.
      expect(putBody).not.toHaveProperty("participant_ids");
      expect(putBody).not.toHaveProperty("url");
      expect(putBody).not.toHaveProperty("highlighted");
      expect(putBody).not.toHaveProperty("notify");
      // The unaddressed full-state fields are sent cleared (explicitClears), so
      // the replace clears them whether or not the server clears what a body
      // omits. That is the whole reason `updateEntry`/`editEntry` exist.
      expect(putBody).toEqual({
        summary: "Team Meeting",
        starts_at: "2026-06-05T06:00:00Z",
        ends_at: "2026-06-05T08:30:00Z",
        description: "",
        all_day: false,
      });
    });

    it("sends an unset summary as empty, and a caller's all_day true and description over the fill", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.put(`${BASE_URL}/schedule_entries/4101.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleEntry());
        }),
      );

      await service.replaceEntry(4101, { startsAt: "2026-06-05", endsAt: "2026-06-05" });
      expect(putBody).toEqual({ summary: "", starts_at: "2026-06-05", ends_at: "2026-06-05", description: "", all_day: false });

      await service.replaceEntry(4101, {
        summary: "Offsite",
        startsAt: "2026-06-05",
        endsAt: "2026-06-05",
        description: "<p>d</p>",
        allDay: true,
      });
      expect(putBody).toEqual({
        summary: "Offsite",
        starts_at: "2026-06-05",
        ends_at: "2026-06-05",
        description: "<p>d</p>",
        all_day: true,
      });
    });

    it("sends explicitly empty carve-outs", async () => {
      let putBody: Record<string, unknown> = {};

      server.use(
        http.put(`${BASE_URL}/schedule_entries/4101.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleEntry());
        }),
      );

      await service.replaceEntry(4101, {
        summary: "Team Meeting",
        startsAt: "2026-06-05T06:00:00Z",
        endsAt: "2026-06-05T08:30:00Z",
        participantIds: [],
        url: "",
        highlighted: false,
      });

      expect(putBody.participant_ids).toEqual([]);
      expect(putBody.url).toBe("");
      expect(putBody.highlighted).toBe(false);
    });

    it("rejects a missing startsAt or endsAt", async () => {
      await expect(
        service.replaceEntry(4101, { startsAt: "", endsAt: "2026-06-05T08:30:00Z" })
      ).rejects.toMatchObject({ code: "validation", message: "Starts at is required" });
      await expect(
        service.replaceEntry(4101, { startsAt: "2026-06-05T06:00:00Z", endsAt: "" })
      ).rejects.toMatchObject({ code: "validation", message: "Ends at is required" });
    });

    it("surfaces a 404 as BasecampError", async () => {
      server.use(
        http.put(`${BASE_URL}/schedule_entries/9999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(
        service.replaceEntry(9999, {
          startsAt: "2026-06-05T06:00:00Z",
          endsAt: "2026-06-05T08:30:00Z",
        }),
      ).rejects.toThrow(BasecampError);
    });
  });

  // updateEntry and editEntry go through the generated protected
  // replaceEntryPartial, which sends exactly the members it is given. Basecamp
  // keeps every field an update leaves out (bc3#15113).
  function capture(entry: Record<string, unknown> = sampleEntry()) {
    const requests: string[] = [];
    const bodies: Record<string, unknown>[] = [];
    server.use(
      http.get(`${BASE_URL}/schedule_entries/4101.json`, () => {
        requests.push("GET");
        return HttpResponse.json(entry as JsonBodyType);
      }),
      http.put(`${BASE_URL}/schedule_entries/4101.json`, async ({ request }) => {
        requests.push("PUT");
        bodies.push((await request.json()) as Record<string, unknown>);
        return HttpResponse.json(entry as JsonBodyType);
      }),
    );
    return { requests, bodies };
  }

  describe("updateEntry", () => {
    it("reads the entry, then sends one PUT of exactly the fields set", async () => {
      const { requests, bodies } = capture();
      const entry = await service.updateEntry(4101, { summary: "Team Meeting & Kickoff" });
      expect(entry.id).toBe(4101);
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ summary: "Team Meeting & Kickoff" }]);
    });

    it("sends explicit empties as clears", async () => {
      const { bodies } = capture();
      await service.updateEntry(4101, { url: "", highlighted: false, participantIds: [], description: "" });
      expect(bodies).toEqual([{ url: "", highlighted: false, participant_ids: [], description: "" }]);
    });

    it("sends an all-day entry's bare dates verbatim", async () => {
      const { bodies } = capture();
      await service.updateEntry(4101, { startsAt: "2026-06-05", endsAt: "2026-06-06", allDay: true });
      expect(bodies).toEqual([{ starts_at: "2026-06-05", ends_at: "2026-06-06", all_day: true }]);
    });

    it("sends notify only when true", async () => {
      const { bodies } = capture();
      await service.updateEntry(4101, { summary: "a", notify: true });
      await service.updateEntry(4101, { summary: "b", notify: false });
      expect(bodies).toEqual([{ summary: "a", notify: true }, { summary: "b" }]);
    });

    it("sends a request that sets nothing as an empty body, and null as unset", async () => {
      const { bodies } = capture();
      await service.updateEntry(4101, {});
      await service.updateEntry(4101, { summary: null, url: null } as never);
      expect(bodies).toEqual([{}, {}]);
    });

    it("hooks observe the wire operations GetScheduleEntry then ReplaceScheduleEntry", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.schedules.updateEntry(4101, { summary: "observed" });
      expect(operations).toEqual(["GetScheduleEntry", "ReplaceScheduleEntry"]);
    });
  });

  describe("editEntry", () => {
    it("seeds the callback from the read (url from join_url) and PUTs only the fields it assigned", async () => {
      const { requests, bodies } = capture();
      let seen: unknown;
      await service.editEntry(4101, (e) => {
        seen = { ...e };
        e.summary = `🚨 ${e.summary}`;
      });
      expect(seen).toEqual({
        summary: "Team Meeting",
        startsAt: "2026-06-05T06:00:00Z",
        endsAt: "2026-06-05T08:30:00Z",
        description: "<div>Agenda in the doc.</div>",
        allDay: false,
        participantIds: [1049715914, 1049715915],
        url: "https://meet.example.com/team",
        highlighted: true,
      });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ summary: "🚨 Team Meeting" }]);
    });

    it("sends a field assigned the value the read returned", async () => {
      const { bodies } = capture();
      await service.editEntry(4101, (e) => {
        e.url = e.url;
        e.highlighted = e.highlighted;
        e.participantIds = e.participantIds;
        e.allDay = e.allDay;
      });
      expect(bodies).toEqual([{
        url: "https://meet.example.com/team",
        highlighted: true,
        participant_ids: [1049715914, 1049715915],
        all_day: false,
      }]);
    });

    it("clears with explicit empties", async () => {
      const { bodies } = capture();
      await service.editEntry(4101, (e) => {
        e.url = "";
        e.highlighted = false;
        e.participantIds = [];
        e.description = "";
      });
      expect(bodies).toEqual([{ url: "", highlighted: false, participant_ids: [], description: "" }]);
    });

    it("sends notify only when assigned true", async () => {
      const { bodies } = capture();
      await service.editEntry(4101, (e) => {
        expect(e.notify).toBeUndefined();
        e.summary = "a";
        e.notify = true;
      });
      await service.editEntry(4101, (e) => {
        e.summary = "b";
        e.notify = false;
      });
      expect(bodies).toEqual([{ summary: "a", notify: true }, { summary: "b" }]);
    });

    it("sends the seeded participants when the callback changes them in place", async () => {
      const { requests, bodies } = capture();
      let seeded: number[] = [];
      await service.editEntry(4101, (e) => {
        seeded = [...e.participantIds];
        e.participantIds.push(7);
      });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ participant_ids: [...seeded, 7] }]);
    });

    it("sends no PUT when the callback assigns only notify, and returns the entry it read", async () => {
      const { requests } = capture();
      for (const notify of [true, false]) {
        const entry = await service.editEntry(4101, (e) => {
          e.notify = notify;
        });
        expect(entry.id).toBe(4101);
      }
      expect(requests).toEqual(["GET", "GET"]);
    });

    it("sends no PUT when the callback assigns nothing, and returns the entry it read", async () => {
      const { requests } = capture();
      const entry = await service.editEntry(4101, (e) => {
        void e.participantIds;
      });
      expect(requests).toEqual(["GET"]);
      expect(entry.summary).toBe("Team Meeting");
    });

    it("aborts without a PUT when the callback throws", async () => {
      const { requests } = capture();
      await expect(
        service.editEntry(4101, (e) => {
          e.summary = "never sent";
          throw new Error("changed my mind");
        }),
      ).rejects.toThrow("changed my mind");
      expect(requests).toEqual(["GET"]);
    });

    it("supports async callbacks", async () => {
      const { bodies } = capture();
      await service.editEntry(4101, async (e) => {
        await Promise.resolve();
        e.endsAt = "2026-06-05T09:00:00Z";
      });
      expect(bodies).toEqual([{ ends_at: "2026-06-05T09:00:00Z" }]);
    });

    it("hooks observe the wire operations GetScheduleEntry then ReplaceScheduleEntry", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.schedules.editEntry(4101, (e) => { e.summary = "observed"; });
      expect(operations).toEqual(["GetScheduleEntry", "ReplaceScheduleEntry"]);
    });
  });
  describe("getEntryOccurrence", () => {
    it("should return a specific occurrence", async () => {
      const entry = {
        id: 4101,
        summary: "Weekly Meeting",
        starts_at: "2024-12-22T09:00:00Z",
        ends_at: "2024-12-22T10:00:00Z",
      };

      server.use(
        http.get(
          `${BASE_URL}/schedule_entries/4101/occurrences/2024-12-22.json`,
          () => {
            return HttpResponse.json(entry);
          },
        ),
      );

      const result = await service.getEntryOccurrence(4101, "2024-12-22");

      expect(result.starts_at).toBe("2024-12-22T09:00:00Z");
    });

  });

  describe("replaceEntryOccurrence", () => {
    const url = `${BASE_URL}/schedule_entries/4101/occurrences/2024-12-22.json`;
    const times = { startsAt: "2024-12-23T09:00:00Z", endsAt: "2024-12-23T10:00:00Z" };

    it("sends the members set and returns the changed entry", async () => {
      let body: unknown;
      server.use(
        http.put(url, async ({ request }) => {
          body = await request.json();
          return HttpResponse.json(sampleEntry(4102));
        }),
      );

      const result = await service.replaceEntryOccurrence(4101, "2024-12-22", {
        ...times,
        summary: "Fortnightly",
        applyEditsToFuture: true,
        recurrenceSchedule: { frequency: "every_other_week" },
      });

      expect(result.id).toBe(4102);
      expect(body).toEqual({
        starts_at: times.startsAt,
        ends_at: times.endsAt,
        summary: "Fortnightly",
        apply_edits_to_future: true,
        recurrence_schedule: { frequency: "every_other_week" },
      });
    });

    // A saved change has already split the series, so it is never sent again.
    it.each([404, 429, 503])("is sent once when Basecamp answers %i", async (status) => {
      let requests = 0;
      server.use(
        http.put(url, () => {
          requests += 1;
          return new HttpResponse(null, { status });
        }),
      );

      await expect(service.replaceEntryOccurrence(4101, "2024-12-22", times)).rejects.toMatchObject({
        httpStatus: status,
      });
      expect(requests).toBe(1);
    });
  });

  // bc3 302s a recurring entry's GET to one of its occurrences, which the
  // default transport follows on the same origin: what the composites read is
  // that occurrence, not the entry, so they refuse it before any PUT.
  describe("a read that is not this entry's own state", () => {
    const recurrence = {
      frequency: "every_week", days: [2], hour: 10, minute: 0,
      week_instance: null, week_interval: null, month_interval: null,
      start_date: "2026-06-02", end_date: null, duration: 3600,
    };
    // bc3 renders the occurrence's own id, with the entry's recurrence.
    const occurrence = sampleEntry(4199, { recurrence_schedule: recurrence });

    function routes(get: () => Response) {
      const seen: string[] = [];
      server.use(
        http.get(`${BASE_URL}/schedule_entries/4101.json`, () => {
          seen.push("GET entry");
          return get();
        }),
        http.get(`${BASE_URL}/schedule_entries/4101/occurrences/20260602.json`, () => {
          seen.push("GET occurrence");
          return HttpResponse.json(occurrence);
        }),
        http.put(/schedule_entries/, () => {
          seen.push("PUT");
          return HttpResponse.json(sampleEntry());
        }),
      );
      return seen;
    }
    const redirected = () =>
      new HttpResponse(null, { status: 302, headers: { Location: `${BASE_URL}/schedule_entries/4101/occurrences/20260602.json` } });

    it("updateEntry refuses a recurring entry, reached through bc3's redirect, as usage before any PUT", async () => {
      const seen = routes(redirected);
      const error = await service.updateEntry(4101, { summary: "x" }).catch((e: unknown) => e);
      expect((error as BasecampError).code).toBe("usage");
      expect((error as BasecampError).message).toContain("recurs;");
      expect((error as BasecampError).message).toContain("updateEntry");
      expect((error as BasecampError).hint).toContain("getEntryOccurrence");
      expect(seen).toEqual(["GET entry", "GET occurrence"]);
    });

    it("refuses an id it cannot establish as this entry's: a string or an array", async () => {
      for (const id of ["4101", [4101]]) {
        for (const write of [() => service.updateEntry(4101, { summary: "x" }), () => service.editEntry(4101, () => {})]) {
          const seen = routes(() => HttpResponse.json({ ...sampleEntry(4101), id }));
          const error = await write().catch((e: unknown) => e);
          expect((error as BasecampError).code).toBe("usage");
          expect(seen).toEqual(["GET entry"]);
        }
      }
    });

    it("editEntry refuses a recurring entry before the callback runs", async () => {
      const seen = routes(() => HttpResponse.json(occurrence));
      let ran = false;
      const error = await service.editEntry(4101, () => { ran = true; }).catch((e: unknown) => e);
      expect((error as BasecampError).code).toBe("usage");
      expect(ran).toBe(false);
      expect(seen).toEqual(["GET entry"]);
    });

    it("both refuse a read that answers for another entry, before any PUT (and before editEntry's callback)", async () => {
      const seen = routes(() => HttpResponse.json(sampleEntry(4102)));
      let ran = false;
      for (const write of [() => service.updateEntry(4101, { summary: "x" }), () => service.editEntry(4101, () => { ran = true; })]) {
        const error = await write().catch((e: unknown) => e);
        expect((error as BasecampError).code).toBe("usage");
        expect((error as BasecampError).hint).toContain("replaceEntry");
      }
      expect(ran).toBe(false);
      expect(seen).toEqual(["GET entry", "GET entry"]);
    });

    it("replaceEntry surfaces the PUT's 302 as api_error, and never sends the PUT to the occurrence", async () => {
      const seen: string[] = [];
      server.use(
        http.put(`${BASE_URL}/schedule_entries/4101.json`, () => {
          seen.push("PUT entry");
          return new HttpResponse(null, {
            status: 302,
            headers: { Location: `${BASE_URL}/schedule_entries/4101/occurrences/20260602.json`, "X-Request-Id": "req-1" },
          });
        }),
        http.all(/occurrences/, () => {
          seen.push("occurrence");
          return HttpResponse.json(occurrence);
        }),
      );
      const error = await service
        .replaceEntry(4101, { summary: "x", startsAt: "2026-06-02T10:00:00Z", endsAt: "2026-06-02T11:00:00Z" })
        .catch((e: unknown) => e);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).httpStatus).toBe(302);
      expect((error as BasecampError).requestId).toBe("req-1");
      expect(seen).toEqual(["PUT entry"]);
    });
  });

  describe("updateSettings", () => {
    it("should update schedule settings", async () => {
      const schedule = {
        id: 4001,
        title: "Schedule",
        include_due_assignments: false,
      };

      server.use(
        http.put(`${BASE_URL}/schedules/4001.json`, () => {
          return HttpResponse.json(schedule);
        }),
      );

      const result = await service.updateSettings(4001, {
        includeDueAssignments: false,
      });

      expect(result.include_due_assignments).toBe(false);
    });

    it("should send include_due_assignments in request body", async () => {
      // Object-held for the same reason as above: a `let ... = null` captured
      // only inside the handler closure narrows to `null`.
      const captured: { body?: { include_due_assignments?: boolean } } = {};

      server.use(
        http.put(`${BASE_URL}/schedules/4001.json`, async ({ request }) => {
          captured.body = (await request.json()) as {
            include_due_assignments?: boolean;
          };
          return HttpResponse.json({ id: 4001, title: "Schedule" });
        }),
      );

      await service.updateSettings(4001, { includeDueAssignments: true });

      expect(captured.body?.include_due_assignments).toBe(true);
    });
  });
});
