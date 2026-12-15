/**
 * Tests for the PeopleService (generated from OpenAPI spec)
 */
import { describe, it, expect, beforeEach, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import autocompletablesFixture from "../../../spec/fixtures/people/autocompletables.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

const samplePerson = (id = 1) => ({
  id,
  name: "Jane Doe",
  email_address: "jane@example.com",
  admin: false,
  created_at: "2024-01-15T10:00:00Z",
  updated_at: "2024-01-15T10:00:00Z",
});

describe("PeopleService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("a person's dates away and removal", () => {
    it("should carry out_of_office as display strings and tombstoned_at", async () => {
      server.use(
        http.get(`${BASE_URL}/people/1.json`, () =>
          HttpResponse.json({
            ...samplePerson(1),
            out_of_office: { start_date: "Sep 01", end_date: "Oct 10", back_on_date: "Oct 11" },
          })
        ),
        http.get(`${BASE_URL}/people/2.json`, () =>
          HttpResponse.json({ ...samplePerson(2), tombstoned_at: "2026-05-28T17:22:27.508Z" })
        )
      );

      const away = await client.people.get(1);
      expect(away.out_of_office?.start_date).toBe("Sep 01");
      expect(away.out_of_office?.end_date).toBe("Oct 10");
      expect(away.out_of_office?.back_on_date).toBe("Oct 11");
      expect(away.tombstoned_at).toBeUndefined();

      const removed = await client.people.get(2);
      expect(removed.tombstoned_at).toBe("2026-05-28T17:22:27.508Z");
      expect(removed.out_of_office).toBeUndefined();
    });
  });

  describe("list", () => {
    it("should list all people", async () => {
      server.use(
        http.get(`${BASE_URL}/people.json`, () => {
          return HttpResponse.json([samplePerson(1), samplePerson(2)]);
        })
      );

      const people = await client.people.list();
      expect(people).toHaveLength(2);
      expect(people[0]!.id).toBe(1);
      expect(people[1]!.id).toBe(2);
    });

    it("should return empty array when no people exist", async () => {
      server.use(
        http.get(`${BASE_URL}/people.json`, () => {
          return HttpResponse.json([]);
        })
      );

      const people = await client.people.list();
      expect(people).toHaveLength(0);
    });
  });

  describe("get", () => {
    it("should return a single person", async () => {
      const personId = 42;

      server.use(
        http.get(`${BASE_URL}/people/${personId}.json`, () => {
          return HttpResponse.json(samplePerson(personId));
        })
      );

      const person = await client.people.get(personId);
      expect(person.id).toBe(personId);
      expect(person.name).toBe("Jane Doe");
    });

    it("should throw not_found for missing person", async () => {
      server.use(
        http.get(`${BASE_URL}/people/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.people.get(999)).rejects.toThrow(BasecampError);
    });
  });

  describe("me", () => {
    it("should return the current user profile", async () => {
      server.use(
        http.get(`${BASE_URL}/my/profile.json`, () => {
          return HttpResponse.json(samplePerson(100));
        })
      );

      const me = await client.people.me();
      expect(me.id).toBe(100);
      expect(me.name).toBe("Jane Doe");
    });
  });

  describe("listPingable", () => {
    it("should list pingable people", async () => {
      server.use(
        http.get(`${BASE_URL}/circles/people.json`, () => {
          return HttpResponse.json([samplePerson(1), samplePerson(2)]);
        })
      );

      const people = await client.people.listPingable();
      expect(people).toHaveLength(2);
      expect(people[0]!.id).toBe(1);
    });
  });

  describe("listForProject", () => {
    it("should list people for a project", async () => {
      const projectId = 100;

      server.use(
        http.get(`${BASE_URL}/projects/${projectId}/people.json`, () => {
          return HttpResponse.json([samplePerson(1), samplePerson(2)]);
        })
      );

      const people = await client.people.listForProject(projectId);
      expect(people).toHaveLength(2);
      expect(people[0]!.id).toBe(1);
    });
  });

  describe("listAssignable", () => {
    it("should list assignable people", async () => {
      server.use(
        http.get(`${BASE_URL}/reports/todos/assigned.json`, () => {
          return HttpResponse.json([samplePerson(1), samplePerson(2)]);
        })
      );

      const people = await client.people.listAssignable();
      expect(people).toHaveLength(2);
      expect(people[0]!.id).toBe(1);
    });
  });

  describe("outOfOffice", () => {
    it("should return out-of-office status including back_on_date", async () => {
      server.use(
        http.get(`${BASE_URL}/people/1/out_of_office.json`, () => {
          return HttpResponse.json({
            person: {
              id: 1049715913,
              name: "Victor Cooper",
              avatar_url: "https://example.com/avatar",
            },
            enabled: true,
            ongoing: true,
            start_date: "2026-07-20",
            end_date: "2026-07-26",
            back_on_date: "2026-07-27",
          });
        })
      );

      const status = await client.people.outOfOffice(1);
      expect(status.enabled).toBe(true);
      expect(status.ongoing).toBe(true);
      expect(status.start_date).toBe("2026-07-20");
      expect(status.end_date).toBe("2026-07-26");
      expect(status.back_on_date).toBe("2026-07-27");
      expect(status.person?.avatar_url).toBe("https://example.com/avatar");
    });

    it("should omit dates when out of office is not enabled", async () => {
      server.use(
        http.get(`${BASE_URL}/people/1/out_of_office.json`, () => {
          return HttpResponse.json({
            // person_minimal always renders all three keys, even when out of
            // office is disabled (#659).
            person: {
              id: 1049715913,
              name: "Victor Cooper",
              avatar_url: "https://example.com/avatar",
            },
            enabled: false,
            ongoing: false,
          });
        })
      );

      const status = await client.people.outOfOffice(1);
      expect(status.enabled).toBe(false);
      expect(status.ongoing).toBe(false);
      expect(status.start_date).toBeUndefined();
      expect(status.end_date).toBeUndefined();
      expect(status.back_on_date).toBeUndefined();
    });
  });

  describe("updateProjectClientAccess", () => {
    it("should send grant, revoke and create rows and return the affected clients", async () => {
      let receivedBody: unknown;
      server.use(
        http.put(`${BASE_URL}/projects/100/people/client_users.json`, async ({ request }) => {
          receivedBody = await request.json();
          return HttpResponse.json({
            granted: [{ ...samplePerson(444), name: "annie@example.com", email_address: "annie@example.com", client: true }],
            revoked: [{ ...samplePerson(333), client: true }],
          });
        })
      );

      const result = await client.people.updateProjectClientAccess(100, {
        revoke: [333],
        create: [{ email_address: "annie@example.com", company_name: "Springfield Elementary" }],
      });

      expect(receivedBody).toEqual({
        revoke: [333],
        create: [{ email_address: "annie@example.com", company_name: "Springfield Elementary" }],
      });
      expect(result.granted![0]!.id).toBe(444);
      expect(result.granted![0]!.client).toBe(true);
      expect(result.revoked![0]!.id).toBe(333);
    });

    it("should surface forbidden when clients are not enabled on the project", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/100/people/client_users.json`, () => {
          return new HttpResponse(null, { status: 403 });
        })
      );

      try {
        await client.people.updateProjectClientAccess(100, { grant: [111] });
        expect.fail("Should have thrown");
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("forbidden");
        expect((error as BasecampError).httpStatus).toBe(403);
      }
    });

    it("should surface an invalid invitation row as a validation error", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/100/people/client_users.json`, () => {
          return HttpResponse.json(
            { errors: [{ email_address: "not-an-address", messages: ["Email address must be valid"] }] },
            { status: 422 }
          );
        })
      );

      try {
        await client.people.updateProjectClientAccess(100, {
          create: [{ email_address: "annie@example.com" }, { email_address: "not-an-address" }],
        });
        expect.fail("Should have thrown");
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("validation");
        expect((error as BasecampError).httpStatus).toBe(422);
        expect((error as BasecampError).message).toBe("not-an-address: Email address must be valid");
        expect({ ...(error as BasecampError).fieldErrors }).toEqual({ "not-an-address": ["Email address must be valid"] });
      }
    });

    it("should surface the account seat limit as a rate_limit error", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/100/people/client_users.json`, () => {
          return new HttpResponse(null, { status: 429 });
        })
      );

      try {
        await client.people.updateProjectClientAccess(100, { create: [{ email_address: "annie@example.com" }] });
        expect.fail("Should have thrown");
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).code).toBe("rate_limit");
        expect((error as BasecampError).httpStatus).toBe(429);
      }
    });
  });

  describe("enableProjectClients", () => {
    it("should POST the enablement and return the new state", async () => {
      let receivedMethod = "";
      server.use(
        http.post(`${BASE_URL}/projects/100/client_enablement.json`, ({ request }) => {
          receivedMethod = request.method;
          return HttpResponse.json({ clients_enabled: true });
        })
      );

      const result = await client.people.enableProjectClients(100);
      expect(receivedMethod).toBe("POST");
      expect(result.clients_enabled).toBe(true);
    });

    it("should surface forbidden when the project cannot have clients", async () => {
      server.use(
        http.post(`${BASE_URL}/projects/100/client_enablement.json`, () => {
          return new HttpResponse(null, { status: 403 });
        })
      );

      try {
        await client.people.enableProjectClients(100);
        expect.fail("Should have thrown");
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).httpStatus).toBe(403);
      }
    });
  });

  describe("disableProjectClients", () => {
    it("should DELETE the enablement and return the new state", async () => {
      server.use(
        http.delete(`${BASE_URL}/projects/100/client_enablement.json`, () => {
          return HttpResponse.json({ clients_enabled: false });
        })
      );

      const result = await client.people.disableProjectClients(100);
      expect(result.clients_enabled).toBe(false);
    });

    it("should surface forbidden while the project still has client users", async () => {
      server.use(
        http.delete(`${BASE_URL}/projects/100/client_enablement.json`, () => {
          return new HttpResponse(null, { status: 403 });
        })
      );

      try {
        await client.people.disableProjectClients(100);
        expect.fail("Should have thrown");
      } catch (error) {
        expect(error).toBeInstanceOf(BasecampError);
        expect((error as BasecampError).httpStatus).toBe(403);
      }
    });
  });

  describe("my avatar", () => {
    it("uploads exact bytes in the avatar multipart field and returns void", async () => {
      let captured: Request | undefined;
      server.use(http.put(`${BASE_URL}/my/avatar.json`, ({ request }) => {
        captured = request;
        return new HttpResponse(null, { status: 204 });
      }));

      await expect(
        client.people.updateMyAvatar(new Blob(["avatar-bytes"], { type: "image/png" }), "me.png")
      ).resolves.toBeUndefined();

      expect(captured!.method).toBe("PUT");
      const form = await captured!.formData();
      expect([...form.keys()]).toEqual(["avatar"]);
      const file = form.get("avatar") as File;
      expect(file.name).toBe("me.png");
      expect(file.type).toBe("image/png");
      expect(await file.text()).toBe("avatar-bytes");
      expect(new URL(captured!.url).search).toBe("");
    });

    it("reports my_avatar for upload hooks", async () => {
      const onOperationStart = vi.fn();
      const observed = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart },
      });
      server.use(http.put(`${BASE_URL}/my/avatar.json`, () =>
        new HttpResponse(null, { status: 204 })
      ));

      await observed.people.updateMyAvatar(new Blob(["x"], { type: "image/png" }), "me.png");

      expect(onOperationStart).toHaveBeenCalledWith(expect.objectContaining({
        operation: "UpdateMyAvatar",
        resourceType: "my_avatar",
        isMutation: true,
      }));
    });

    it("surfaces a refused image as a validation error", async () => {
      server.use(http.put(`${BASE_URL}/my/avatar.json`, () =>
        HttpResponse.json({ error: "Avatar is not an allowed image type" }, { status: 422 })
      ));

      await expect(
        client.people.updateMyAvatar(new Blob(["not an image"]), "a.txt")
      ).rejects.toMatchObject({ code: "validation", httpStatus: 422 });
    });

    it("deletes the avatar and returns void", async () => {
      let method: string | undefined;
      server.use(http.delete(`${BASE_URL}/my/avatar.json`, ({ request }) => {
        method = request.method;
        return new HttpResponse(null, { status: 204 });
      }));

      await expect(client.people.deleteMyAvatar()).resolves.toBeUndefined();
      expect(method).toBe("DELETE");
    });

    it("surfaces a 403 on delete as forbidden", async () => {
      server.use(http.delete(`${BASE_URL}/my/avatar.json`, () =>
        HttpResponse.json({ error: "Access denied" }, { status: 403 })
      ));

      await expect(client.people.deleteMyAvatar()).rejects.toMatchObject({
        code: "forbidden",
        httpStatus: 403,
      });
    });
  });
});

// The project people-picker (BC3 #15048): PingAutocompletable entries, person
// and group only. BC3 reads each flag only as the string "true".
describe("PeopleService.listProjectAutocompletables", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  it("sends its flags as true and reads people and groups", async () => {
    let params: [string, string][] = [];
    server.use(
      http.get(`${BASE_URL}/autocompletables/buckets/2085958499/people.json`, ({ request }) => {
        params = [...new URL(request.url).searchParams.entries()].sort();
        return HttpResponse.json(autocompletablesFixture);
      })
    );

    const result = await client.people.listProjectAutocompletables(2085958499, {
      peopleScope: "team_users",
      includeGroups: true,
      excludeAgents: true,
      mentionable: true,
    });

    expect(params).toEqual([
      ["exclude_agents", "true"],
      ["include_groups", "true"],
      ["mentionable", "true"],
      ["people_scope", "team_users"],
    ]);
    expect(result.map((e) => e.type)).toEqual(["person", "person", "group"]);
    const [, person, group] = result;
    expect(person!.value).toBe(1049715938);
    expect(person!.mentionable!.gid).toBe("gid://bc3/Person/1049715938");
    expect(person!.out_of_office!.back_on_date).toBe("Dec 21");
    expect(group!.value).toBe("1049715913,1049715938");
    expect(group!.rank).toBeUndefined();
  });

  it("sends no query without options", async () => {
    let search = "unset";
    server.use(
      http.get(`${BASE_URL}/autocompletables/buckets/1/people.json`, ({ request }) => {
        search = new URL(request.url).search;
        return HttpResponse.json([]);
      })
    );

    expect(await client.people.listProjectAutocompletables(1)).toEqual([]);
    expect(search).toBe("");
  });

  it("throws not_found without access to the project", async () => {
    server.use(
      http.get(`${BASE_URL}/autocompletables/buckets/1/people.json`, () =>
        HttpResponse.json({ error: "Not found" }, { status: 404 })
      )
    );

    const error = await client.people.listProjectAutocompletables(1).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("not_found");
  });
});
