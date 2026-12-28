/**
 * Tests for the InternalService (generated from OpenAPI spec)
 *
 * Internal operations serve first-party clients (Basecamp's own apps and CLI):
 * BC3 answers a personal access token or third-party OAuth client with a 404
 * (401 for the device operations), so that is the error case each is tested against.
 * The SDK sends them like any other operation; visibility is a contract
 * between BC3 and its callers, not something the client enforces.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import { InternalService } from "../../src/generated/services/internal.js";
import type { BasecampClient } from "../../src/client.js";
import pingFixture from "../../../spec/fixtures/pings/get.json" with { type: "json" };
import suggestionFixture from "../../../spec/fixtures/my/time_zone_suggestion.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

const author = {
  id: 1049715916,
  name: "Cheryl Walters",
  avatar_url: "https://3.basecamp-static.com/195539477/people/1049715916/avatar",
};

// A navigation entry is the GetPing projection plus the reading state
// (unreads) or the latest line's excerpt (recents).
const unread = {
  ...pingFixture,
  unread_count: 3,
  unread_at: "2022-11-22T09:12:44.118Z",
  read_at: "2022-11-22T08:00:00.000Z",
  unread_url: "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
  text_excerpt: "Shipping Friday?",
  text_excerpt_author: author,
};

const recent = {
  ...pingFixture,
  id: 2085958601,
  title: "Annie Bryan",
  named: false,
  text_excerpt: "Thanks!",
  text_excerpt_author: author,
  unread_url: "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json",
};

const assignment = (id: number, content: string) => ({
  id,
  app_url: `https://3.basecamp.com/12345/buckets/2085958499/todos/${id}`,
  content,
  due_on: "2026-12-04",
  bucket: { id: 2085958499, name: "The Leto Laptop" },
  completed: false,
  type: "todo",
  assignees: [{ id: 1049715914, name: "Victor Cooper", avatar_url: "https://example.com/avatar" }],
  comments_count: 0,
  has_description: false,
});

describe("InternalService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  it("is reachable as client.internal", () => {
    expect(client.internal).toBeInstanceOf(InternalService);
  });

  describe("navigationPings", () => {
    it("returns unreads and recents, sending limit as a query param", async () => {
      let seen: URL | undefined;
      server.use(
        http.get(`${BASE_URL}/my/navigation/pings.json`, ({ request }) => {
          seen = new URL(request.url);
          return HttpResponse.json({ unreads: [unread], recents: [recent] });
        })
      );

      const result = await client.internal.navigationPings({ limit: 5 });

      expect([...seen!.searchParams.entries()]).toEqual([["limit", "5"]]);
      const [u] = result.unreads;
      expect(u!.id).toBe(pingFixture.id);
      expect(u!.room_url).toBe(pingFixture.room_url);
      expect(u!.unread_count).toBe(3);
      expect(u!.text_excerpt_author!.name).toBe("Cheryl Walters");
      expect(result.recents).toHaveLength(1);
      expect(result.recents![0]!.named).toBe(false);
      expect(result.recents![0]!.text_excerpt).toBe("Thanks!");
    });

    it("leaves recents absent, not empty, when BC3 omits it", async () => {
      let search = "unset";
      server.use(
        http.get(`${BASE_URL}/my/navigation/pings.json`, ({ request }) => {
          search = new URL(request.url).search;
          return HttpResponse.json({ unreads: [] });
        })
      );

      const result = await client.internal.navigationPings();

      expect(search).toBe("");
      expect(result.unreads).toEqual([]);
      expect(result.recents).toBeUndefined();
    });

    it("throws not_found for a client BC3 does not serve", async () => {
      server.use(
        http.get(`${BASE_URL}/my/navigation/pings.json`, () =>
          HttpResponse.json({ error: "Not found" }, { status: 404 })
        )
      );

      const err = await client.internal.navigationPings().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("not_found");
    });
  });

  describe("navigationAssignments", () => {
    it("returns priorities and non_priorities", async () => {
      server.use(
        http.get(`${BASE_URL}/my/navigation/assignment.json`, () =>
          HttpResponse.json({
            priorities: [assignment(1069479801, "Ship the hardware")],
            non_priorities: [assignment(1069479802, "Write the launch post")],
          })
        )
      );

      const result = await client.internal.navigationAssignments();

      expect(result.priorities).toHaveLength(1);
      expect(result.priorities[0]!.content).toBe("Ship the hardware");
      expect(result.priorities[0]!.assignees![0]!.name).toBe("Victor Cooper");
      expect(result.non_priorities[0]!.id).toBe(1069479802);
      expect(result.non_priorities[0]!.bucket!.name).toBe("The Leto Laptop");
    });

    it("throws not_found for a client BC3 does not serve", async () => {
      server.use(
        http.get(`${BASE_URL}/my/navigation/assignment.json`, () =>
          HttpResponse.json({ error: "Not found" }, { status: 404 })
        )
      );

      const err = await client.internal.navigationAssignments().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("not_found");
    });
  });
});

// Device registration (Internal::DevicesController). Unlike the navigation
// reads, bc3 refuses a client it does not trust with 401, not 404.
const device = {
  id: 1069479901,
  user_id: 1049715920,
  name: "Annie's iPhone",
  platform: "ios",
  token: "apns-device-token",
  uuid: "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
  created_at: "2026-11-30T09:00:00.000Z",
  updated_at: "2026-12-01T14:05:00.000Z",
};

describe("InternalService devices", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  it("createDevice posts a flat body, with no device wrapper, and returns the device", async () => {
    let body: unknown;
    server.use(
      http.post(`${BASE_URL}/internal/devices.json`, async ({ request }) => {
        body = await request.json();
        return HttpResponse.json(device);
      })
    );

    const result = await client.internal.createDevice({
      name: "Annie's iPhone",
      token: device.token,
      platform: "ios",
      uuid: device.uuid,
    });

    expect(body).toEqual({ name: "Annie's iPhone", token: device.token, platform: "ios", uuid: device.uuid });
    expect(result.id).toBe(1069479901);
    expect(result.user_id).toBe(1049715920);
    expect(result.platform).toBe("ios");
    expect(result.uuid).toBe(device.uuid);
  });

  it("createDevice throws auth_required when bc3 does not trust the client", async () => {
    server.use(
      http.post(`${BASE_URL}/internal/devices.json`, () => new HttpResponse(null, { status: 401 }))
    );

    const err = await client.internal
      .createDevice({ name: "Annie's iPhone", token: device.token, platform: "ios", uuid: device.uuid })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("auth_required");
  });

  it("device reads one back, a legacy row's null platform and uuid included", async () => {
    server.use(
      http.get(`${BASE_URL}/internal/devices/1069479901.json`, () =>
        HttpResponse.json({ ...device, platform: null, uuid: null })
      )
    );

    const result = await client.internal.device(1069479901);

    expect(result.name).toBe("Annie's iPhone");
    expect(result.platform).toBeNull();
    expect(result.uuid).toBeNull();
  });

  it("device throws not_found for a device that is not the caller's", async () => {
    server.use(
      http.get(`${BASE_URL}/internal/devices/1069479901.json`, () =>
        HttpResponse.json({ error: "Not found" }, { status: 404 })
      )
    );

    const err = await client.internal.device(1069479901).catch((e: unknown) => e);
    expect((err as BasecampError).code).toBe("not_found");
  });

  it("updateDevice puts only the members given and resolves on 204", async () => {
    let body: unknown;
    server.use(
      http.put(`${BASE_URL}/internal/devices/1069479901.json`, async ({ request }) => {
        body = await request.json();
        return new HttpResponse(null, { status: 204 });
      })
    );

    await expect(client.internal.updateDevice(1069479901, { token: "fresh-token" })).resolves.toBeUndefined();
    expect(body).toEqual({ token: "fresh-token" });
  });

  it("updateDevice throws validation for a platform bc3 does not know", async () => {
    server.use(
      http.put(`${BASE_URL}/internal/devices/1069479901.json`, () =>
        HttpResponse.json({ platform: ["is not included in the list"] }, { status: 422 })
      )
    );

    const err = await client.internal
      .updateDevice(1069479901, { platform: "windows" as "ios" })
      .catch((e: unknown) => e);
    expect((err as BasecampError).code).toBe("validation");
  });

  it("deleteDevice sends DELETE and resolves on 204", async () => {
    let method: string | undefined;
    server.use(
      http.delete(`${BASE_URL}/internal/devices/1069479901.json`, ({ request }) => {
        method = request.method;
        return new HttpResponse(null, { status: 204 });
      })
    );

    await expect(client.internal.deleteDevice(1069479901)).resolves.toBeUndefined();
    expect(method).toBe("DELETE");
  });

  it("deleteDevice throws not_found for a device that is not the caller's", async () => {
    server.use(
      http.delete(`${BASE_URL}/internal/devices/1069479901.json`, () =>
        HttpResponse.json({ error: "Not found" }, { status: 404 })
      )
    );

    const err = await client.internal.deleteDevice(1069479901).catch((e: unknown) => e);
    expect((err as BasecampError).code).toBe("not_found");
  });

  it("createReply posts the content and resolves on 204", async () => {
    let body: unknown;
    server.use(
      http.post(`${BASE_URL}/internal/replies/1069479400.json`, async ({ request }) => {
        body = await request.json();
        return new HttpResponse(null, { status: 204 });
      })
    );

    await expect(client.internal.createReply(1069479400, { content: "On my way" })).resolves.toBeUndefined();
    expect(body).toEqual({ content: "On my way" });
  });

  it("createReply throws not_found for a recording the caller cannot see", async () => {
    server.use(
      http.post(`${BASE_URL}/internal/replies/1069479400.json`, () =>
        HttpResponse.json({ error: "Not found" }, { status: 404 })
      )
    );

    const err = await client.internal.createReply(1069479400, { content: "On my way" }).catch((e: unknown) => e);
    expect((err as BasecampError).code).toBe("not_found");
  });

  describe("timeZoneSuggestion", () => {
    it("should return the zone to offer, and undefined when there is none", async () => {
      server.use(
        http.get(`${BASE_URL}/my/time_zone_suggestion.json`, ({ request }) =>
          new URL(request.url).searchParams.get("device_time_zone_name") === "Europe/London"
            ? HttpResponse.json(suggestionFixture)
            : new HttpResponse(null, { status: 204 })
        )
      );

      expect(await client.internal.timeZoneSuggestion("Europe/London")).toEqual(suggestionFixture);
      expect(await client.internal.timeZoneSuggestion("Etc/UTC")).toBeUndefined();
    });

    it("should throw for a client Basecamp doesn't serve", async () => {
      server.use(
        http.get(`${BASE_URL}/my/time_zone_suggestion.json`, () => new HttpResponse(null, { status: 404 }))
      );

      await expect(client.internal.timeZoneSuggestion("Etc/UTC")).rejects.toMatchObject({ code: "not_found" });
    });
  });
});
