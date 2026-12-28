/**
 * Tests for MyNotificationsService — verifies system actor normalization.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import notificationsFixture from "../../../spec/fixtures/my_notifications/get.json" with { type: "json" };
import settingsFixture from "../../../spec/fixtures/my_notifications/settings.json" with { type: "json" };
import snoozedFixture from "../../../spec/fixtures/my_notifications/settings_snoozed.json" with { type: "json" };
import unreadsFixture from "../../../spec/fixtures/my_notifications/unreads.json" with { type: "json" };
import offFixture from "../../../spec/fixtures/my_notifications/settings_off.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

describe("MyNotificationsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("settings", () => {
    it("reads them with no snooze running", async () => {
      server.use(http.get(`${BASE_URL}/my/notifications.json`, () => HttpResponse.json(settingsFixture)));

      const settings = await client.myNotifications.myNotificationSettings();

      expect(settings).toMatchObject({ state: "on", hide_badge_counts: false, sort_pings_first: true });
      expect(settings.refresh_at).toBeUndefined();
    });

    it("reads when a snooze ends", async () => {
      server.use(http.get(`${BASE_URL}/my/notifications.json`, () => HttpResponse.json(snoozedFixture)));

      const settings = await client.myNotifications.myNotificationSettings();

      expect(settings.state).toBe("snoozed");
      expect(settings.refresh_in).toBe(5400);
      expect(settings.refresh_at).toBe("2026-12-01T15:30:00.000Z");
    });

    it("sends a false sort_pings_first", async () => {
      let captured: unknown;
      server.use(
        http.put(`${BASE_URL}/my/notifications.json`, async ({ request }) => {
          captured = await request.json();
          return HttpResponse.json(snoozedFixture);
        })
      );

      const settings = await client.myNotifications.updateMyNotificationSettings({ sortPingsFirst: false });

      expect(captured).toEqual({ sort_pings_first: false });
      expect(settings.sort_pings_first).toBe(false);
    });

    it("rejects an update with validation on a 400", async () => {
      server.use(
        http.put(`${BASE_URL}/my/notifications.json`, () =>
          HttpResponse.json({ status: 400, error: "Bad Request" }, { status: 400 })
        )
      );

      await expect(client.myNotifications.updateMyNotificationSettings({ sortPingsFirst: true })).rejects.toMatchObject({
        code: "validation",
        httpStatus: 400,
      });
    });

    it("turns them on with a POST and reads the settings back", async () => {
      let method: string | undefined;
      server.use(
        http.post(`${BASE_URL}/my/notifications.json`, ({ request }) => {
          method = request.method;
          return HttpResponse.json(settingsFixture);
        })
      );

      const settings = await client.myNotifications.enableMyNotifications();

      expect(method).toBe("POST");
      expect(settings.state).toBe("on");
    });

    it("turns them off with a DELETE and decodes the 200 body", async () => {
      server.use(http.delete(`${BASE_URL}/my/notifications.json`, () => HttpResponse.json(offFixture)));

      const settings = await client.myNotifications.disableMyNotifications();

      expect(settings).toMatchObject({ state: "off_by_choice", sort_pings_first: true });
      expect(settings.refresh_at).toBeUndefined();
    });

    it("rejects turning them on with forbidden on a 403", async () => {
      server.use(http.post(`${BASE_URL}/my/notifications.json`, () => new HttpResponse(null, { status: 403 })));

      await expect(client.myNotifications.enableMyNotifications()).rejects.toMatchObject({ code: "forbidden" });
    });

    it("rejects turning them off with forbidden on a 403", async () => {
      server.use(http.delete(`${BASE_URL}/my/notifications.json`, () => new HttpResponse(null, { status: 403 })));

      await expect(client.myNotifications.disableMyNotifications()).rejects.toMatchObject({ code: "forbidden" });
    });

    it.each([5400, 0])("snoozes for %d seconds", async (duration) => {
      let captured: unknown;
      server.use(
        http.put(`${BASE_URL}/my/notifications/snooze.json`, async ({ request }) => {
          captured = await request.json();
          return HttpResponse.json(snoozedFixture);
        })
      );

      const settings = await client.myNotifications.snoozeMyNotifications({ duration });

      expect(captured).toEqual({ duration });
      expect(settings).toEqual(snoozedFixture);
    });

    it("rejects a snooze with forbidden on a 403", async () => {
      server.use(http.put(`${BASE_URL}/my/notifications/snooze.json`, () => new HttpResponse(null, { status: 403 })));

      await expect(client.myNotifications.snoozeMyNotifications({ duration: 3600 })).rejects.toMatchObject({
        code: "forbidden",
      });
    });

    it("rejects with auth_required on a 401", async () => {
      server.use(http.get(`${BASE_URL}/my/notifications.json`, () => new HttpResponse(null, { status: 401 })));

      await expect(client.myNotifications.myNotificationSettings()).rejects.toMatchObject({ code: "auth_required" });
    });
  });

  describe("previewable attachments", () => {
    it("reads what Basecamp sends on each", async () => {
      server.use(http.get(`${BASE_URL}/my/readings.json`, () => HttpResponse.json(notificationsFixture)));

      const result = await client.myNotifications.myNotifications();
      const [logo, video] = result.unreads![0]!.previewable_attachments!;

      const key = "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff";
      const sgid = "BAh7BkkiC19yYWlscwY6BkVU--f4fec6f98ff48e45ceb144416a3a68234452a864";
      expect(logo!.caption).toBe("The new logo");
      expect(logo!.byte_size).toBe(1281);
      expect(logo!.download_url).toBe(
        `https://3.basecampapi.com/195539477/blobs/${key}/download/company-logo.png`
      );
      expect(logo!.preview_url).toBe(`https://preview.3.basecamp.com/195539477/blobs/${key}/previews/full`);
      expect(logo!.thumbnail_url).toBe(`https://preview.3.basecamp.com/195539477/blobs/${key}/previews/card`);
      expect(logo!.previewable).toBe(true);
      expect(logo!.processing_preview).toBeUndefined();
      expect(logo!.attachable_sgid).toBe(sgid);
      expect(logo!.sgid).toBe(sgid);
      expect(logo!.status_url).toBe(`https://upload.3.basecamp.com/195539477/attachments/${sgid}.json`);
      expect(logo!.key).toBe(key);
      expect(video!.caption).toBeNull();
      expect(video!.processing_preview).toBe(true);
    });
  });

  describe("system actor normalization", () => {
    it("should normalize LocalPerson creator.id to number and preserve system_label", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings.json`, () => {
          return HttpResponse.json({
            unreads: [
              {
                id: 42,
                title: "System notification",
                created_at: "2024-01-01T00:00:00Z",
                updated_at: "2024-01-01T00:00:00Z",
                creator: {
                  id: "basecamp",
                  name: "Basecamp",
                  personable_type: "LocalPerson",
                },
              },
            ],
            reads: [],
            memories: [],
            bubble_ups_count: 0,
            scheduled_bubble_ups_count: 0,
          });
        })
      );

      const result = await client.myNotifications.myNotifications();
      // Assert on the response's real members rather than casting it to
      // `Record<string, unknown[]>`. The response is a fixed-shape struct and
      // the test never iterates arbitrary keys -- the cast existed only to
      // index `unreads` by string, and it threw away the typing of exactly the
      // fields under test. `unreads` and `creator` are both optional in the
      // schema, so assert presence first: a response missing either now fails
      // on the presence check instead of on an undefined property read.
      expect(result.unreads).toBeDefined();
      const creator = result.unreads![0].creator;
      expect(creator).toBeDefined();

      expect(creator!.id).toBe(0);
      expect(typeof creator!.id).toBe("number");
      expect(creator!.system_label).toBe("basecamp");
      expect(creator!.personable_type).toBe("LocalPerson");
    });

    it("should leave numeric string creator.id as number", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings.json`, () => {
          return HttpResponse.json({
            unreads: [
              {
                id: 42,
                title: "Normal notification",
                created_at: "2024-01-01T00:00:00Z",
                updated_at: "2024-01-01T00:00:00Z",
                creator: {
                  id: "99999",
                  name: "Real Person",
                  personable_type: "User",
                },
              },
            ],
            reads: [],
            memories: [],
            bubble_ups_count: 0,
            scheduled_bubble_ups_count: 0,
          });
        })
      );

      const result = await client.myNotifications.myNotifications();
      // See the note in the first case for why this reads the typed members.
      expect(result.unreads).toBeDefined();
      const creator = result.unreads![0].creator;
      expect(creator).toBeDefined();

      expect(creator!.id).toBe(99999);
      expect(typeof creator!.id).toBe("number");
      expect(creator!.system_label).toBeUndefined();
    });

    it("should treat junk string as sentinel", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings.json`, () => {
          return HttpResponse.json({
            unreads: [
              {
                id: 42,
                title: "Junk notification",
                created_at: "2024-01-01T00:00:00Z",
                updated_at: "2024-01-01T00:00:00Z",
                creator: {
                  id: "123abc",
                  name: "Unknown",
                  personable_type: "LocalPerson",
                },
              },
            ],
            reads: [],
            memories: [],
            bubble_ups_count: 0,
            scheduled_bubble_ups_count: 0,
          });
        })
      );

      const result = await client.myNotifications.myNotifications();
      // See the note in the first case for why this reads the typed members.
      expect(result.unreads).toBeDefined();
      const creator = result.unreads![0].creator;
      expect(creator).toBeDefined();

      // "123abc" is not a valid ID — treated as sentinel
      expect(creator!.id).toBe(0);
      expect(creator!.system_label).toBe("123abc");
    });

    it("should refuse an id Go's ParseInt refuses on range, not collapse it to the sentinel", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings.json`, () => {
          return HttpResponse.json({
            unreads: [
              {
                id: 42,
                title: "Overflow notification",
                created_at: "2024-01-01T00:00:00Z",
                updated_at: "2024-01-01T00:00:00Z",
                creator: {
                  id: "9223372036854775808",
                  name: "Overflow",
                  personable_type: "LocalPerson",
                },
              },
            ],
            reads: [],
            memories: [],
            bubble_ups_count: 0,
            scheduled_bubble_ups_count: 0,
          });
        })
      );

      // "9223372036854775808" is int64 + 1: `strconv.ParseInt` raises a RANGE
      // error on it. Go's coercePersonID leaves such a string untouched
      // (go/pkg/basecamp/normalize.go:62-63) and the decoder then refuses it
      // (go/pkg/types/flexible_int64.go:43-44), so the read fails. Writing 0 and
      // a system_label — what this once did — names LocalPerson for a string Go
      // read no value from at all. The full grammar is pinned row by row in
      // person-id-normalization.test.ts.
      const error = await client.myNotifications.myNotifications().catch((err: unknown) => err);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).retryable).toBe(false);
      expect((error as BasecampError).message).toMatch(
        /GetMyNotifications returned a person id at unreads\.\[\]\.creator that overflows int64/
      );
    });
  });

  describe("bubbleUps", () => {
    it("should return current and scheduled bubble-ups", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings/bubble_ups.json`, () => {
          return HttpResponse.json(
            [
              {
                id: 2,
                created_at: "2026-07-21T00:01:43.009Z",
                updated_at: "2026-07-21T00:01:43.031Z",
                section: "bubbles",
                unread_count: 0,
                read_at: "2026-07-21T00:01:43.031Z",
                title: "We won Leto!",
                type: "Message",
                bucket_name: "The Leto Laptop",
              },
              {
                id: 3,
                created_at: "2026-07-21T00:02:00.000Z",
                updated_at: "2026-07-21T00:02:00.000Z",
                section: "bubbles",
                unread_count: 1,
                title: "Scheduled follow-up",
                type: "Todo",
                bubble_up_at: "2026-08-01T00:00:00Z",
              },
            ],
            { headers: { "X-Total-Count": "2" } }
          );
        })
      );

      const result = await client.myNotifications.bubbleUps();

      expect(result).toHaveLength(2);
      expect(result[0]!.id).toBe(2);
      expect(result[0]!.title).toBe("We won Leto!");
      expect((result[0] as Record<string, unknown>).type).toBe("Message");
      expect((result[1] as Record<string, unknown>).bubble_up_at).toBe("2026-08-01T00:00:00Z");
      // Paginated: the ListResult carries the X-Total-Count metadata.
      expect(result.meta.totalCount).toBe(2);
    });

    it("should propagate a 4xx as a BasecampError", async () => {
      server.use(
        http.get(`${BASE_URL}/my/readings/bubble_ups.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.myNotifications.bubbleUps()).rejects.toThrow(BasecampError);
    });
  });
});

describe("MyNotificationsService readable unread state", () => {
  const fresh = () => createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });

  describe("markReadableUnread", () => {
    it("sends POST /my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json", async () => {
      let hit = "";
      server.use(
        http.post(`${BASE_URL}/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`, ({ request }) => {
          hit = `${request.method} ${new URL(request.url).pathname}`;
          return new HttpResponse(null, { status: 200 });
        })
      );

      await expect(fresh().myNotifications.markReadableUnread("BAh7BkkiCGdpZAY6BkVU--0a1b2c")).resolves.toBeUndefined();
      expect(hit).toBe(`POST /12345/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`);
    });

    it("surfaces 404 as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`, () => HttpResponse.json({ error: "Not found" }, { status: 404 }))
      );

      const error = await fresh().myNotifications.markReadableUnread("BAh7BkkiCGdpZAY6BkVU--0a1b2c").catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });

  describe("markReadableRead", () => {
    it("sends DELETE /my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json", async () => {
      let hit = "";
      server.use(
        http.delete(`${BASE_URL}/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`, ({ request }) => {
          hit = `${request.method} ${new URL(request.url).pathname}`;
          return new HttpResponse(null, { status: 200 });
        })
      );

      await expect(fresh().myNotifications.markReadableRead("BAh7BkkiCGdpZAY6BkVU--0a1b2c")).resolves.toBeUndefined();
      expect(hit).toBe(`DELETE /12345/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`);
    });

    it("surfaces 404 as BasecampError", async () => {
      server.use(
        http.delete(`${BASE_URL}/my/unreads/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json`, () => HttpResponse.json({ error: "Not found" }, { status: 404 }))
      );

      const error = await fresh().myNotifications.markReadableRead("BAh7BkkiCGdpZAY6BkVU--0a1b2c").catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });
});

describe("MyNotificationsService reading and ping fields", () => {
  it("passes icon_type and a ping's avatar_url through from the shared fixture", async () => {
    const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
    server.use(
      http.get(`${BASE_URL}/my/readings.json`, () => HttpResponse.json(notificationsFixture)),
    );

    const result = await client.myNotifications.myNotifications();
    const [message, event, direct, group] = result.unreads ?? [];

    expect(message?.icon_type).toBe("message");
    expect(message?.avatar_url).toBeUndefined();
    expect(event?.type).toBe("Event");
    expect(event?.icon_type).toBe("todo_scheduled");
    expect(direct?.icon_type).toBe("chat");
    expect(direct?.named).toBe(false);
    expect(direct?.avatar_url).toBe(direct?.participants?.[0]?.avatar_url);
    expect(group?.named).toBe(true);
    expect(group?.avatar_url).toBe(group?.image_url);
    expect(group?.participants).toHaveLength(2);
  });

  it("keeps a link announcement's external_url, and leaves it undefined elsewhere", async () => {
    const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
    server.use(
      http.get(`${BASE_URL}/my/readings.json`, () => HttpResponse.json(notificationsFixture)),
      http.get(`${BASE_URL}/my/readings/bubble_ups.json`, () => HttpResponse.json(notificationsFixture.bubble_ups)),
    );

    const lists = [(await client.myNotifications.myNotifications()).bubble_ups ?? [], await client.myNotifications.bubbleUps()];

    for (const [message, link] of lists) {
      expect(link?.type).toBe("Bulletin");
      expect(link?.external_url).toBe("https://37signals.com/");
      expect(message?.external_url).toBeUndefined();
    }
  });

  it("lists what is unread", async () => {
    const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
    server.use(http.get(`${BASE_URL}/my/unreads.json`, () => HttpResponse.json(unreadsFixture)));

    const unreads = await client.myNotifications.myUnreads();

    expect(unreads.map((unread) => unread.section)).toEqual(["inbox", "pings"]);
    expect(unreads[0]).toEqual(unreadsFixture[0]);
  });

  it("maps a refused unread list to forbidden", async () => {
    const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
    server.use(http.get(`${BASE_URL}/my/unreads.json`, () => new HttpResponse(null, { status: 403 })));

    await expect(client.myNotifications.myUnreads()).rejects.toMatchObject({ code: "forbidden" });
  });
});
