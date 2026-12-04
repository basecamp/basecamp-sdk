/**
 * Tests for the InternalService (generated from OpenAPI spec)
 *
 * Internal operations serve first-party clients (Basecamp's own apps and CLI):
 * BC3 answers a personal access token or third-party OAuth client with a 404, so that is the error case each one is tested against.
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
  unread_url: "https://3.basecamp.com/195539477/buckets/2085958600/chats/1069479600@1069479700",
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
  unread_url: "https://3.basecamp.com/195539477/buckets/2085958601/chats/1069479601@1069479701",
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
