/**
 * Tests for the merged upcoming-schedule composites
 * (src/services/reports-extensions.ts; SPEC §18 "Merged Upcoming Schedule").
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { readFileSync } from "node:fs";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import type { OperationInfo } from "../../src/hooks.js";

const BASE_URL = "https://3.basecampapi.com/12345";
const UPCOMING = `${BASE_URL}/reports/schedules/upcoming.json`;
const MY_UPCOMING = `${BASE_URL}/my/schedules/upcoming.json`;

// The shared conformance cases: their bodies carry the ordering edge cases
// (an offset that crosses midnight UTC, a bare date tying a 00:00Z timestamp,
// two occurrences sharing an id, entries that started before the window).
const cases = JSON.parse(
  readFileSync(
    new URL("../../../conformance/tests/upcoming_schedule_merged.json", import.meta.url),
    "utf8",
  ),
) as { operation: string; queryParams?: Record<string, string>; mockResponses: { body: unknown }[] }[];
const mixedBody = cases[0]!.mockResponses[0]!.body;
const myBody = cases[1]!.mockResponses[0]!.body;
// The Los Angeles case: its body orders differently in that zone and in UTC.
const zonedBody = cases.find((c) => c.queryParams?.time_zone === "America/Los_Angeles")!.mockResponses[0]!.body;

function order(entries: { id: number; comments_count?: number }[]): string {
  return entries.map((e) => `${e.id}/${e.comments_count}`).join(",");
}

function entry(id: number, startsAt: string, commentsCount: number): Record<string, unknown> {
  return {
    id,
    starts_at: startsAt,
    comments_count: commentsCount,
    summary: "e",
    recurring: false,
    parent: { id: 2, title: "Schedule" },
  };
}

describe("ReportsService merged upcoming schedule", () => {
  let client: BasecampClient;
  let requests: URL[];

  beforeEach(() => {
    requests = [];
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  function serve(url: string, body: unknown, status = 200): void {
    server.use(
      http.get(url, ({ request }) => {
        requests.push(new URL(request.url));
        return HttpResponse.json(body as Record<string, unknown>, { status });
      }),
    );
  }

  it("upcomingMerged merges both entry arrays in bc3's upcoming-first order with one read", async () => {
    serve(UPCOMING, mixedBody);

    const merged = await client.reports.upcomingMerged("2026-06-01", "2026-06-30");

    expect(requests).toHaveLength(1);
    expect(Object.fromEntries(requests[0]!.searchParams)).toEqual({
      window_starts_on: "2026-06-01",
      window_ends_on: "2026-06-30",
    });
    expect(order(merged.schedule_entries)).toBe("60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2");
    // Assignables are the read's own, in wire order.
    expect(merged.assignables.map((a) => a.id)).toEqual([9002, 9001]);
    // Elements are passed through as decoded, starts_at spelling included.
    expect(merged.schedule_entries[1]!.starts_at).toBe("2026-05-31T23:00:00.000-02:00");
    expect(Object.keys(merged).sort()).toEqual(["assignables", "schedule_entries"]);
  });

  it("myUpcomingScheduleMerged reads the person's own schedule and keeps occurrences sharing an id", async () => {
    serve(MY_UPCOMING, myBody);

    const merged = await client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30");

    expect(requests).toHaveLength(1);
    expect(requests[0]!.pathname).toBe("/12345/my/schedules/upcoming.json");
    expect(Object.fromEntries(requests[0]!.searchParams)).toEqual({
      window_starts_on: "2026-06-01",
      window_ends_on: "2026-06-30",
    });
    expect(order(merged.schedule_entries)).toBe("800/1,800/2");
    expect(merged.assignables).toEqual([]);
  });

  it("breaks a tie on instant and id by position, entries before occurrences", async () => {
    // Same id, same instant: the bare date is midnight UTC. The occurrence is
    // listed first in neither array's order sense, so only key 4 decides.
    serve(UPCOMING, {
      schedule_entries: [entry(5, "2026-06-10", 1)],
      recurring_schedule_entry_occurrences: [entry(5, "2026-06-10T00:00:00Z", 2), entry(4, "2026-06-10T02:00:00+02:00", 3)],
      assignables: [],
    });

    const merged = await client.reports.upcomingMerged("2026-06-01", "2026-06-30");

    // 4 ties both on the instant and wins on id; then 5's entry before its occurrence.
    expect(order(merged.schedule_entries)).toBe("4/3,5/1,5/2");
  });

  it.each(["June 1, 2026", "2026-02-30", "2026-6-1", "2026-06-01T00:00:00Z", ""])(
    "refuses window start %j as usage before any request",
    async (start) => {
      serve(UPCOMING, { schedule_entries: [], recurring_schedule_entry_occurrences: [], assignables: [] });
      serve(MY_UPCOMING, { schedule_entries: [], recurring_schedule_entry_occurrences: [], assignables: [] });

      for (const call of [
        () => client.reports.upcomingMerged(start, "2026-06-30"),
        () => client.reports.myUpcomingScheduleMerged(start, "2026-06-30"),
      ]) {
        const err = await call().catch((e: unknown) => e);
        expect(err).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code).toBe("usage");
      }
      expect(requests).toHaveLength(0);
    },
  );

  it("keeps a zoned date past year 9999 after the window start", async () => {
    serve(UPCOMING, {
      schedule_entries: [
        entry(1, "9999-12-31T23:30:00Z", 1),
        entry(2, "9999-12-15T00:00:00Z", 2),
        entry(3, "9999-11-30T00:00:00Z", 3),
      ],
      recurring_schedule_entry_occurrences: [],
      assignables: [],
    });

    const merged = await client.reports.upcomingMerged("9999-12-01", "9999-12-31", { timeZone: "Asia/Tokyo" });

    // 1 is 10000-01-01 in Tokyo: upcoming, not started before the window like 3.
    expect(order(merged.schedule_entries)).toBe("2/2,1/1,3/3");
  });

  it("reads year 0000 as astronomical, not 1 BC, when a zone is given", async () => {
    serve(UPCOMING, {
      schedule_entries: [entry(1, "0000-06-02", 1), entry(2, "0000-06-01T00:00:00Z", 2), entry(3, "0000-01-01T03:00:00Z", 3)],
      recurring_schedule_entry_occurrences: [],
      assignables: [],
    });

    const utc = await client.reports.upcomingMerged("0000-01-01", "0000-12-31", { timeZone: "UTC" });
    const plain = await client.reports.upcomingMerged("0000-01-01", "0000-12-31");
    // 0000-01-01T03:00Z is -0001-12-31 in Los Angeles: before the window.
    const la = await client.reports.upcomingMerged("0000-01-01", "0000-12-31", { timeZone: "America/Los_Angeles" });

    expect(order(utc.schedule_entries)).toBe("3/3,2/2,1/1");
    expect(order(plain.schedule_entries)).toBe("3/3,2/2,1/1");
    expect(order(la.schedule_entries)).toBe("2/2,1/1,3/3");
  });

  it("keeps a year of 0-99 as written when a zone is given", async () => {
    const body = {
      schedule_entries: [entry(1, "0099-06-02", 1), entry(2, "0099-06-01T00:00:00Z", 2)],
      recurring_schedule_entry_occurrences: [],
      assignables: [],
    };
    serve(UPCOMING, body);

    const zoned = await client.reports.upcomingMerged("0099-06-01", "0099-06-30", { timeZone: "UTC" });
    const plain = await client.reports.upcomingMerged("0099-06-01", "0099-06-30");

    // Date.UTC would read 99 as 1999 and give UTC a century-wide offset.
    expect(order(zoned.schedule_entries)).toBe("2/2,1/1");
    expect(order(plain.schedule_entries)).toBe("2/2,1/1");
  });

  it("keys started-before-window and all-day midnight in the caller's zone, and sends the zone", async () => {
    serve(UPCOMING, zonedBody);
    serve(MY_UPCOMING, zonedBody);

    const zoned = await client.reports.upcomingMerged("2026-06-01", "2026-06-30", {
      timeZone: "America/Los_Angeles",
    });
    const myZoned = await client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", {
      timeZone: "America/Los_Angeles",
    });
    const utc = await client.reports.upcomingMerged("2026-06-01", "2026-06-30");
    const explicitUtc = await client.reports.upcomingMerged("2026-06-01", "2026-06-30", { timeZone: "UTC" });

    // 03:00Z and 06:59Z are May 31 in Los Angeles, so they go last; the all-day
    // June 1 starts at 07:00Z, before 07:30Z; all-day June 2 ties 07:00Z, id decides.
    expect(order(zoned.schedule_entries)).toBe("10/1,11/2,4/4,5/5,12/3,13/6");
    expect(order(myZoned.schedule_entries)).toBe("10/1,11/2,4/4,5/5,12/3,13/6");
    expect(order(utc.schedule_entries)).toBe("10/1,12/3,13/6,11/2,5/5,4/4");
    expect(order(explicitUtc.schedule_entries)).toBe("10/1,12/3,13/6,11/2,5/5,4/4");
    expect(requests).toHaveLength(4);
    // The zone, when given, goes on the read as time_zone so bc3 bounds the
    // window at its midnights; with none, the read carries the window alone.
    const window = { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30" };
    expect(requests.map((url) => Object.fromEntries(url.searchParams))).toEqual([
      { ...window, time_zone: "America/Los_Angeles" },
      { ...window, time_zone: "America/Los_Angeles" },
      window,
      { ...window, time_zone: "UTC" },
    ]);
    expect(requests.map((url) => url.pathname)).toEqual([
      expect.stringMatching(/\/reports\/schedules\/upcoming\.json$/),
      expect.stringMatching(/\/my\/schedules\/upcoming\.json$/),
      expect.stringMatching(/\/reports\/schedules\/upcoming\.json$/),
      expect.stringMatching(/\/reports\/schedules\/upcoming\.json$/),
    ]);
  });

  it("starts an all-day element at the first instant that exists on its day where the zone skips midnight", async () => {
    // America/Santiago moves from UTC-4 to UTC-3 at 2026-09-06 00:00 local
    // (04:00Z): the clock reads Sep 5 23:59:59 then Sep 6 01:00:00, so the day
    // begins at 04:00Z. 03:30Z is Sep 5 23:30 local, inside a window from Sep 5.
    serve(UPCOMING, {
      schedule_entries: [entry(9, "2026-09-06", 1), entry(1, "2026-09-06T04:30:00Z", 2)],
      recurring_schedule_entry_occurrences: [entry(8, "2026-09-06T03:30:00Z", 3), entry(7, "2026-09-06T04:00:00Z", 4), entry(10, "2026-09-06T04:00:00.000+00:00", 5)],
      assignables: [],
    });

    const merged = await client.reports.upcomingMerged("2026-09-05", "2026-09-30", {
      timeZone: "America/Santiago",
    });

    // 7 and 10 at exactly 04:00Z tie the all-day 9 and sort around it by id. A
    // start before 04:00Z would put 9 ahead of 7, one after it 10 ahead of 9.
    expect(order(merged.schedule_entries)).toBe("8/3,7/4,9/1,10/5,1/2");
  });

  it.each(["Mars/Olympus_Mons", ""])("refuses time zone %j as usage before any request", async (timeZone) => {
    serve(UPCOMING, { schedule_entries: [], recurring_schedule_entry_occurrences: [], assignables: [] });
    serve(MY_UPCOMING, { schedule_entries: [], recurring_schedule_entry_occurrences: [], assignables: [] });

    for (const call of [
      () => client.reports.upcomingMerged("2026-06-01", "2026-06-30", { timeZone }),
      () => client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", { timeZone }),
    ]) {
      const err = await call().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
    }
    expect(requests).toHaveLength(0);
  });

  it("passes the read's error through unchanged after one request", async () => {
    serve(UPCOMING, { error: "Not found" }, 404);

    const err = await client.reports.upcomingMerged("2026-06-01", "2026-06-30").catch((e: unknown) => e);

    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("not_found");
    expect((err as BasecampError).httpStatus).toBe(404);
    expect(requests).toHaveLength(1);
  });

  it("fails a starts_at that is neither a date nor a timestamp as a statusless api_error", async () => {
    serve(UPCOMING, {
      schedule_entries: [entry(1, "2026-06-02", 1)],
      recurring_schedule_entry_occurrences: [entry(2, "next Tuesday", 2)],
      assignables: [],
    });

    const err = await client.reports.upcomingMerged("2026-06-01", "2026-06-30").catch((e: unknown) => e);

    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("api_error");
    expect((err as BasecampError).httpStatus).toBeUndefined();
    expect(requests).toHaveLength(1);
  });

  it.each([20260601n, { self: {} }])("refuses a non-string window start or zone %s as usage", async (bad) => {
    const cyclic = bad as Record<string, unknown>;
    if (typeof bad === "object") cyclic["self"] = cyclic;
    for (const call of [
      () => client.reports.upcomingMerged(bad as never, "2026-06-30"),
      () => client.reports.upcomingMerged("2026-06-01", "2026-06-30", { timeZone: bad as never }),
    ]) {
      const err = await call().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
    }
    expect(requests).toHaveLength(0);
  });

  it.each([
    ["a missing occurrences array", { schedule_entries: [], assignables: [] }],
    ["a non-array occurrences member", { schedule_entries: [], recurring_schedule_entry_occurrences: {}, assignables: [] }],
    ["a null entries member", { schedule_entries: null, recurring_schedule_entry_occurrences: [], assignables: [] }],
    ["a missing assignables array", { schedule_entries: [], recurring_schedule_entry_occurrences: [] }],
    ["a body that is not an object", []],
  ])("fails %s as a statusless api_error rather than merge what is there", async (_label, body) => {
    serve(UPCOMING, body);
    serve(MY_UPCOMING, body);

    for (const call of [
      () => client.reports.upcomingMerged("2026-06-01", "2026-06-30"),
      () => client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30"),
    ]) {
      const err = await call().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("api_error");
      expect((err as BasecampError).httpStatus).toBeUndefined();
    }
  });

  it.each([1.5, "1"])("fails an entry id of %j as a statusless api_error", async (id) => {
    serve(UPCOMING, {
      schedule_entries: [{ ...entry(1, "2026-06-02", 1), id }],
      recurring_schedule_entry_occurrences: [],
      assignables: [],
    });

    const err = await client.reports.upcomingMerged("2026-06-01", "2026-06-30").catch((e: unknown) => e);

    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("api_error");
  });

  it("carries the caller's request options to the read unchanged, under the read's own hook identity", async () => {
    const seen: Headers[] = [];
    const operations: string[] = [];
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
      hooks: { onOperationStart: (info: OperationInfo) => operations.push(info.operation) },
    });
    server.use(
      http.get(UPCOMING, ({ request }) => {
        seen.push(request.headers);
        return HttpResponse.json(myBody as Record<string, unknown>);
      }),
      http.get(MY_UPCOMING, ({ request }) => {
        seen.push(request.headers);
        return HttpResponse.json(myBody as Record<string, unknown>);
      }),
    );

    await client.reports.upcomingMerged("2026-06-01", "2026-06-30", undefined, { headers: { "X-Trace": "abc" } });
    await client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", undefined, {
      headers: { "X-Trace": "def" },
    });

    expect(seen.map((h) => h.get("x-trace"))).toEqual(["abc", "def"]);
    // A read-only composite keeps the caller's cache policy: no forced revalidation.
    expect(seen.map((h) => h.get("cache-control"))).toEqual([null, null]);
    expect(operations).toEqual(["GetUpcomingSchedule", "GetMyUpcomingSchedule"]);
  });
});
