/**
 * Projects service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";
import type { StarLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Project entity from the Basecamp API. */
export type Project = components["schemas"]["Project"];
/** ProjectDirectoryEntry entity from the Basecamp API. */
export type ProjectDirectoryEntry = components["schemas"]["ProjectDirectoryEntry"];

/**
 * Options for list.
 */
export interface ListProjectOptions extends PaginationOptions {
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageProjectOptions extends Omit<ListProjectOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateProjectRequest {
  /** Display name */
  name: string;
  /** Rich text description (HTML) */
  description?: string;
  /** The project's color, used for it on calendars: white, red, orange,
yellow, green, blue, aqua, purple, gray, pink or brown. Omitted, Basecamp
derives one from the project's name. Basecamp answers a value outside the enum
with a server error, not a validation error. */
  color?: string;
  /** What kind of project it is: `topic` (a regular project, the default),
`team`, or `company_hq` (the account's Company HQ, at most one per
account; a second answers 422). BC3's enum also has `guide`, which marks
a project as a sample nobody can edit afterwards, so it isn't offered. */
  purpose?: components["schemas"]["ProjectPurpose"];
  /** Who may join a project without an invitation. Values from bc3
app/models/project/admissible.rb (`enum :admissions`).
Open: Basecamp can add a value. A value this SDK does not list still decodes,
keeps its exact string, and is sent back unchanged. */
  admissions?: components["schemas"]["AdmissionsPolicy"];
  /** Turn on the project's timesheet. Basecamp ignores this when the caller
can't use timesheets (the account lacks them, or the caller is a client). */
  timesheetEnabled?: boolean;
  /** How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
uploads one. */
  wallpaperMode?: string;
}

/**
 * Options for listProjectsDirectory.
 */
export interface ListProjectsDirectoryProjectOptions extends PaginationOptions {
  /** Only projects whose name contains this fragment. */
  nameFilter?: string;
  /** Include archived and trashed projects alongside active ones. Ignored
when `view` is `inactive`. */
  showArchivedAndTrashed?: boolean;
  /** `inactive` lists only archived and trashed projects, whatever
`show_archived_and_trashed` says. Omit it for the default listing. */
  view?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listProjectsDirectoryPage: those of listProjectsDirectory without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListProjectsDirectoryPageProjectOptions extends Omit<ListProjectsDirectoryProjectOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for update.
 */
export interface UpdateProjectRequest {
  /** Display name */
  name: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Who may join a project without an invitation. Values from bc3
app/models/project/admissible.rb (`enum :admissions`).
Open: Basecamp can add a value. A value this SDK does not list still decodes,
keeps its exact string, and is sent back unchanged. */
  admissions?: components["schemas"]["AdmissionsPolicy"];
  /** Schedule date range settings */
  scheduleAttributes?: components["schemas"]["ScheduleAttributes"];
  /** How the project's wallpaper is laid out. Changes only the layout of a
wallpaper already attached; UpdateProjectWallpaper uploads one. */
  wallpaperMode?: string;
  /** The project's color, used for it on calendars: white, red, orange,
yellow, green, blue, aqua, purple, gray, pink or brown. An empty string clears
it, and Basecamp derives one from the project's name again. A value
outside the enum answers a server error, not a validation error. The
`color` a project read returns is something else: the caller's own color
for the project on their home screen, null unless they set one. */
  color?: string;
  /** What kind of project it is: `topic` (a regular project), `team`, or
`company_hq` (the account's Company HQ). Changing a `topic` to anything
else deletes the project's start and end dates. An account has at most
one `company_hq`; asking for a second answers 422. BC3's enum also has
`guide`, which marks a project as a sample nobody can edit afterwards,
so it isn't offered. */
  purpose?: components["schemas"]["ProjectPurpose"];
  /** Turn the project's timesheet on or off. Basecamp ignores this when the
caller can't use timesheets (the account lacks them, or the caller is a
client). */
  timesheetEnabled?: boolean;
}

/**
 * Options for updateProjectWallpaper.
 */
export interface UpdateProjectWallpaperProjectOptions {
  /** How the wallpaper is laid out. Omitted, the project's current mode is kept. */
  mode?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Projects operations.
 */
export class ProjectsService extends BaseService {

  /**
   * Star a bucket (a project or a folder) on the current user's home page.
   * @param bucketId - The bucket ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.starBucket(123);
   * ```
   */
  async starBucket(bucketId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "StarBucket",
        resourceType: "resource",
        isMutation: true,
        projectId: bucketId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/stars.json", {
          ...init,
          params: {
            path: { bucketId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Star a bucket (a project or a folder) on the current user's home page.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Star link.
   * @param link - A StarLink read from a model, or rebuilt with `starLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Star link of this client's origin and account
   */
  async starBucketByLink(link: StarLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Star", "stars");
    const info = {
      service: "Projects",
      operation: "StarBucket",
      resourceType: "resource",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("POST", info, url, init),
      requestOptions,
    );
  }

  /**
   * Remove the current user's star from a bucket (a project or a folder).
   * @param bucketId - The bucket ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.unstarBucket(123);
   * ```
   */
  async unstarBucket(bucketId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "UnstarBucket",
        resourceType: "resource",
        isMutation: true,
        projectId: bucketId,
      },
      (init) =>
        this.client.DELETE("/buckets/{bucketId}/stars.json", {
          ...init,
          params: {
            path: { bucketId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Remove the current user's star from a bucket (a project or a folder).
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Star link.
   * @param link - A StarLink read from a model, or rebuilt with `starLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Star link of this client's origin and account
   */
  async unstarBucketByLink(link: StarLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Star", "stars");
    const info = {
      service: "Projects",
      operation: "UnstarBucket",
      resourceType: "resource",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }

  /**
   * Join the current person to an all-access project. A 302 error means they're already on it.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.joinProject(123);
   * ```
   */
  async joinProject(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "JoinProject",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.POST("/buckets/{projectId}/admissions.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Get the current user's home screen: the projects on it (pinned first, then
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The home
   *
   * @example
   * ```ts
   * const result = await client.projects.home();
   * ```
   */
  async home(requestOptions?: RequestOptions): Promise<components["schemas"]["GetHomeResponseContent"]> {
    const response = await this.request<components["schemas"]["GetHomeResponseContent"]>(
      {
        service: "Projects",
        operation: "GetHome",
        resourceType: "home",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/home.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List the projects the current user has most recently visited, most recent visit first.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of Project
   *
   * @example
   * ```ts
   * const result = await client.projects.listRecentProjects();
   * ```
   */
  async listRecentProjects(requestOptions?: RequestOptions): Promise<Project[]> {
    const response = await this.request<Project[]>(
      {
        service: "Projects",
        operation: "ListRecentProjects",
        resourceType: "project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/recent_projects.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * List projects (active by default; optionally archived/trashed)
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Project across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.projects.list();
   *
   * // With options
   * const filtered = await client.projects.list({ status: "active" });
   * ```
   */
  async list(options?: ListProjectOptions, requestOptions?: RequestOptions): Promise<ListResult<Project>> {
    return this.requestPaginated<Project>(
      {
        service: "Projects",
        operation: "ListProjects",
        resourceType: "project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects.json", {
          ...init,
          params: {
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List projects (active by default; optionally archived/trashed) — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.projects.listPage();
   * if (first.next) {
   *   const second = await client.projects.listPage({ continuation: first.next });
   * }
   * ```
   */
  async listPage(options?: ListPageProjectOptions, requestOptions?: RequestOptions): Promise<Page<Project>> {
    return this.requestPage<Project>(
      {
        service: "Projects",
        operation: "ListProjects",
        resourceType: "project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects.json", {
          ...init,
          params: {
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects.json", params: {} }, requestOptions
    );
  }

  /**
   * Create a new project
   * @param req - Project creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Project
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.projects.create({ name: "My example" });
   * ```
   */
  async create(req: CreateProjectRequest, requestOptions?: RequestOptions): Promise<Project> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    const response = await this.request<Project>(
      {
        service: "Projects",
        operation: "CreateProject",
        resourceType: "project",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/projects.json", {
          ...init,
          body: {
            name: req.name,
            description: req.description,
            color: req.color,
            purpose: req.purpose,
            admissions: req.admissions,
            timesheet_enabled: req.timesheetEnabled,
            wallpaper_mode: req.wallpaperMode,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List the project directory: every project the current user can see in the
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every ProjectDirectoryEntry across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.projects.listProjectsDirectory();
   *
   * // With options
   * const filtered = await client.projects.listProjectsDirectory({ nameFilter: "example" });
   * ```
   */
  async listProjectsDirectory(options?: ListProjectsDirectoryProjectOptions, requestOptions?: RequestOptions): Promise<ListResult<ProjectDirectoryEntry>> {
    return this.requestPaginated<ProjectDirectoryEntry>(
      {
        service: "Projects",
        operation: "ListProjectsDirectory",
        resourceType: "projects_directory",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects/directory.json", {
          ...init,
          params: {
            query: { "name_filter": options?.nameFilter, "show_archived_and_trashed": options?.showArchivedAndTrashed, view: options?.view, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the project directory: every project the current user can see in the — one page.
   *
   * The single-page read of {@link listProjectsDirectory}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.projects.listProjectsDirectoryPage();
   * if (first.next) {
   *   const second = await client.projects.listProjectsDirectoryPage({ continuation: first.next });
   * }
   * ```
   */
  async listProjectsDirectoryPage(options?: ListProjectsDirectoryPageProjectOptions, requestOptions?: RequestOptions): Promise<Page<ProjectDirectoryEntry>> {
    return this.requestPage<ProjectDirectoryEntry>(
      {
        service: "Projects",
        operation: "ListProjectsDirectory",
        resourceType: "projects_directory",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/projects/directory.json", {
          ...init,
          params: {
            query: { "name_filter": options?.nameFilter, "show_archived_and_trashed": options?.showArchivedAndTrashed, view: options?.view, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/directory.json", params: {} }, requestOptions
    );
  }

  /**
   * Get a single project by id
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Project
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.projects.get(123);
   * ```
   */
  async get(projectId: number, requestOptions?: RequestOptions): Promise<Project> {
    const response = await this.request<Project>(
      {
        service: "Projects",
        operation: "GetProject",
        resourceType: "project",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing project
   * @param projectId - The project ID
   * @param req - Project update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Project
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.projects.update(123, { name: "My example" });
   * ```
   */
  async update(projectId: number, req: UpdateProjectRequest, requestOptions?: RequestOptions): Promise<Project> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    const response = await this.request<Project>(
      {
        service: "Projects",
        operation: "UpdateProject",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}.json", {
          ...init,
          params: {
            path: { projectId },
          },
          body: {
            name: req.name,
            description: req.description,
            admissions: req.admissions,
            schedule_attributes: req.scheduleAttributes,
            wallpaper_mode: req.wallpaperMode,
            color: req.color,
            purpose: req.purpose,
            timesheet_enabled: req.timesheetEnabled,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Trash a project. Trashed items can be recovered.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.trash(123);
   * ```
   */
  async trash(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "TrashProject",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.DELETE("/projects/{projectId}.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Upload or replace the project's logo.
   * @param projectId - The project ID
   * @param file - File or Blob to upload
   * @param filename - Display name for the uploaded file
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.projects.updateProjectLogo(123, file);
   * ```
   */
  async updateProjectLogo(projectId: number, file: Blob | File, filename?: string, requestOptions?: RequestOptions): Promise<void> {
    const url = `${this.baseUrl}` +
      `/projects/${projectId}/logo.json`;
    return this.requestMultipartUpload(
      {
        service: "Projects",
        operation: "UpdateProjectLogo",
        resourceType: "project_logo",
        isMutation: true,
        projectId,
      },
      url,
      "PUT",
      file,
      "logo",
      filename,
      undefined,
      requestOptions,
    );
  }


  /**
   * Remove the project's logo. Wallpaper is unchanged.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.removeProjectLogo(123);
   * ```
   */
  async removeProjectLogo(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "RemoveProjectLogo",
        resourceType: "project_logo",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.DELETE("/projects/{projectId}/logo.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Record that the current user visited a project, moving it to the front of ListRecentProjects.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.recordProjectVisit(123);
   * ```
   */
  async recordProjectVisit(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "RecordProjectVisit",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.POST("/projects/{projectId}/recent_visit.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Restore a project to active status from trash as well as from the archive.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.unarchive(123);
   * ```
   */
  async unarchive(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "UnarchiveProject",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}/status/active.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Archive a project, removing it from the active project list.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.archive(123);
   * ```
   */
  async archive(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "ArchiveProject",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}/status/archived.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Upload or replace the project's wallpaper.
   * @param projectId - The project ID
   * @param file - File or Blob to upload
   * @param filename - Display name for the uploaded file
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.projects.updateProjectWallpaper(123, file);
   * ```
   */
  async updateProjectWallpaper(projectId: number, file: Blob | File, filename?: string, options?: UpdateProjectWallpaperProjectOptions, requestOptions?: RequestOptions): Promise<void> {
    const url = `${this.baseUrl}` +
      `/projects/${projectId}/wallpaper.json`;
    return this.requestMultipartUpload(
      {
        service: "Projects",
        operation: "UpdateProjectWallpaper",
        resourceType: "project_wallpaper",
        isMutation: true,
        projectId,
      },
      url,
      "PUT",
      file,
      "wallpaper",
      filename,
      { mode: options?.mode },
      requestOptions,
    );
  }


  /**
   * Remove the project's wallpaper.
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.projects.removeProjectWallpaper(123);
   * ```
   */
  async removeProjectWallpaper(projectId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Projects",
        operation: "RemoveProjectWallpaper",
        resourceType: "project_wallpaper",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.DELETE("/projects/{projectId}/wallpaper.json", {
          ...init,
          params: {
            path: { projectId },
          },
        })
      , requestOptions
    );
  }
}