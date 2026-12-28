/**
 * Internal service for the Basecamp API.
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


/**
 * Request parameters for createDevice.
 */
export interface CreateDeviceInternalRequest {
  /** The device's name as the person would recognize it ("Annie's iPhone"). */
  name: string;
  /** The push token APNs or FCM issued for this install. */
  token: string;
  /** Which push service `token` belongs to. */
  platform: components["schemas"]["DevicePlatform"];
  /** A stable identifier the app keeps for this install; the upsert key. */
  uuid: string;
}

/**
 * Request parameters for updateDevice.
 */
export interface UpdateDeviceInternalRequest {
  /** The device's name as the person would recognize it. */
  name?: string;
  /** The push token APNs or FCM issued for this install. */
  token?: string;
  /** Which push service `token` belongs to. */
  platform?: components["schemas"]["DevicePlatform"];
  /** The install's stable identifier, the key CreateDevice upserts on. */
  uuid?: string;
}

/**
 * Request parameters for createReply.
 */
export interface CreateReplyInternalRequest {
  /** The reply's text: the new comment's content, or the new chat line's. */
  content: string;
}

/**
 * Options for navigationPings.
 */
export interface NavigationPingsInternalOptions {
  /** How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range. */
  limit?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Internal operations.
 *
 * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
 */
export class InternalService extends BaseService {

  /**
   * Register this device for push notifications on the current user in this
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param req - Device creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The device
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.internal.createDevice({ name: "My example", token: "example", platform: "ios", uuid: "example" });
   * ```
   */
  async createDevice(req: CreateDeviceInternalRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["CreateDeviceResponseContent"]> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    if (!req.token) {
      throw Errors.validation("Token is required");
    }
    if (!req.platform) {
      throw Errors.validation("Platform is required");
    }
    if (!req.uuid) {
      throw Errors.validation("Uuid is required");
    }
    const response = await this.request<components["schemas"]["CreateDeviceResponseContent"]>(
      {
        service: "Internal",
        operation: "CreateDevice",
        resourceType: "device",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/internal/devices.json", {
          ...init,
          body: {
            name: req.name,
            token: req.token,
            platform: req.platform,
            uuid: req.uuid,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get one of the current user's registered devices. Internal: Basecamp's own
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param deviceId - The device ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The device
   *
   * @example
   * ```ts
   * const result = await client.internal.device(123);
   * ```
   */
  async device(deviceId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["GetDeviceResponseContent"]> {
    const response = await this.request<components["schemas"]["GetDeviceResponseContent"]>(
      {
        service: "Internal",
        operation: "GetDevice",
        resourceType: "device",
        isMutation: false,
        resourceId: deviceId,
      },
      (init) =>
        this.client.GET("/internal/devices/{deviceId}.json", {
          ...init,
          params: {
            path: { deviceId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update one of the current user's registered devices: only the members sent
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param deviceId - The device ID
   * @param req - Device update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.internal.updateDevice(123, { name: "My example" });
   * ```
   */
  async updateDevice(deviceId: number, req: UpdateDeviceInternalRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Internal",
        operation: "UpdateDevice",
        resourceType: "device",
        isMutation: true,
        resourceId: deviceId,
      },
      (init) =>
        this.client.PUT("/internal/devices/{deviceId}.json", {
          ...init,
          params: {
            path: { deviceId },
          },
          body: {
            name: req.name,
            token: req.token,
            platform: req.platform,
            uuid: req.uuid,
          },
        })
      , requestOptions
    );
  }

  /**
   * Unregister one of the current user's devices, so it gets no more push
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param deviceId - The device ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.internal.deleteDevice(123);
   * ```
   */
  async deleteDevice(deviceId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Internal",
        operation: "DeleteDevice",
        resourceType: "device",
        isMutation: true,
        resourceId: deviceId,
      },
      (init) =>
        this.client.DELETE("/internal/devices/{deviceId}.json", {
          ...init,
          params: {
            path: { deviceId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Reply to a recording from its push notification. 204 even when nothing is made.
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param recordingId - The recording the notification is about.
   * @param req - Reply creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * await client.internal.createReply(123, { content: "Hello world" });
   * ```
   */
  async createReply(recordingId: number, req: CreateReplyInternalRequest, requestOptions?: RequestOptions): Promise<void> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    await this.request(
      {
        service: "Internal",
        operation: "CreateReply",
        resourceType: "reply",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/internal/replies/{recordingId}.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            content: req.content,
          },
        })
      , requestOptions
    );
  }

  /**
   * Get the navigation menu's assignments: the current user's prioritized
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The navigation_assignment
   *
   * @example
   * ```ts
   * const result = await client.internal.navigationAssignments();
   * ```
   */
  async navigationAssignments(requestOptions?: RequestOptions): Promise<components["schemas"]["GetNavigationAssignmentsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetNavigationAssignmentsResponseContent"]>(
      {
        service: "Internal",
        operation: "GetNavigationAssignments",
        resourceType: "navigation_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/navigation/assignment.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the navigation menu's Pings: the current user's unread Pings and, when
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The navigation_ping
   *
   * @example
   * ```ts
   * const result = await client.internal.navigationPings();
   * ```
   */
  async navigationPings(options?: NavigationPingsInternalOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetNavigationPingsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetNavigationPingsResponseContent"]>(
      {
        service: "Internal",
        operation: "GetNavigationPings",
        resourceType: "navigation_ping",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/navigation/pings.json", {
          ...init,
          params: {
            query: { limit: options?.limit },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the time zone to offer a device in another one, or nothing if none is.
   *
   * Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
   * @param deviceTimeZoneName - The device's IANA time zone, such as `Asia/Tokyo`.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The time_zone_suggestion, or undefined when there is none
   *
   * @example
   * ```ts
   * const result = await client.internal.timeZoneSuggestion("device_time_zone_name");
   * ```
   */
  async timeZoneSuggestion(deviceTimeZoneName: string, requestOptions?: RequestOptions): Promise<components["schemas"]["GetTimeZoneSuggestionResponseContent"] | undefined> {
    const response = await this.request<components["schemas"]["GetTimeZoneSuggestionResponseContent"]>(
      {
        service: "Internal",
        operation: "GetTimeZoneSuggestion",
        resourceType: "time_zone_suggestion",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/time_zone_suggestion.json", {
          ...init,
          params: {
            query: { "device_time_zone_name": deviceTimeZoneName },
          },
        })
      , requestOptions
    );
    return response;
  }
}