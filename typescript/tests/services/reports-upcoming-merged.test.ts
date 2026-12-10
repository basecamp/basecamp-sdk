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
) as { operation: string; mockResponses: { body: unknown }[] }[];
const mixedBody = cases[0]!.mockResponses[0]!.body;
const myBody = cases[1]!.mockResponses[0]!.body;

function order(entries: { id: number; comments_count?: number }[]): string {
  return entries.map((e) => `${e.id}/${e.comments_count}`).join(",");
}

function entry(id: number, startsAt: string, commentsCount: number): Record<string, unknown> {
  return { id, starts_at: startsAt, comments_count: commentsCount, summary: "e", recurring: false };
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

    await client.reports.upcomingMerged("2026-06-01", "2026-06-30", { headers: { "X-Trace": "abc" } });
    await client.reports.myUpcomingScheduleMerged("2026-06-01", "2026-06-30", { headers: { "X-Trace": "def" } });

    expect(seen.map((h) => h.get("x-trace"))).toEqual(["abc", "def"]);
    // A read-only composite keeps the caller's cache policy: no forced revalidation.
    expect(seen.map((h) => h.get("cache-control"))).toEqual([null, null]);
    expect(operations).toEqual(["GetUpcomingSchedule", "GetMyUpcomingSchedule"]);
  });
});
