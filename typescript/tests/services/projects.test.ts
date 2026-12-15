/**
 * Tests for the ProjectsService (generated from OpenAPI spec)
 */
import { describe, it, expect, beforeEach, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import projectFixture from "../../../spec/fixtures/projects/get.json" with { type: "json" };
import projectsFixture from "../../../spec/fixtures/projects/list.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

const sampleProject = (id = 1, starred = false) => ({
  id,
  name: "My Project",
  description: "<p>A cool project</p>",
  status: "active",
  start_date: "2024-01-01",
  end_date: "2024-03-31",
  created_at: "2024-01-15T10:00:00Z",
  updated_at: "2024-01-15T10:00:00Z",
  star_url: `${BASE_URL}/buckets/${id}/stars.json`,
  bookmarked: true,
  starred,
});

describe("ProjectsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("list", () => {
    it("should list projects", async () => {
      server.use(
        http.get(`${BASE_URL}/projects.json`, () => {
          return HttpResponse.json([sampleProject(1, true), sampleProject(2)]);
        })
      );

      const projects = await client.projects.list();
      expect(projects).toHaveLength(2);
      expect(projects[0]!.id).toBe(1);
      expect(projects[0]!.start_date).toBe("2024-01-01");
      expect(projects[1]!.id).toBe(2);
      // starred implies bookmarked, never the reverse: the second project is pinned but unstarred.
      expect(projects.map((p) => p.bookmarked)).toEqual([true, true]);
      expect(projects.map((p) => p.starred)).toEqual([true, false]);
      expect(projects[1]!.star_url).toBe(`${BASE_URL}/buckets/2/stars.json`);
    });

    it("should send no status param by default", async () => {
      server.use(
        http.get(`${BASE_URL}/projects.json`, ({ request }) => {
          const url = new URL(request.url);
          expect(url.searchParams.has("status")).toBe(false);
          return HttpResponse.json([sampleProject(1)]);
        })
      );

      const projects = await client.projects.list();
      expect(projects).toHaveLength(1);
    });

    it("should forward an explicit active status — a server-accepted alias of the default", async () => {
      server.use(
        http.get(`${BASE_URL}/projects.json`, ({ request }) => {
          const url = new URL(request.url);
          expect(url.searchParams.get("status")).toBe("active");
          return HttpResponse.json([sampleProject(1)]);
        })
      );

      const projects = await client.projects.list({ status: "active" });
      expect(projects).toHaveLength(1);
    });

    it("should forward the archived status filter", async () => {
      server.use(
        http.get(`${BASE_URL}/projects.json`, ({ request }) => {
          const url = new URL(request.url);
          expect(url.searchParams.get("status")).toBe("archived");
          return HttpResponse.json([sampleProject(1)]);
        })
      );

      const projects = await client.projects.list({ status: "archived" });
      expect(projects).toHaveLength(1);
    });

    it("should return empty array when no projects exist", async () => {
      server.use(
        http.get(`${BASE_URL}/projects.json`, () => {
          return HttpResponse.json([]);
        })
      );

      const projects = await client.projects.list();
      expect(projects).toHaveLength(0);
    });
  });

  describe("get", () => {
    it("should return a single project", async () => {
      const projectId = 42;

      server.use(
        http.get(`${BASE_URL}/projects/${projectId}.json`, () => {
          return HttpResponse.json(sampleProject(projectId));
        })
      );

      const project = await client.projects.get(projectId);
      expect(project.id).toBe(projectId);
      expect(project.name).toBe("My Project");
      expect(project.start_date).toBe("2024-01-01");
      expect(project.end_date).toBe("2024-03-31");
      expect(project.star_url).toBe(`${BASE_URL}/buckets/${projectId}/stars.json`);
      // starred implies bookmarked, never the reverse: pinned but unstarred is the discriminating case.
      expect(project.bookmarked).toBe(true);
      expect(project.starred).toBe(false);
    });

    it("should carry starred through alongside bookmarked", async () => {
      server.use(
        http.get(`${BASE_URL}/projects/7.json`, () => {
          return HttpResponse.json(sampleProject(7, true));
        })
      );

      const project = await client.projects.get(7);
      expect(project.bookmarked).toBe(true);
      expect(project.starred).toBe(true);
    });

    it("should throw not_found for missing project", async () => {
      server.use(
        http.get(`${BASE_URL}/projects/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.projects.get(999)).rejects.toThrow(BasecampError);
    });
  });

  describe("listRecentProjects", () => {
    it("should list recently visited projects, most recent visit first", async () => {
      // The recently-visited list is the standard projection plus bookmarked
      // only — the wire omits starred here (BC3 #13043).
      const recent = [sampleProject(2), { ...sampleProject(1), bookmarked: false }].map(
        ({ starred: _starred, ...p }) => p
      );
      server.use(
        http.get(`${BASE_URL}/my/recent_projects.json`, () => {
          return HttpResponse.json(recent);
        })
      );

      const projects = await client.projects.listRecentProjects();
      expect(projects.map((p) => p.id)).toEqual([2, 1]);
      expect(projects.map((p) => p.bookmarked)).toEqual([true, false]);
      expect(projects.every((p) => p.starred === undefined)).toBe(true);
    });

    it("should return an empty array when nothing has been visited", async () => {
      server.use(
        http.get(`${BASE_URL}/my/recent_projects.json`, () => {
          return HttpResponse.json([]);
        })
      );

      await expect(client.projects.listRecentProjects()).resolves.toEqual([]);
    });

    it("should throw forbidden when the visit log is not accessible", async () => {
      server.use(
        http.get(`${BASE_URL}/my/recent_projects.json`, () => {
          return HttpResponse.json({ error: "Forbidden" }, { status: 403 });
        })
      );

      await expect(client.projects.listRecentProjects()).rejects.toThrow(BasecampError);
    });
  });

  describe("recordProjectVisit", () => {
    it("should record a visit with a bodyless 204", async () => {
      server.use(
        http.post(`${BASE_URL}/projects/42/recent_visit.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.recordProjectVisit(42)).resolves.toBeUndefined();
    });

    it("should throw not_found for an inaccessible project", async () => {
      server.use(
        http.post(`${BASE_URL}/projects/999/recent_visit.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.projects.recordProjectVisit(999)).rejects.toThrow(BasecampError);
    });
  });

  describe("joinProject", () => {
    it("should join with a bodyless POST and accept the empty 201", async () => {
      let body: string | undefined;
      server.use(
        http.post(`${BASE_URL}/buckets/42/admissions.json`, async ({ request }) => {
          body = await request.text();
          return new HttpResponse(null, { status: 201 });
        })
      );

      await expect(client.projects.joinProject(42)).resolves.toBeUndefined();
      expect(body).toBe("");
    });

    it("should throw api_error with 302, following nothing, when the person already has access", async () => {
      const seen: string[] = [];
      server.use(
        http.post(`${BASE_URL}/buckets/42/admissions.json`, () => {
          seen.push("POST");
          return new HttpResponse(null, { status: 302, headers: { Location: `${BASE_URL}/projects/42` } });
        }),
        http.get(`${BASE_URL}/projects/42`, () => {
          seen.push("GET");
          return HttpResponse.json(sampleProject(42));
        })
      );

      await expect(client.projects.joinProject(42)).rejects.toMatchObject({ code: "api_error", httpStatus: 302 });
      expect(seen).toEqual(["POST"]);
    });

    it("should throw not_found when the project is missing or doesn't admit the person", async () => {
      server.use(
        http.post(`${BASE_URL}/buckets/999/admissions.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.projects.joinProject(999)).rejects.toMatchObject({ code: "not_found", httpStatus: 404 });
    });
  });

  describe("create", () => {
    it("should create a project with name and description", async () => {
      server.use(
        http.post(`${BASE_URL}/projects.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.name).toBe("New Project");
          expect(body.description).toBe("<p>Details</p>");
          return HttpResponse.json(sampleProject(99), { status: 201 });
        })
      );

      const project = await client.projects.create({
        name: "New Project",
        description: "<p>Details</p>",
      });
      expect(project.id).toBe(99);
    });

    it("should send color, purpose, admissions, timesheet_enabled and wallpaper_mode on create", async () => {
      let body: Record<string, unknown> | undefined;
      server.use(
        http.post(`${BASE_URL}/projects.json`, async ({ request }) => {
          body = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleProject(42), { status: 201 });
        })
      );

      await client.projects.create({
        name: "Launch",
        color: "aqua",
        purpose: "topic",
        admissions: "employee",
        timesheetEnabled: true,
        wallpaperMode: "tile",
      });
      expect(body).toEqual({
        name: "Launch",
        color: "aqua",
        purpose: "topic",
        admissions: "employee",
        timesheet_enabled: true,
        wallpaper_mode: "tile",
      });
    });
  });

  describe("update", () => {
    it("should update a project", async () => {
      const projectId = 42;

      server.use(
        http.put(`${BASE_URL}/projects/${projectId}.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.name).toBe("Updated Project");
          return HttpResponse.json(sampleProject(projectId));
        })
      );

      const project = await client.projects.update(projectId, {
        name: "Updated Project",
      });
      expect(project.id).toBe(projectId);
    });

    it("should send color, purpose and timesheet_enabled on update, false and an empty color included", async () => {
      let body: Record<string, unknown> | undefined;
      server.use(
        http.put(`${BASE_URL}/projects/42.json`, async ({ request }) => {
          body = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleProject(42));
        })
      );

      await client.projects.update(42, { name: "My Project", color: "", purpose: "team", timesheetEnabled: false });
      expect(body).toEqual({ name: "My Project", color: "", purpose: "team", timesheet_enabled: false });
    });
  });

  describe("logo", () => {
    it("reports project_logo for removal hooks", async () => {
      const onOperationStart = vi.fn();
      const observed = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart },
      });
      server.use(http.delete(`${BASE_URL}/projects/42/logo.json`, () =>
        new HttpResponse(null, { status: 204 })
      ));

      await observed.projects.removeProjectLogo(42);

      expect(onOperationStart).toHaveBeenCalledWith(expect.objectContaining({
        operation: "RemoveProjectLogo",
        resourceType: "project_logo",
        isMutation: true,
      }));
    });
    it("removes the logo idempotently and returns void", async () => {
      let calls = 0;
      server.use(http.delete(`${BASE_URL}/projects/42/logo.json`, () => {
        calls++;
        return new HttpResponse(null, { status: 204 });
      }));
      await expect(client.projects.removeProjectLogo(42)).resolves.toBeUndefined();
      await expect(client.projects.removeProjectLogo(42)).resolves.toBeUndefined();
      expect(calls).toBe(2);
    });
    it.each([429, 503])("should not retry a %i upload response when retries are disabled", async (status) => {
      let attempts = 0;
      const onRetry = vi.fn();
      const noRetry = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onRetry },
      });
      server.use(
        http.put(`${BASE_URL}/projects/42/logo.json`, () => {
          attempts++;
          return attempts === 1
            ? HttpResponse.json({ error: "Try again later" }, { status, headers: { "Retry-After": "1" } })
            : new HttpResponse(null, { status: 204 });
        })
      );

      await expect(
        noRetry.projects.updateProjectLogo(42, new Blob(["data"]), "beach.png")
      ).rejects.toMatchObject({ httpStatus: status });
      expect(attempts).toBe(1);
      expect(onRetry).not.toHaveBeenCalled();
    });

    it.each([true, undefined])("should retain upload retries with enableRetry=%s", async (enableRetry) => {
      let attempts = 0;
      const retrying = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry });
      server.use(
        http.put(`${BASE_URL}/projects/42/logo.json`, () => {
          attempts++;
          return attempts === 1
            ? HttpResponse.json({ error: "Unavailable" }, { status: 503, headers: { "Retry-After": "1" } })
            : new HttpResponse(null, { status: 204 });
        })
      );

      await expect(
        retrying.projects.updateProjectLogo(42, new Blob(["data"]), "beach.png")
      ).resolves.toBeUndefined();
      expect(attempts).toBe(2);
    });

    it("should surface a refused format as a validation error", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/logo.json`, () => {
          return HttpResponse.json(
            { error: "Logo is not an allowed image type" },
            { status: 422 }
          );
        })
      );

      await expect(
        client.projects.updateProjectLogo(42, new Blob(["not an image"]), "a.txt")
      ).rejects.toMatchObject({ code: "validation", httpStatus: 422 });
    });

    it("should remove the logo", async () => {
      let method: string | undefined;
      server.use(
        http.delete(`${BASE_URL}/projects/42/logo.json`, ({ request }) => {
          method = request.method;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.removeProjectLogo(42)).resolves.toBeUndefined();
      expect(method).toBe("DELETE");
    });

    it("should surface a 403 when removing without edit access", async () => {
      server.use(
        http.delete(`${BASE_URL}/projects/42/logo.json`, () => {
          return HttpResponse.json({ error: "Access denied" }, { status: 403 });
        })
      );

      await expect(client.projects.removeProjectLogo(42)).rejects.toMatchObject({
        code: "forbidden",
        httpStatus: 403,
      });
    });

    it("uploads exact bytes in the logo multipart field and returns void", async () => {
      let captured: Request | undefined;
      server.use(http.put(`${BASE_URL}/projects/42/logo.json`, ({ request }) => {
        captured = request;
        return new HttpResponse(null, { status: 204 });
      }));
      await expect(client.projects.updateProjectLogo(42, new Blob(["logo-bytes"], { type: "image/png" }), "logo.png")).resolves.toBeUndefined();
      const form = await captured!.formData();
      const file = form.get("logo") as File;
      expect(file.name).toBe("logo.png");
      expect(file.type).toBe("image/png");
      expect(await file.text()).toBe("logo-bytes");
      expect([...form.keys()]).toEqual(["logo"]);
      expect(new URL(captured!.url).search).toBe("");
    });
  });

  describe("wallpaper", () => {
    it("should read the wallpaper from a project", async () => {
      const wallpaper = { url: `${BASE_URL}/projects/42/wallpaper?v=1669139787`, mode: "tile" };
      server.use(
        http.get(`${BASE_URL}/projects/42.json`, () => {
          return HttpResponse.json({ ...sampleProject(42), wallpaper });
        })
      );

      const project = await client.projects.get(42);
      expect(project.wallpaper).toEqual(wallpaper);
    });

    it("should send wallpaper_mode on update", async () => {
      let body: Record<string, unknown> | undefined;
      server.use(
        http.put(`${BASE_URL}/projects/42.json`, async ({ request }) => {
          body = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleProject(42));
        })
      );

      await client.projects.update(42, { name: "My Project", wallpaperMode: "fill" });
      expect(body?.wallpaper_mode).toBe("fill");
    });

    it("should upload a wallpaper as multipart with the mode in the query", async () => {
      let captured: Request | undefined;
      server.use(
        http.put(`${BASE_URL}/projects/42/wallpaper.json`, ({ request }) => {
          captured = request;
          return new HttpResponse(null, { status: 204 });
        })
      );

      const blob = new Blob(["fake-webp-data"], { type: "image/webp" });
      await expect(
        client.projects.updateProjectWallpaper(42, blob, "beach.webp", { mode: "tile" })
      ).resolves.toBeUndefined();

      expect(new URL(captured!.url).searchParams.get("mode")).toBe("tile");
      const file = (await captured!.formData()).get("wallpaper");
      expect(file).toBeInstanceOf(File);
      expect((file as File).name).toBe("beach.webp");
    });

    it("should omit the mode when none is given", async () => {
      let url: URL | undefined;
      server.use(
        http.put(`${BASE_URL}/projects/42/wallpaper.json`, ({ request }) => {
          url = new URL(request.url);
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.projects.updateProjectWallpaper(42, new Blob(["data"]), "beach.png");
      expect(url?.search).toBe("");
    });

    it.each([429, 503])("should not retry a %i upload response when retries are disabled", async (status) => {
      let attempts = 0;
      const onRetry = vi.fn();
      const noRetry = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onRetry },
      });
      server.use(
        http.put(`${BASE_URL}/projects/42/wallpaper.json`, () => {
          attempts++;
          return attempts === 1
            ? HttpResponse.json({ error: "Try again later" }, { status, headers: { "Retry-After": "1" } })
            : new HttpResponse(null, { status: 204 });
        })
      );

      await expect(
        noRetry.projects.updateProjectWallpaper(42, new Blob(["data"]), "beach.png")
      ).rejects.toMatchObject({ httpStatus: status });
      expect(attempts).toBe(1);
      expect(onRetry).not.toHaveBeenCalled();
    });

    it.each([true, undefined])("should retain upload retries with enableRetry=%s", async (enableRetry) => {
      let attempts = 0;
      const retrying = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry });
      server.use(
        http.put(`${BASE_URL}/projects/42/wallpaper.json`, () => {
          attempts++;
          return attempts === 1
            ? HttpResponse.json({ error: "Unavailable" }, { status: 503, headers: { "Retry-After": "1" } })
            : new HttpResponse(null, { status: 204 });
        })
      );

      await expect(
        retrying.projects.updateProjectWallpaper(42, new Blob(["data"]), "beach.png")
      ).resolves.toBeUndefined();
      expect(attempts).toBe(2);
    });

    it("should surface a refused format as a validation error", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/wallpaper.json`, () => {
          return HttpResponse.json(
            { error: "Wallpaper is not an allowed image type" },
            { status: 422 }
          );
        })
      );

      await expect(
        client.projects.updateProjectWallpaper(42, new Blob(["not an image"]), "a.txt")
      ).rejects.toMatchObject({ code: "validation", httpStatus: 422 });
    });

    it("should remove the wallpaper", async () => {
      let method: string | undefined;
      server.use(
        http.delete(`${BASE_URL}/projects/42/wallpaper.json`, ({ request }) => {
          method = request.method;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.removeProjectWallpaper(42)).resolves.toBeUndefined();
      expect(method).toBe("DELETE");
    });

    it("should surface a 403 when removing without edit access", async () => {
      server.use(
        http.delete(`${BASE_URL}/projects/42/wallpaper.json`, () => {
          return HttpResponse.json({ error: "Access denied" }, { status: 403 });
        })
      );

      await expect(client.projects.removeProjectWallpaper(42)).rejects.toMatchObject({
        code: "forbidden",
        httpStatus: 403,
      });
    });
  });

  describe("trash", () => {
    it("should trash a project", async () => {
      server.use(
        http.delete(`${BASE_URL}/projects/42.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.trash(42)).resolves.toBeUndefined();
    });
  });

  describe("archive", () => {
    it("should archive a project", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/status/archived.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.archive(42)).resolves.toBeUndefined();
    });

    // The admin pro pack can limit archiving to admins and the project's
    // creator; bc3 answers `head :forbidden` from
    // ensure_can_archive_or_trash_project.
    it("should surface a 403 when archiving is restricted", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/status/archived.json`, () => {
          return new HttpResponse(null, { status: 403 });
        })
      );

      await expect(client.projects.archive(42)).rejects.toMatchObject({
        httpStatus: 403,
      });
    });
  });

  describe("unarchive", () => {
    it("should unarchive a project", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/status/active.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.projects.unarchive(42)).resolves.toBeUndefined();
    });

    // The only behavioural evidence for ProjectLimitError. A 507 is an account
    // limit, so it maps to limit_exceeded and is NOT retryable — no backoff
    // frees a project slot (SPEC.md §6, step 11).
    it("should surface the 507 project limit as a non-retryable limit_exceeded", async () => {
      server.use(
        http.put(`${BASE_URL}/projects/42/status/active.json`, () => {
          return HttpResponse.json(
            { error: "The project limit for this account has been reached." },
            { status: 507 }
          );
        })
      );

      await expect(client.projects.unarchive(42)).rejects.toMatchObject({
        code: "limit_exceeded",
        httpStatus: 507,
        retryable: false,
      });
    });
  });
});

describe("ProjectsService.listProjectsDirectory", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const entry = (id: number, name: string, color: string | null = null) => ({
    id,
    status: "active",
    name,
    description: "",
    purpose: "topic",
    clients_enabled: false,
    app_url: `https://3.basecamp.com/12345/projects/${id}`,
    bookmark_url: `${BASE_URL}/my/bookmarks/BAh${id}.json`,
    star_url: `${BASE_URL}/buckets/${id}/stars.json`,
    bookmarked: false,
    color,
    can_join: true,
  });

  it("forwards the filters and follows Link headers across pages", async () => {
    const requested: string[] = [];
    server.use(
      http.get(`${BASE_URL}/projects/directory.json`, ({ request }) => {
        const url = new URL(request.url);
        requested.push(url.search);
        if (url.searchParams.get("page") === "2") {
          return HttpResponse.json([entry(3, "Launch site")]);
        }
        return HttpResponse.json([entry(1, "Launch plan", "blue"), entry(2, "Launch party")], {
          headers: {
            "X-Total-Count": "3",
            Link: `<${BASE_URL}/projects/directory.json?name_filter=Launch&show_archived_and_trashed=true&page=2>; rel="next"`,
          },
        });
      })
    );

    const result = await client.projects.listProjectsDirectory({
      nameFilter: "Launch",
      showArchivedAndTrashed: true,
    });

    expect(requested).toEqual([
      "?name_filter=Launch&show_archived_and_trashed=true",
      "?name_filter=Launch&show_archived_and_trashed=true&page=2",
    ]);
    expect(result.map((p) => p.id)).toEqual([1, 2, 3]);
    expect(result[0]!.color).toBe("blue");
    // color is required and nullable: an uncolored project sends an explicit null.
    expect(result[1]!.color).toBeNull();
    expect(result[2]!.can_join).toBe(true);
    expect(result.meta.truncated).toBe(false);
  });

  it("sends view=inactive for the Archived & Trashed listing", async () => {
    let search = "";
    server.use(
      http.get(`${BASE_URL}/projects/directory.json`, ({ request }) => {
        search = new URL(request.url).search;
        return HttpResponse.json([entry(4, "Old launch")]);
      })
    );

    const result = await client.projects.listProjectsDirectory({ view: "inactive" });

    expect(search).toBe("?view=inactive");
    expect(result.map((p) => p.id)).toEqual([4]);
  });

  it("throws not_found when BC3 answers 404", async () => {
    server.use(
      http.get(`${BASE_URL}/projects/directory.json`, () =>
        HttpResponse.json({ error: "Not found" }, { status: 404 })
      )
    );

    const err = await client.projects.listProjectsDirectory().catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("not_found");
  });
});

describe("ProjectsService.home", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const folder = {
    id: 9001,
    name: "Client work",
    type: "Stack",
    created_at: "2026-07-27T10:16:49.312Z",
    updated_at: "2026-07-27T10:16:49.325Z",
    bucket_ids: [2],
    is_emoji_only_name: false,
    star_url: `${BASE_URL}/buckets/9001/stars.json`,
    gauges_url: null,
    color: null,
    image_url: null,
    url: `${BASE_URL}/stacks/9001.json`,
    bookmarked: true,
  };

  it("returns projects, stacks and the root order", async () => {
    server.use(
      http.get(`${BASE_URL}/home.json`, () =>
        HttpResponse.json({
          projects: [sampleProject(1, true), sampleProject(2)],
          stacks: [folder],
          ordered_root_bucket_ids: [1, 9001],
        })
      )
    );

    const home = await client.projects.home();

    expect(home.projects.map((p) => p.id)).toEqual([1, 2]);
    expect(home.projects[0]!.bookmarked).toBe(true);
    expect(home.stacks[0]!.type).toBe("Stack");
    expect(home.stacks[0]!.bucket_ids).toEqual([2]);
    expect(home.stacks[0]!.bookmarked).toBe(true);
    expect(home.ordered_root_bucket_ids).toEqual([1, 9001]);
  });

  it("throws not_found when BC3 answers 404", async () => {
    server.use(
      http.get(`${BASE_URL}/home.json`, () => HttpResponse.json({ error: "Not found" }, { status: 404 }))
    );

    const err = await client.projects.home().catch((e: unknown) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("not_found");
  });
});

describe("a project's color, people and all_access", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  const annie = {
    id: 1049715938,
    name: "Annie Bryan",
    avatar_url:
      "https://3.basecampapi.com/195539477/people/BAhpBOJkkT4=--732a71fbd28ec10d9bf4466abd3588a8bea40bdb/avatar",
  };

  it("reads them from home", async () => {
    server.use(
      http.get(`${BASE_URL}/home.json`, () =>
        HttpResponse.json({
          projects: projectsFixture,
          stacks: [],
          ordered_root_bucket_ids: projectsFixture.map((p) => p.id),
        })
      )
    );

    const { projects } = await client.projects.home();

    expect(projects.map((p) => p.color)).toEqual(["blue", null]);
    expect(projects.map((p) => p.all_access)).toEqual([false, true]);
    expect(projects.map((p) => p.people?.team.count)).toEqual([3, 1]);
    expect(projects[0]!.people?.team.sample[0]).toEqual(annie);
  });

  it("reads them from the project list", async () => {
    server.use(http.get(`${BASE_URL}/projects.json`, () => HttpResponse.json(projectsFixture)));

    const projects = await client.projects.list();

    expect(projects.map((p) => p.color)).toEqual(["blue", null]);
    expect(projects.map((p) => p.all_access)).toEqual([false, true]);
    expect(projects[1]!.people?.team.sample).toEqual([annie]);
  });

  it("reads them from a single project", async () => {
    server.use(http.get(`${BASE_URL}/projects/2085958499.json`, () => HttpResponse.json(projectFixture)));

    const project = await client.projects.get(2085958499);

    expect(project.color).toBe("blue");
    expect(project.all_access).toBe(false);
    expect(project.people?.team.sample.map((p) => p.name)).toEqual(["Annie Bryan", "Cheryl Walters", "Jared Davis"]);
  });

  it("leaves them undefined when they are not sent", async () => {
    server.use(http.get(`${BASE_URL}/projects/1.json`, () => HttpResponse.json(sampleProject(1))));

    const project = await client.projects.get(1);

    expect(project.color).toBeUndefined();
    expect(project.people).toBeUndefined();
    expect(project.all_access).toBeUndefined();
  });
});

describe("ProjectsService stars", () => {
  const fresh = () => createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });

  describe("starBucket", () => {
    it("sends POST /buckets/5/stars.json", async () => {
      let hit = "";
      server.use(
        http.post(`${BASE_URL}/buckets/5/stars.json`, ({ request }) => {
          hit = `${request.method} ${new URL(request.url).pathname}`;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(fresh().projects.starBucket(5)).resolves.toBeUndefined();
      expect(hit).toBe(`POST /12345/buckets/5/stars.json`);
    });

    it("surfaces 404 as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/buckets/5/stars.json`, () => HttpResponse.json({ error: "Not found" }, { status: 404 }))
      );

      const error = await fresh().projects.starBucket(5).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });

  describe("unstarBucket", () => {
    it("sends DELETE /buckets/5/stars.json", async () => {
      let hit = "";
      server.use(
        http.delete(`${BASE_URL}/buckets/5/stars.json`, ({ request }) => {
          hit = `${request.method} ${new URL(request.url).pathname}`;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(fresh().projects.unstarBucket(5)).resolves.toBeUndefined();
      expect(hit).toBe(`DELETE /12345/buckets/5/stars.json`);
    });

    it("surfaces 404 as BasecampError", async () => {
      server.use(
        http.delete(`${BASE_URL}/buckets/5/stars.json`, () => HttpResponse.json({ error: "Not found" }, { status: 404 }))
      );

      const error = await fresh().projects.unstarBucket(5).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });

});
