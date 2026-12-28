/**
 * Subscriptions service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import type { SubscriptionLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Subscription entity from the Basecamp API. */
export type Subscription = components["schemas"]["Subscription"];

/**
 * Options for get.
 */
export interface GetSubscriptionOptions {
  /** Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page
past the last one has none. */
  page?: number;
}

/**
 * Request parameters for update.
 */
export interface UpdateSubscriptionRequest {
  /** Subscriptions */
  subscriptions?: number[];
  /** Unsubscriptions */
  unsubscriptions?: number[];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Subscriptions operations.
 */
export class SubscriptionsService extends BaseService {

  /**
   * Get subscription information for a recording.
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subscription
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.subscriptions.get(123);
   * ```
   */
  async get(recordingId: number, options?: GetSubscriptionOptions, requestOptions?: RequestOptions): Promise<Subscription> {
    const response = await this.request<Subscription>(
      {
        service: "Subscriptions",
        operation: "GetSubscription",
        resourceType: "subscription",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/subscription.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: options?.page },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get subscription information for a recording.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Subscription link.
   * @param link - A SubscriptionLink read from a model, or rebuilt with `subscriptionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link get} returns
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Subscription link of this client's origin and account
   */
  async getByLink(link: SubscriptionLink, requestOptions?: RequestOptions): Promise<Subscription> {
    const url = this.resolveLink(link, "Subscription", "subscription");
    const info = {
      service: "Subscriptions",
      operation: "GetSubscription",
      resourceType: "subscription",
      isMutation: false,
    };
    const response = await this.request<Subscription>(
      info,
      (init) => this.sendLink<Subscription>("GET", info, url, init),
      requestOptions,
    );
    return response;
  }

  /**
   * Subscribe the current user to a recording
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subscription
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.subscriptions.subscribe(123);
   * ```
   */
  async subscribe(recordingId: number, requestOptions?: RequestOptions): Promise<Subscription> {
    const response = await this.request<Subscription>(
      {
        service: "Subscriptions",
        operation: "Subscribe",
        resourceType: "resource",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/subscription.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Subscribe the current user to a recording
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Subscription link.
   * @param link - A SubscriptionLink read from a model, or rebuilt with `subscriptionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link subscribe} returns
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Subscription link of this client's origin and account
   */
  async subscribeByLink(link: SubscriptionLink, requestOptions?: RequestOptions): Promise<Subscription> {
    const url = this.resolveLink(link, "Subscription", "subscription");
    const info = {
      service: "Subscriptions",
      operation: "Subscribe",
      resourceType: "resource",
      isMutation: true,
    };
    const response = await this.request<Subscription>(
      info,
      (init) => this.sendLink<Subscription>("POST", info, url, init),
      requestOptions,
    );
    return response;
  }

  /**
   * Update subscriptions by adding or removing specific users
   * @param recordingId - The recording ID
   * @param req - Subscription update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subscription
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.subscriptions.update(123, { subscriptions: [1234] });
   * ```
   */
  async update(recordingId: number, req: UpdateSubscriptionRequest, requestOptions?: RequestOptions): Promise<Subscription> {
    const response = await this.request<Subscription>(
      {
        service: "Subscriptions",
        operation: "UpdateSubscription",
        resourceType: "subscription",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.PUT("/recordings/{recordingId}/subscription.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            subscriptions: req.subscriptions,
            unsubscriptions: req.unsubscriptions,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update subscriptions by adding or removing specific users
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Subscription link.
   * @param link - A SubscriptionLink read from a model, or rebuilt with `subscriptionLink(url)`
   * @param req - The request body, exactly as {@link update} takes it
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link update} returns
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Subscription link of this client's origin and account
   */
  async updateByLink(link: SubscriptionLink, req: UpdateSubscriptionRequest, requestOptions?: RequestOptions): Promise<Subscription> {
    const url = this.resolveLink(link, "Subscription", "subscription");
    const info = {
      service: "Subscriptions",
      operation: "UpdateSubscription",
      resourceType: "subscription",
      isMutation: true,
    };
    const response = await this.request<Subscription>(
      info,
      (init) => this.sendLink<Subscription>("PUT", info, url, init, {
          subscriptions: req.subscriptions,
          unsubscriptions: req.unsubscriptions,
        }),
      requestOptions,
    );
    return response;
  }

  /**
   * Unsubscribe the current user from a recording
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.subscriptions.unsubscribe(123);
   * ```
   */
  async unsubscribe(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Subscriptions",
        operation: "Unsubscribe",
        resourceType: "resource",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.DELETE("/recordings/{recordingId}/subscription.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Unsubscribe the current user from a recording
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Subscription link.
   * @param link - A SubscriptionLink read from a model, or rebuilt with `subscriptionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Subscription link of this client's origin and account
   */
  async unsubscribeByLink(link: SubscriptionLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Subscription", "subscription");
    const info = {
      service: "Subscriptions",
      operation: "Unsubscribe",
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