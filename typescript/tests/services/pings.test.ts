/**
 * Tests for the PingsService (generated from OpenAPI spec)
 *
 * A Ping is a private conversation with its own Campfire. Its id is
 * its bucket's id, and its Campfire is named by `room_url`.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import pingFixture from "../../../spec/fixtures/pings/get.json" with { type: "json" };
import pingListFixture from "../../../spec/fixtures/pings/list.json" with { type: "json" };
import matchingGroupsFixture from "../../../spec/fixtures/pings/matching_groups.json" with { type: "json" };

// Sourced from the shared, coverage-guarded fixtures (spec/fixtures/manifest.yaml)
// so the wire shape stays tied to the spec; the fixtures' ids live on a
// different account, so the handlers match on the test account's own paths and
// the assertions read ids and URLs back from the fixture.
const BASE_URL = "https://3.basecampapi.com/12345";

describe("PingsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("list", () => {
    it("should list the caller's Pings from the shared fixture", async () => {
      server.use(
        http.get(`${BASE_URL}/circles.json`, () => HttpResponse.json(pingListFixture))
      );

      const pings = await client.pings.list();
      expect(pings).toHaveLength(pingListFixture.length);
      expect(pings[0]!.id).toBe(pingListFixture[0]!.id);
      expect(pings[0]!.room_url).toBe(pingListFixture[0]!.room_url);
      expect(pings[0]!.people.length).toBeGreaterThan(0);
    });

    it("should return an empty list for a 204", async () => {
      server.use(
        http.get(`${BASE_URL}/circles.json`, () => new HttpResponse(null, { status: 204 }))
      );

      await expect(client.pings.list()).resolves.toEqual([]);
    });

    it("should throw forbidden when Pings are disabled", async () => {
      server.use(
        http.get(`${BASE_URL}/circles.json`, () =>
          HttpResponse.json({ error: "Pings have been disabled" }, { status: 403 })
        )
      );

      const err = await client.pings.list().catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("forbidden");
    });
  });

  describe("get", () => {
    it("should return a Ping by its bucket id", async () => {
      server.use(
        http.get(`${BASE_URL}/circles/${pingFixture.id}.json`, () => HttpResponse.json(pingFixture))
      );

      const ping = await client.pings.get(pingFixture.id);
      expect(ping.id).toBe(pingFixture.id);
      expect(ping.title).toBe("Launch crew");
      expect(ping.named).toBe(true);
      expect(ping.room_url).toBe(pingFixture.room_url);
      expect(ping.links.lines).toBe(pingFixture.links.lines);
    });

    it("should throw not_found for a bucket that is not a Ping", async () => {
      server.use(
        http.get(`${BASE_URL}/circles/999.json`, () =>
          HttpResponse.json({ error: "Record not found" }, { status: 404 })
        )
      );

      const err = await client.pings.get(999).catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("not_found");
    });

    it("should throw forbidden when Pings are disabled", async () => {
      server.use(
        http.get(`${BASE_URL}/circles/999.json`, () =>
          HttpResponse.json({ error: "Pings have been disabled" }, { status: 403 })
        )
      );

      const err = await client.pings.get(999).catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("forbidden");
    });
  });

  describe("create", () => {
    it("should start a Ping and omit new_group when it is not set", async () => {
      let received: Record<string, unknown> | undefined;
      server.use(
        http.post(`${BASE_URL}/circles.json`, async ({ request }) => {
          received = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(pingFixture, { status: 201 });
        })
      );

      const ping = await client.pings.create({ userIds: [1049715915] });
      expect(ping.id).toBe(pingFixture.id);
      expect(received).toEqual({ user_ids: [1049715915] });
    });

    it("should send new_group when it is set", async () => {
      let received: Record<string, unknown> | undefined;
      server.use(
        http.post(`${BASE_URL}/circles.json`, async ({ request }) => {
          received = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(pingFixture, { status: 201 });
        })
      );

      await client.pings.create({ userIds: [1049715915, 1049715916], newGroup: true });
      expect(received).toEqual({ user_ids: [1049715915, 1049715916], new_group: true });
    });

    it("should reject a missing userIds before any request", async () => {
      let reached = false;
      server.use(
        http.post(`${BASE_URL}/circles.json`, () => {
          reached = true;
          return HttpResponse.json(pingFixture, { status: 201 });
        })
      );

      const err = await client.pings
        .create({} as { userIds: number[] })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("validation");
      expect(reached).toBe(false);
    });

    it("should throw forbidden when Pings are disabled", async () => {
      server.use(
        http.post(`${BASE_URL}/circles.json`, () =>
          HttpResponse.json({ error: "Pings have been disabled" }, { status: 403 })
        )
      );

      const err = await client.pings.create({ userIds: [1] }).catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("forbidden");
    });
  });
});

// The Pings people-picker. `value` is what the picker sends back, and its JSON
// type follows `type`: an integer person id, a "1,2,3" id list for a group,
// "circle:<id>" for an existing Ping.
describe("PingsService.listPingAutocompletables", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const autocompletables = [
    {
      type: "person",
      value: 1049715915,
      name: "Annie Bryan",
      avatar_url: "https://3.basecamp-static.com/195539477/people/1049715915/avatar",
      rank: 1,
      client: false,
      agent: false,
      employee: true,
      company_id: 1033447817,
      company_name: "Honcho Design",
      mentionable: {
        sgid: "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL1BlcnNvbi8xMDQ5NzE1OTE1--aabbccdd",
        gid: "gid://bc3/Person/1049715915",
        name: "Annie Bryan",
        type: "person",
      },
      // Display strings localized for the viewer, not ISO dates.
      out_of_office: { start_date: "Dec 10", end_date: "Dec 12", back_on_date: "Dec 15" },
    },
    {
      type: "group",
      value: "1049715915,1049715916",
      name: "Design (2)",
      avatar_url: "https://3.basecamp-static.com/195539477/groups/avatar",
      rank: 2,
    },
    {
      type: "circle",
      value: "circle:2085958600",
      name: "Launch crew (3)",
      avatar_url: "https://3.basecamp-static.com/195539477/circles/2085958600/avatar",
      rank: 2,
      description: "Annie Bryan, Cheryl Walters",
      url: "/195539477/circles/2085958600",
    },
  ];

  it("returns every entry with its type-dependent value, forwarding the flags", async () => {
    let params: [string, string][] = [];
    server.use(
      http.get(`${BASE_URL}/autocompletables/circles/people.json`, ({ request }) => {
        params = [...new URL(request.url).searchParams.entries()];
        return HttpResponse.json(autocompletables);
      })
    );

    const result = await client.pings.listPingAutocompletables({
      includeCircleEntries: true,
      includeUnnamedCircles: true,
    });

    expect(params).toEqual([
      ["include_circle_entries", "true"],
      ["include_unnamed_circles", "true"],
    ]);
    expect(result.map((e) => e.type)).toEqual(["person", "group", "circle"]);
    const [person, group, circle] = result;
    expect(person!.value).toBe(1049715915);
    expect(typeof person!.value).toBe("number");
    expect(person!.mentionable!.gid).toBe("gid://bc3/Person/1049715915");
    expect(person!.out_of_office!.back_on_date).toBe("Dec 15");
    expect(person!.rank).toBe(1);
    expect(group!.value).toBe("1049715915,1049715916");
    expect(circle!.value).toBe("circle:2085958600");
    expect(circle!.rank).toBe(2);
  });

  it("throws forbidden when Pings are disabled", async () => {
    server.use(
      http.get(`${BASE_URL}/autocompletables/circles/people.json`, () =>
        HttpResponse.json({ error: "Pings have been disabled" }, { status: 403 })
      )
    );

    const err = await client.pings.listPingAutocompletables({ peopleOnly: true }).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("forbidden");
  });
});

describe("PingsService matchingPingGroups", () => {
  const URL_PATH = `${BASE_URL}/my/sidebar/circles/group_matches.json`;
  const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });

  it("sends each id as person_ids[] and returns the groups", async () => {
    let params: [string, string][] = [];
    server.use(
      http.get(URL_PATH, ({ request }) => {
        params = [...new URL(request.url).searchParams.entries()];
        return HttpResponse.json(matchingGroupsFixture);
      })
    );

    const result = await client.pings.matchingPingGroups([1049715915, 1049715916]);

    expect(params).toEqual([
      ["person_ids[]", "1049715915"],
      ["person_ids[]", "1049715916"],
    ]);
    expect(result.forkable).toBe(true);
    expect(result.matches.map((m) => [m.id, m.named])).toEqual([
      [2085958600, true],
      [2085958604, false],
    ]);
    expect(result.matches[0]!.image_url).toContain("/image");
    expect(result.matches[1]!.image_url).toBeUndefined();
    expect(result.matches[0]!.people.map((p) => p.name)).toEqual(["Annie Bryan", "Cheryl Walters"]);
  });

  it("throws forbidden when the caller cannot ping", async () => {
    server.use(http.get(URL_PATH, () => new HttpResponse(null, { status: 403 })));

    const err = await client.pings.matchingPingGroups([1049715915]).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("forbidden");
  });
});
