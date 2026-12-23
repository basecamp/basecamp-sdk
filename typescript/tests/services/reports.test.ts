/**
 * Tests for the ReportsService and TimesheetsService (generated from OpenAPI spec)
 *
 * Note: In generated services, timesheet operations moved from ReportsService
 * to a dedicated TimesheetsService:
 * - reports.timesheet() -> timesheets.report()
 * - reports.projectTimesheet() -> timesheets.forProject()
 * - reports.recordingTimesheet() -> timesheets.forRecording()
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { readFileSync } from "node:fs";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

describe("TimesheetsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("report", () => {
    it("should return account-wide timesheet entries", async () => {
      const mockEntries = [
        {
          id: 1,
          date: "2024-01-15",
          hours: "4.5",
          description: "Development work",
          creator: { id: 100, name: "John Doe" },
        },
        {
          id: 2,
          date: "2024-01-16",
          hours: "8.0",
          description: "Code review",
          creator: { id: 101, name: "Jane Smith" },
        },
      ];

      server.use(
        http.get(`${BASE_URL}/reports/timesheet.json`, () => {
          return HttpResponse.json(mockEntries);
        })
      );

      const entries = await client.timesheets.report();
      expect(entries).toHaveLength(2);
      expect(entries[0]!.hours).toBe("4.5");
      expect(entries[1]!.date).toBe("2024-01-16");
    });

    // bc3's Reports::TimesheetsController reads start_date/end_date and
    // permit(bucket_ids: [], people_ids: []); it never read from/to/person_id.
    it("should send the date range and filters under the names bc3 reads", async () => {
      let captured: URL | undefined;
      server.use(
        http.get(`${BASE_URL}/reports/timesheet.json`, ({ request }) => {
          captured = new URL(request.url);
          return HttpResponse.json([]);
        })
      );

      const entries = await client.timesheets.report({
        startDate: "2024-01-01",
        endDate: "2024-01-31",
        peopleIds: [7, 8],
        bucketIds: [100, 101],
      });
      expect(entries).toHaveLength(0);
      const params = captured!.searchParams;
      expect(params.get("start_date")).toBe("2024-01-01");
      expect(params.get("end_date")).toBe("2024-01-31");
      expect(params.getAll("people_ids[]")).toEqual(["7", "8"]);
      expect(params.getAll("bucket_ids[]")).toEqual(["100", "101"]);
      for (const phantom of ["from", "to", "person_id", "people_ids", "bucket_ids"]) {
        expect(params.has(phantom)).toBe(false);
      }
    });

    it("should surface a 400 for a start date without an end date", async () => {
      let query: string | undefined;
      server.use(
        http.get(`${BASE_URL}/reports/timesheet.json`, ({ request }) => {
          query = new URL(request.url).search;
          return new HttpResponse(null, { status: 400 });
        })
      );

      await expect(client.timesheets.report({ startDate: "2024-01-01" })).rejects.toMatchObject({
        httpStatus: 400,
      });
      expect(query).toBe("?start_date=2024-01-01");
    });
  });

  describe("forProject", () => {
    it("should return timesheet entries for a specific project", async () => {
      const mockEntries = [
        {
          id: 1,
          date: "2024-01-15",
          hours: "2.0",
          bucket: { id: 123, name: "Project X" },
        },
      ];

      server.use(
        http.get(`${BASE_URL}/projects/456/timesheet.json`, () => {
          return HttpResponse.json(mockEntries);
        })
      );

      const entries = await client.timesheets.forProject(456);
      expect(entries).toHaveLength(1);
      expect(entries[0]!.hours).toBe("2.0");
    });
  });

  describe("forRecording", () => {
    it("should return timesheet entries for a specific recording", async () => {
      const recordingId = 11111;
      const mockEntries = [
        {
          id: 1,
          date: "2024-01-20",
          hours: "1.5",
          parent: { id: recordingId, title: "Important Task" },
        },
      ];

      server.use(
        http.get(
          `${BASE_URL}/recordings/${recordingId}/timesheet.json`,
          () => {
            return HttpResponse.json(mockEntries);
          }
        )
      );

      const entries = await client.timesheets.forRecording(recordingId);
      expect(entries).toHaveLength(1);
      expect(entries[0]!.hours).toBe("1.5");
    });
  });
});

/**
 * `GetUpcomingSchedule` renders BC3's reduced calendar partials
 * (`app/views/api/schedules/calendar/`), not the per-resource ones. Until #635
 * the spec declared the shared `ScheduleEntry` and a half-modelled `Assignable`
 * instead, which in TypeScript was a compile-time lie rather than a throw:
 * `title` typed non-optional and arrived `undefined`, while `content`,
 * `recurring`, `completed`, `repeating`, `completion_url` and `comments_count`
 * were unreachable through the types.
 *
 * The body here is the shared fixture, which
 * `make check-fixture-coverage` validates against the generated schema.
 */
describe("ReportsService.upcoming", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const fixture = JSON.parse(
    readFileSync(
      new URL("../../../spec/fixtures/schedules/upcoming.json", import.meta.url),
      "utf8",
    ),
  );

  it("types and returns the reduced calendar projection", async () => {
    let seenUrl = "";
    server.use(
      http.get(`${BASE_URL}/reports/schedules/upcoming.json`, ({ request }) => {
        seenUrl = request.url;
        return HttpResponse.json(fixture);
      }),
    );

    const result = await client.reports.upcoming("2026-06-01", "2026-06-30");

    // Both bounds are required, so they are positional parameters rather than an
    // options bag and always reach the query string.
    expect(seenUrl).toContain("window_starts_on=2026-06-01");
    expect(seenUrl).toContain("window_ends_on=2026-06-30");

    const entry = result.schedule_entries[0]!;
    expect(entry.summary).toBe("Team Meeting");
    // Emitted only by the calendar partial, and the flag that separates the two
    // entry arrays.
    expect(entry.recurring).toBe(false);
    // Optional: a server without BC3 #14912 omits it.
    expect(entry.highlighted).toBe(true);
    // id + name only — no `type`, which is what broke a strict decode against
    // TodoBucket.
    expect(entry.bucket).toEqual({ id: 2085958499, name: "The Leto Laptop" });
    // The schedule the entry is filed under, id + title: what tells apart the
    // entries of a project's two schedules.
    expect(entry.parent).toEqual({ id: 1069479338, title: "Schedule" });
    expect(entry.creator.avatar_url).toBeTruthy();

    const occurrence = result.recurring_schedule_entry_occurrences[0]!;
    expect(occurrence.recurring).toBe(true);
    expect(occurrence.all_day).toBe(true);
    expect(occurrence.highlighted).toBe(false);
    // An all-day entry reads back as a bare date, not a timestamp.
    expect(occurrence.starts_at).toBe("2026-06-08");

    // BC3 spells the item text `content`. The retired schema declared `title`.
    const [todo, card] = result.assignables;
    expect(todo!.content).toBe("Ship the hardware");
    expect(todo!.type).toBe("todo");
    expect(todo!.parent.title).toBe("Launch: Hardware");
    expect(todo!.completed).toBe(true);
    expect(todo!.completion?.creator.name).toBe("Steve Marsh");

    // Kanban::Card and Step both define starts_on as a literal nil to duck-type
    // Todo, and the partial reads it unconditionally.
    expect(card!.starts_on).toBeNull();
    expect(card!.due_on).toBeNull();
    // The partial's one conditional key: absent, not null.
    expect(card!.completion).toBeUndefined();
    // Non-to-dos get a `_path` helper, which emits no host.
    expect(card!.completion_url).toBe("/999/buckets/2085958499/steps/1069479526/completions.json");
  });

  it("decodes an empty window as three empty arrays", async () => {
    server.use(
      http.get(`${BASE_URL}/reports/schedules/upcoming.json`, () =>
        HttpResponse.json({
          schedule_entries: [],
          recurring_schedule_entry_occurrences: [],
          assignables: [],
        }),
      ),
    );

    const result = await client.reports.upcoming("2026-01-01", "2026-01-31");

    expect(result.schedule_entries).toEqual([]);
    expect(result.recurring_schedule_entry_occurrences).toEqual([]);
    expect(result.assignables).toEqual([]);
  });
});

describe("ReportsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("overdue", () => {
    it("should fetch only the page asked for, without following the next link", async () => {
      const requests: string[] = [];
      server.use(
        http.get(`${BASE_URL}/reports/todos/overdue.json`, ({ request }) => {
          requests.push(new URL(request.url).search);
          return HttpResponse.json(
            {
              under_a_week_late: [{ id: 16 }],
              over_a_week_late: [],
              over_a_month_late: [],
              over_three_months_late: [],
            },
            { headers: { Link: `<${BASE_URL}/reports/todos/overdue.json?page=3>; rel="next"` } }
          );
        })
      );

      const report = await client.reports.overdue({ page: 2 });
      expect(requests).toEqual(["?page=2"]);
      expect(report.under_a_week_late![0]!.id).toBe(16);
    });
  });
});

// The current user's own upcoming schedule: the same three arrays, in the same
// reduced calendar shapes, as ReportsService.upcoming.
describe("ReportsService.myUpcomingSchedule", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const fixture = JSON.parse(
    readFileSync(
      new URL("../../../spec/fixtures/schedules/upcoming.json", import.meta.url),
      "utf8",
    ),
  );

  it("sends both window bounds and returns the calendar projection", async () => {
    let seen: URL | undefined;
    server.use(
      http.get(`${BASE_URL}/my/schedules/upcoming.json`, ({ request }) => {
        seen = new URL(request.url);
        return HttpResponse.json(fixture);
      }),
    );

    const result = await client.reports.myUpcomingSchedule("2026-06-01", "2026-06-30");

    expect(Object.fromEntries(seen!.searchParams)).toEqual({
      window_starts_on: "2026-06-01",
      window_ends_on: "2026-06-30",
    });
    expect(result.schedule_entries[0]!.summary).toBe("Team Meeting");
    expect(result.recurring_schedule_entry_occurrences[0]!.starts_at).toBe("2026-06-08");
    expect(result.assignables[0]!.content).toBe("Ship the hardware");
  });

  it("sends time_zone when given, alongside the window", async () => {
    const seen: URL[] = [];
    server.use(
      http.get(`${BASE_URL}/my/schedules/upcoming.json`, ({ request }) => {
        seen.push(new URL(request.url));
        return HttpResponse.json(fixture);
      }),
      http.get(`${BASE_URL}/reports/schedules/upcoming.json`, ({ request }) => {
        seen.push(new URL(request.url));
        return HttpResponse.json(fixture);
      }),
    );

    await client.reports.myUpcomingSchedule("2026-06-01", "2026-06-30", { timeZone: "America/Los_Angeles" });
    await client.reports.upcoming("2026-06-01", "2026-06-30", { timeZone: "Europe/Berlin" });

    expect(seen.map((url) => Object.fromEntries(url.searchParams))).toEqual([
      { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30", time_zone: "America/Los_Angeles" },
      { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30", time_zone: "Europe/Berlin" },
    ]);
  });

  it("throws validation for a malformed window (BC3's 400)", async () => {
    server.use(
      http.get(`${BASE_URL}/my/schedules/upcoming.json`, () => new HttpResponse(null, { status: 400 })),
    );

    const err = await client.reports.myUpcomingSchedule("not-a-date", "2026-06-30").catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("validation");
  });
});

describe("ReportsService.progress", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  it("sends the date and both filters as bc3 reads them", async () => {
    let query: URLSearchParams | undefined;
    server.use(
      http.get(`${BASE_URL}/reports/progress.json`, ({ request }) => {
        query = new URL(request.url).searchParams;
        return HttpResponse.json([]);
      }),
    );

    await client.reports.progress({
      date: "2026-08-30",
      projectIds: [27, 45144734],
      peopleIds: [49285301],
      filter: "everything",
      page: 2,
    });

    expect(query?.get("date")).toBe("2026-08-30");
    expect(query?.getAll("project_ids[]")).toEqual(["27", "45144734"]);
    expect(query?.getAll("people_ids[]")).toEqual(["49285301"]);
    expect(query?.get("filter")).toBe("everything");
    expect(query?.get("page")).toBe("2");
    expect(query?.has("project_ids")).toBe(false);
    expect(query?.has("people_ids")).toBe(false);
  });

  it("sends a range of days", async () => {
    const queries: string[] = [];
    server.use(
      http.get(`${BASE_URL}/reports/progress.json`, ({ request }) => {
        queries.push(new URL(request.url).search);
        return HttpResponse.json([]);
      }),
    );

    const range = { since: "2026-08-01", until: "2026-08-30" };
    await client.reports.progress(range);
    await client.reports.progressPage(range);
    await client.reports.progress({ since: "2026-08-01" });

    expect(queries).toEqual([
      "?since=2026-08-01&until=2026-08-30",
      "?since=2026-08-01&until=2026-08-30",
      "?since=2026-08-01",
    ]);
  });

  it("sends no query when unfiltered", async () => {
    let search: string | undefined;
    server.use(
      http.get(`${BASE_URL}/reports/progress.json`, ({ request }) => {
        search = new URL(request.url).search;
        return HttpResponse.json([]);
      }),
    );

    await client.reports.progress();

    expect(search).toBe("");
  });
});
