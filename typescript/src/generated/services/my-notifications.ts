/**
 * MyNotifications service for the Basecamp API.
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
import type { UnreadLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Notification entity from the Basecamp API. */
export type Notification = components["schemas"]["Notification"];

/**
 * Request parameters for updateMyNotificationSettings.
 */
export interface UpdateMyNotificationSettingsMyNotificationRequest {
  /** Whether Pings sort above other notifications. */
  sortPingsFirst: boolean;
}

/**
 * Request parameters for snoozeMyNotifications.
 */
export interface SnoozeMyNotificationsMyNotificationRequest {
  /** How long to snooze for, in seconds. */
  duration: number;
}

/**
 * Options for myNotifications.
 */
export interface MyNotificationsMyNotificationOptions {
  /** Page number for paginating through read items. Defaults to 1. This
operation is not auto-paginated in any SDK, so a page is returned as
asked for and later pages are not followed. */
  page?: number;
  /** Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the
`scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated
bubble-ups endpoint (GetBubbleUps) to page through all current and
scheduled bubble-ups. */
  limitBubbleUps?: boolean;
}

/**
 * Options for bubbleUps.
 */
export interface BubbleUpsMyNotificationOptions extends PaginationOptions {
  /** Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for bubbleUpsPage: those of bubbleUps without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface BubbleUpsPageMyNotificationOptions extends Omit<BubbleUpsMyNotificationOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for markAsRead.
 */
export interface MarkAsReadMyNotificationRequest {
  /** Array of readable_sgid values identifying the items to mark as read.
At most 500 per request. */
  readables: string[];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for MyNotifications operations.
 */
export class MyNotificationsService extends BaseService {

  /**
   * Get the current user's notification settings: whether notifications are on,
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification_setting
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.myNotificationSettings();
   * ```
   */
  async myNotificationSettings(requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyNotificationSettingsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyNotificationSettingsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "GetMyNotificationSettings",
        resourceType: "my_notification_setting",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/notifications.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Turn the current user's notifications on. The answered `state` may still be off.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.enableMyNotifications();
   * ```
   */
  async enableMyNotifications(requestOptions?: RequestOptions): Promise<components["schemas"]["EnableMyNotificationsResponseContent"]> {
    const response = await this.request<components["schemas"]["EnableMyNotificationsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "EnableMyNotifications",
        resourceType: "my_notification",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/my/notifications.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Choose whether Pings come first among the current user's notifications.
   * @param req - My_notification_setting update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification_setting
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.updateMyNotificationSettings({ sortPingsFirst: true });
   * ```
   */
  async updateMyNotificationSettings(req: UpdateMyNotificationSettingsMyNotificationRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateMyNotificationSettingsResponseContent"]> {
    const response = await this.request<components["schemas"]["UpdateMyNotificationSettingsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "UpdateMyNotificationSettings",
        resourceType: "my_notification_setting",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/notifications.json", {
          ...init,
          body: {
            sort_pings_first: req.sortPingsFirst,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Turn the current user's notifications off until they turn them on again.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.disableMyNotifications();
   * ```
   */
  async disableMyNotifications(requestOptions?: RequestOptions): Promise<components["schemas"]["DisableMyNotificationsResponseContent"]> {
    const response = await this.request<components["schemas"]["DisableMyNotificationsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "DisableMyNotifications",
        resourceType: "my_notification",
        isMutation: true,
      },
      (init) =>
        this.client.DELETE("/my/notifications.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Snooze the current user's notifications for `duration` seconds.
   * @param req - My_notification request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.snoozeMyNotifications({ duration: 1 });
   * ```
   */
  async snoozeMyNotifications(req: SnoozeMyNotificationsMyNotificationRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["SnoozeMyNotificationsResponseContent"]> {
    const response = await this.request<components["schemas"]["SnoozeMyNotificationsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "SnoozeMyNotifications",
        resourceType: "my_notification",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/notifications/snooze.json", {
          ...init,
          body: {
            duration: req.duration,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the current user's notifications (the "Hey!" menu in Basecamp 4).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_notification
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.myNotifications();
   * ```
   */
  async myNotifications(options?: MyNotificationsMyNotificationOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyNotificationsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyNotificationsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "GetMyNotifications",
        resourceType: "my_notification",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/readings.json", {
          ...init,
          params: {
            query: { page: options?.page, "limit_bubble_ups": options?.limitBubbleUps },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Notification across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.bubbleUps();
   * ```
   */
  async bubbleUps(options?: BubbleUpsMyNotificationOptions, requestOptions?: RequestOptions): Promise<ListResult<Notification>> {
    return this.requestPaginated<Notification>(
      {
        service: "MyNotifications",
        operation: "GetBubbleUps",
        resourceType: "bubble_up",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/readings/bubble_ups.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get the current user's current and scheduled bubble-ups (paginated, 50 per page). — one page.
   *
   * The single-page read of {@link bubbleUps}: exactly one request, no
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
   * const first = await client.myNotifications.bubbleUpsPage();
   * if (first.next) {
   *   const second = await client.myNotifications.bubbleUpsPage({ continuation: first.next });
   * }
   * ```
   */
  async bubbleUpsPage(options?: BubbleUpsPageMyNotificationOptions, requestOptions?: RequestOptions): Promise<Page<Notification>> {
    return this.requestPage<Notification>(
      {
        service: "MyNotifications",
        operation: "GetBubbleUps",
        resourceType: "bubble_up",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/readings/bubble_ups.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/my/readings/bubble_ups.json", params: {} }, requestOptions
    );
  }

  /**
   * Get what is unread for the current user, one short entry each: enough to
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of results
   *
   * @example
   * ```ts
   * const result = await client.myNotifications.myUnreads();
   * ```
   */
  async myUnreads(requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyUnreadsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyUnreadsResponseContent"]>(
      {
        service: "MyNotifications",
        operation: "GetMyUnreads",
        resourceType: "my_unread",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/unreads.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Mark specified items as read
   * @param req - Resource request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myNotifications.markAsRead({ readables: [1234] });
   * ```
   */
  async markAsRead(req: MarkAsReadMyNotificationRequest, requestOptions?: RequestOptions): Promise<void> {
    if (!req.readables) {
      throw Errors.validation("Readables is required");
    }
    await this.request(
      {
        service: "MyNotifications",
        operation: "MarkAsRead",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/unreads.json", {
          ...init,
          body: {
            readables: req.readables,
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark one readable unread for the current user, by its `readable_sgid`.
   * @param readableSgid - The readable's signed global id (`readable_sgid`).
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myNotifications.markReadableUnread("example");
   * ```
   */
  async markReadableUnread(readableSgid: string, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MyNotifications",
        operation: "MarkReadableUnread",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/my/unreads/{readableSgid}.json", {
          ...init,
          params: {
            path: { readableSgid },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark one readable unread for the current user, by its `readable_sgid`.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Unread link.
   * @param link - A UnreadLink read from a model, or rebuilt with `unreadLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Unread link of this client's origin and account
   */
  async markReadableUnreadByLink(link: UnreadLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Unread", "my/unreads/*");
    const info = {
      service: "MyNotifications",
      operation: "MarkReadableUnread",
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
   * Mark one readable read for the current user, by its `readable_sgid`.
   * @param readableSgid - The readable's signed global id (`readable_sgid`).
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myNotifications.markReadableRead("example");
   * ```
   */
  async markReadableRead(readableSgid: string, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MyNotifications",
        operation: "MarkReadableRead",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.DELETE("/my/unreads/{readableSgid}.json", {
          ...init,
          params: {
            path: { readableSgid },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark one readable read for the current user, by its `readable_sgid`.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Unread link.
   * @param link - A UnreadLink read from a model, or rebuilt with `unreadLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Unread link of this client's origin and account
   */
  async markReadableReadByLink(link: UnreadLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Unread", "my/unreads/*");
    const info = {
      service: "MyNotifications",
      operation: "MarkReadableRead",
      resourceType: "resource",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }
}