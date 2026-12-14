/**
 * Pings service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { Errors } from "../../errors.js";

// =============================================================================
// Types
// =============================================================================

/** PingAutocompletable entity from the Basecamp API. */
export type PingAutocompletable = components["schemas"]["PingAutocompletable"];

/**
 * Options for listPingAutocompletables.
 */
export interface ListPingAutocompletablesPingOptions {
  /** Leave out existing Pings; groups of the offered people stay. False or omitted includes them. */
  peopleOnly?: boolean;
  /** Offer existing group Pings as `circle` entries and add `rank` to every entry. */
  includeCircleEntries?: boolean;
  /** With include_circle_entries, also offer group Pings nobody has named. */
  includeUnnamedCircles?: boolean;
}

/**
 * Request parameters for create.
 */
export interface CreatePingRequest {
  /** Person ids of the people to ping. People the caller cannot reach are
dropped. */
  userIds: number[];
  /** Create a new group even when a Ping with exactly these people exists. */
  newGroup?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Pings operations.
 */
export class PingsService extends BaseService {

  /**
   * List the people, groups and Pings the current user can start a Ping with:
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of PingAutocompletable
   *
   * @example
   * ```ts
   * const result = await client.pings.listPingAutocompletables();
   *
   * // With options
   * const filtered = await client.pings.listPingAutocompletables({ peopleOnly: true });
   * ```
   */
  async listPingAutocompletables(options?: ListPingAutocompletablesPingOptions, requestOptions?: RequestOptions): Promise<PingAutocompletable[]> {
    const response = await this.request<PingAutocompletable[]>(
      {
        service: "Pings",
        operation: "ListPingAutocompletables",
        resourceType: "ping_autocompletable",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/autocompletables/circles/people.json", {
          ...init,
          params: {
            query: { "people_only": options?.peopleOnly, "include_circle_entries": options?.includeCircleEntries, "include_unnamed_circles": options?.includeUnnamedCircles },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Get Pings: the caller's active Pings that have a line in them, most
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of results
   *
   * @example
   * ```ts
   * const result = await client.pings.list();
   * ```
   */
  async list(requestOptions?: RequestOptions): Promise<components["schemas"]["ListPingsResponseContent"]> {
    const response = await this.request<components["schemas"]["ListPingsResponseContent"]>(
      {
        service: "Pings",
        operation: "ListPings",
        resourceType: "ping",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/circles.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Create a Ping with people, or return the one that already holds exactly
   * @param req - Ping creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ping
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.pings.create({ userIds: [1234] });
   * ```
   */
  async create(req: CreatePingRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreatePingResponseContent"]> {
    if (!req.userIds) {
      throw Errors.validation("User ids is required");
    }
    const response = await this.request<components["schemas"]["CreatePingResponseContent"]>(
      {
        service: "Pings",
        operation: "CreatePing",
        resourceType: "ping",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/circles.json", {
          ...init,
          body: {
            user_ids: req.userIds,
            new_group: req.newGroup,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a Ping by its id, which is its bucket's id.
   * @param pingId - A Ping's id is the id of the bucket that holds it (the bucket type is
"Circle", which is also the wire path), so the `bucket.id` a Ping's
recordings carry is the id GetPing takes.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ping
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.pings.get(123);
   * ```
   */
  async get(pingId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetPingResponseContent"]> {
    const response = await this.request<components["schemas"]["GetPingResponseContent"]>(
      {
        service: "Pings",
        operation: "GetPing",
        resourceType: "ping",
        isMutation: false,
        resourceId: pingId,
      },
      (init) =>
        this.client.GET("/circles/{pingId}.json", {
          ...init,
          params: {
            path: { pingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Find the group Pings that already hold everyone someone is about to ping,
   * @param personIds - Person ids of the people to ping, at most 20. The caller is counted in
whether or not their own id is among them.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The matching_ping_group
   *
   * @example
   * ```ts
   * const result = await client.pings.matchingPingGroups("person_ids");
   * ```
   */
  async matchingPingGroups(personIds: number[], requestOptions?: RequestOptions): Promise<components["schemas"]["GetMatchingPingGroupsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMatchingPingGroupsResponseContent"]>(
      {
        service: "Pings",
        operation: "GetMatchingPingGroups",
        resourceType: "matching_ping_group",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/sidebar/circles/group_matches.json", {
          ...init,
          params: {
            query: { "person_ids[]": personIds },
          },
        })
      , requestOptions
    );
    return response;
  }
}