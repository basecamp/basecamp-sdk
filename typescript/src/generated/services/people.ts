/**
 * People service for the Basecamp API.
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

// =============================================================================
// Types
// =============================================================================

/** PingAutocompletable entity from the Basecamp API. */
export type PingAutocompletable = components["schemas"]["PingAutocompletable"];
/** Person entity from the Basecamp API. */
export type Person = components["schemas"]["Person"];

/**
 * Options for listProjectAutocompletables.
 */
export interface ListProjectAutocompletablesPeopleOptions {
  /** `users` for everyone, clients included, or `team_users` to leave out
clients. Omitted or unrecognized, `users`. */
  peopleScope?: string;
  /** Follow the people with the account's groups that have someone among them. */
  includeGroups?: boolean;
  /** Leave out agents. */
  excludeAgents?: boolean;
  /** Picking people to mention: a project template, where mentions aren't
allowed, answers an empty list. */
  mentionable?: boolean;
}

/**
 * Options for listPingable.
 */
export interface ListPingablePeopleOptions extends PaginationOptions {
}

/**
 * Options for listPingablePage: those of listPingable without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPingablePagePeopleOptions extends Omit<ListPingablePeopleOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for updateMyPreferences.
 */
export interface UpdateMyPreferencesPeopleRequest {
  /** Person */
  person: components["schemas"]["PreferencesPayload"];
}

/**
 * Request parameters for updateMyProfile.
 */
export interface UpdateMyProfilePeopleRequest {
  /** Display name */
  name?: string;
  /** The person's login address. A Basecamp API token (`bc_at_…`) can't change
it: a different address is refused with 403 and nothing is saved. Change it
in Basecamp on the web. */
  emailAddress?: string;
  /** Title */
  title?: string;
  /** Bio */
  bio?: string;
  /** Location */
  location?: string;
  /** Time zone name */
  timeZoneName?: string;
  /** First week day */
  firstWeekDay?: components["schemas"]["FirstWeekDay"];
  /** Time format */
  timeFormat?: string;
}

/**
 * Options for list.
 */
export interface ListPeopleOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPagePeopleOptions extends Omit<ListPeopleOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for enableOutOfOffice.
 */
export interface EnableOutOfOfficePeopleRequest {
  /** Out of office */
  outOfOffice: components["schemas"]["OutOfOfficePayload"];
}

/**
 * Options for listForProject.
 */
export interface ListForProjectPeopleOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listForProjectPage: those of listForProject without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListForProjectPagePeopleOptions extends Omit<ListForProjectPeopleOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for updateProjectClientAccess.
 */
export interface UpdateProjectClientAccessPeopleRequest {
  /** Existing client people IDs to add to the project. */
  grant?: number[];
  /** Client people IDs to remove from the project. */
  revoke?: number[];
  /** New clients to invite by email. */
  create?: components["schemas"]["CreateClientRequest"][];
}

/**
 * Request parameters for updateProjectAccess.
 */
export interface UpdateProjectAccessPeopleRequest {
  /** Grant */
  grant?: number[];
  /** Revoke */
  revoke?: number[];
  /** Create */
  create?: components["schemas"]["CreatePersonRequest"][];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for People operations.
 */
export class PeopleService extends BaseService {

  /**
   * List the people, and optionally the groups, who can be mentioned or assigned
   * @param projectId - The project ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of PingAutocompletable
   *
   * @example
   * ```ts
   * const result = await client.people.listProjectAutocompletables(123);
   *
   * // With options
   * const filtered = await client.people.listProjectAutocompletables(123, { peopleScope: "example" });
   * ```
   */
  async listProjectAutocompletables(projectId: number, options?: ListProjectAutocompletablesPeopleOptions, requestOptions?: RequestOptions): Promise<PingAutocompletable[]> {
    const response = await this.request<PingAutocompletable[]>(
      {
        service: "People",
        operation: "ListProjectAutocompletables",
        resourceType: "project_autocompletable",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/autocompletables/buckets/{projectId}/people.json", {
          ...init,
          params: {
            path: { projectId },
            query: { "people_scope": options?.peopleScope, "include_groups": options?.includeGroups, "exclude_agents": options?.excludeAgents, mentionable: options?.mentionable },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * List all account users who can be pinged
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Person across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.people.listPingable();
   * ```
   */
  async listPingable(options?: ListPingablePeopleOptions, requestOptions?: RequestOptions): Promise<ListResult<Person>> {
    return this.requestPaginated<Person>(
      {
        service: "People",
        operation: "ListPingablePeople",
        resourceType: "pingable_people",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/circles/people.json", {
          ...init,
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List all account users who can be pinged — one page.
   *
   * The single-page read of {@link listPingable}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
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
   * const first = await client.people.listPingablePage();
   * if (first.next) {
   *   const second = await client.people.listPingablePage({ continuation: first.next });
   * }
   * ```
   */
  async listPingablePage(options?: ListPingablePagePeopleOptions, requestOptions?: RequestOptions): Promise<Page<Person>> {
    return this.requestPage<Person>(
      {
        service: "People",
        operation: "ListPingablePeople",
        resourceType: "pingable_people",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/circles/people.json", {
          ...init,
        })
      , options?.continuation, { path: "/circles/people.json", params: {} }, requestOptions
    );
  }

  /**
   * Upload or replace the caller's own avatar.
   * @param file - File or Blob to upload
   * @param filename - Display name for the uploaded file
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.people.updateMyAvatar(file);
   * ```
   */
  async updateMyAvatar(file: Blob | File, filename?: string, requestOptions?: RequestOptions): Promise<void> {
    const url = `${this.baseUrl}` +
      `/my/avatar.json`;
    return this.requestMultipartUpload(
      {
        service: "People",
        operation: "UpdateMyAvatar",
        resourceType: "my_avatar",
        isMutation: true,
      },
      url,
      "PUT",
      file,
      "avatar",
      filename,
      undefined,
      requestOptions,
    );
  }


  /**
   * Remove the caller's own avatar, leaving their initials.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.people.deleteMyAvatar();
   * ```
   */
  async deleteMyAvatar(requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "People",
        operation: "DeleteMyAvatar",
        resourceType: "my_avatar",
        isMutation: true,
      },
      (init) =>
        this.client.DELETE("/my/avatar.json", {
          ...init,
        })
      , requestOptions
    );
  }

  /**
   * Get the current user's preferences
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_preference
   *
   * @example
   * ```ts
   * const result = await client.people.myPreferences();
   * ```
   */
  async myPreferences(requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyPreferencesResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyPreferencesResponseContent"]>(
      {
        service: "People",
        operation: "GetMyPreferences",
        resourceType: "my_preference",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/preferences.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update the current user's preferences.
   * @param req - My_preference update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_preference
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.people.updateMyPreferences({ person: {  } });
   * ```
   */
  async updateMyPreferences(req: UpdateMyPreferencesPeopleRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateMyPreferencesResponseContent"]> {
    if (!req.person) {
      throw Errors.validation("Person is required");
    }
    const response = await this.request<components["schemas"]["UpdateMyPreferencesResponseContent"]>(
      {
        service: "People",
        operation: "UpdateMyPreferences",
        resourceType: "my_preference",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/preferences.json", {
          ...init,
          body: {
            person: req.person,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the current authenticated user's profile
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Person
   *
   * @example
   * ```ts
   * const result = await client.people.me();
   * ```
   */
  async me(requestOptions?: RequestOptions): Promise<Person> {
    const response = await this.request<Person>(
      {
        service: "People",
        operation: "GetMyProfile",
        resourceType: "my_profile",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/profile.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update the current authenticated user's profile
   * @param req - My_profile update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.people.updateMyProfile({ name: "My example" });
   * ```
   */
  async updateMyProfile(req: UpdateMyProfilePeopleRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "People",
        operation: "UpdateMyProfile",
        resourceType: "my_profile",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/profile.json", {
          ...init,
          body: {
            name: req.name,
            email_address: req.emailAddress,
            title: req.title,
            bio: req.bio,
            location: req.location,
            time_zone_name: req.timeZoneName,
            first_week_day: req.firstWeekDay,
            time_format: req.timeFormat,
          },
        })
      , requestOptions
    );
  }

  /**
   * List all people visible to the current user
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Person across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.people.list();
   *
   * // With options
   * const filtered = await client.people.list({ page: 1 });
   * ```
   */
  async list(options?: ListPeopleOptions, requestOptions?: RequestOptions): Promise<ListResult<Person>> {
    return this.requestPaginated<Person>(
      {
        service: "People",
        operation: "ListPeople",
        resourceType: "people",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/people.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all people visible to the current user — one page.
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
   * const first = await client.people.listPage();
   * if (first.next) {
   *   const second = await client.people.listPage({ continuation: first.next });
   * }
   * ```
   */
  async listPage(options?: ListPagePeopleOptions, requestOptions?: RequestOptions): Promise<Page<Person>> {
    return this.requestPage<Person>(
      {
        service: "People",
        operation: "ListPeople",
        resourceType: "people",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/people.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/people.json", params: {} }, requestOptions
    );
  }

  /**
   * Get a person by ID
   * @param personId - The person ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Person
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.people.get(123);
   * ```
   */
  async get(personId: number, requestOptions?: RequestOptions): Promise<Person> {
    const response = await this.request<Person>(
      {
        service: "People",
        operation: "GetPerson",
        resourceType: "person",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/people/{personId}.json", {
          ...init,
          params: {
            path: { personId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the out of office status for a person
   * @param personId - The person ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The out_of_office
   *
   * @example
   * ```ts
   * const result = await client.people.outOfOffice(123);
   * ```
   */
  async outOfOffice(personId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetOutOfOfficeResponseContent"]> {
    const response = await this.request<components["schemas"]["GetOutOfOfficeResponseContent"]>(
      {
        service: "People",
        operation: "GetOutOfOffice",
        resourceType: "out_of_office",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/people/{personId}/out_of_office.json", {
          ...init,
          params: {
            path: { personId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Enable or replace out of office for a person.
   * @param personId - The person ID
   * @param req - Out_of_office request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The out_of_office
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.people.enableOutOfOffice(123, { outOfOffice: { start_date: "2025-06-01", end_date: "2025-06-01" } });
   * ```
   */
  async enableOutOfOffice(personId: number, req: EnableOutOfOfficePeopleRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["EnableOutOfOfficeResponseContent"]> {
    if (!req.outOfOffice) {
      throw Errors.validation("Out of office is required");
    }
    const response = await this.request<components["schemas"]["EnableOutOfOfficeResponseContent"]>(
      {
        service: "People",
        operation: "EnableOutOfOffice",
        resourceType: "out_of_office",
        isMutation: true,
        resourceId: personId,
      },
      (init) =>
        this.client.POST("/people/{personId}/out_of_office.json", {
          ...init,
          params: {
            path: { personId },
          },
          body: {
            out_of_office: req.outOfOffice,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Disable out of office for a person.
   * @param personId - The person ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.people.disableOutOfOffice(123);
   * ```
   */
  async disableOutOfOffice(personId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "People",
        operation: "DisableOutOfOffice",
        resourceType: "out_of_office",
        isMutation: true,
        resourceId: personId,
      },
      (init) =>
        this.client.DELETE("/people/{personId}/out_of_office.json", {
          ...init,
          params: {
            path: { personId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Enable clients on a project so client users can be added to it
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The project
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.people.enableProjectClients(123);
   * ```
   */
  async enableProjectClients(projectId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["EnableProjectClientsResponseContent"]> {
    const response = await this.request<components["schemas"]["EnableProjectClientsResponseContent"]>(
      {
        service: "People",
        operation: "EnableProjectClients",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.POST("/projects/{projectId}/client_enablement.json", {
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
   * Disable clients on a project
   * @param projectId - The project ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The project
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.people.disableProjectClients(123);
   * ```
   */
  async disableProjectClients(projectId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["DisableProjectClientsResponseContent"]> {
    const response = await this.request<components["schemas"]["DisableProjectClientsResponseContent"]>(
      {
        service: "People",
        operation: "DisableProjectClients",
        resourceType: "project",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.DELETE("/projects/{projectId}/client_enablement.json", {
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
   * List all active people on a project
   * @param projectId - The project ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Person across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.people.listForProject(123);
   *
   * // With options
   * const filtered = await client.people.listForProject(123, { page: 1 });
   * ```
   */
  async listForProject(projectId: number, options?: ListForProjectPeopleOptions, requestOptions?: RequestOptions): Promise<ListResult<Person>> {
    return this.requestPaginated<Person>(
      {
        service: "People",
        operation: "ListProjectPeople",
        resourceType: "project_people",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/people.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all active people on a project — one page.
   *
   * The single-page read of {@link listForProject}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param projectId - The project ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.people.listForProjectPage(123);
   * if (first.next) {
   *   const second = await client.people.listForProjectPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listForProjectPage(projectId: number, options?: ListForProjectPagePeopleOptions, requestOptions?: RequestOptions): Promise<Page<Person>> {
    return this.requestPage<Person>(
      {
        service: "People",
        operation: "ListProjectPeople",
        resourceType: "project_people",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/people.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/{projectId}/people.json", params: { projectId } }, requestOptions
    );
  }

  /**
   * Update project client access (grant/revoke/create client users)
   * @param projectId - The project ID
   * @param req - Project_access update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The project_access
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.people.updateProjectClientAccess(123, { grant: [1234] });
   * ```
   */
  async updateProjectClientAccess(projectId: number, req: UpdateProjectClientAccessPeopleRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateProjectClientAccessResponseContent"]> {
    const response = await this.request<components["schemas"]["UpdateProjectClientAccessResponseContent"]>(
      {
        service: "People",
        operation: "UpdateProjectClientAccess",
        resourceType: "project_access",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}/people/client_users.json", {
          ...init,
          params: {
            path: { projectId },
          },
          body: {
            grant: req.grant,
            revoke: req.revoke,
            create: req.create,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update project access (grant/revoke/create people)
   * @param projectId - The project ID
   * @param req - Project_access update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The project_access
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.people.updateProjectAccess(123, { grant: [1234] });
   * ```
   */
  async updateProjectAccess(projectId: number, req: UpdateProjectAccessPeopleRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateProjectAccessResponseContent"]> {
    const response = await this.request<components["schemas"]["UpdateProjectAccessResponseContent"]>(
      {
        service: "People",
        operation: "UpdateProjectAccess",
        resourceType: "project_access",
        isMutation: true,
        projectId,
      },
      (init) =>
        this.client.PUT("/projects/{projectId}/people/users.json", {
          ...init,
          params: {
            path: { projectId },
          },
          body: {
            grant: req.grant,
            revoke: req.revoke,
            create: req.create,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List people who can be assigned todos
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of Person
   *
   * @example
   * ```ts
   * const result = await client.people.listAssignable();
   * ```
   */
  async listAssignable(requestOptions?: RequestOptions): Promise<Person[]> {
    const response = await this.request<Person[]>(
      {
        service: "People",
        operation: "ListAssignablePeople",
        resourceType: "assignable_people",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/todos/assigned.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }
}