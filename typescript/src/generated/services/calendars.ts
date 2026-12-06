/**
 * Calendars service for the Basecamp API.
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

/** Calendar entity from the Basecamp API. */
export type Calendar = components["schemas"]["Calendar"];

/**
 * Request parameters for updateCalendar.
 */
export interface UpdateCalendarCalendarRequest {
  /** The writable calendar payload — the wire body is the nested
{calendar: {color}} envelope. */
  calendar: components["schemas"]["CalendarAttributes"];
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Calendars operations.
 */
export class CalendarsService extends BaseService {

  /**
   * Get a calendar by its bucket id. A Calendar is a top-level BC5 bucketable
   * @param calendarId - The calendar ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Calendar
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.calendars.getCalendar(123);
   * ```
   */
  async getCalendar(calendarId: number, requestOptions?: RequestOptions): Promise<Calendar> {
    const response = await this.request<Calendar>(
      {
        service: "Calendars",
        operation: "GetCalendar",
        resourceType: "calendar",
        isMutation: false,
        resourceId: calendarId,
      },
      (init) =>
        this.client.GET("/calendars/{calendarId}.json", {
          ...init,
          params: {
            path: { calendarId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a calendar's display color. An unknown color returns 422 with a JSON
   * @param calendarId - The calendar ID
   * @param req - Calendar update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Calendar
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.calendars.updateCalendar(123, { calendar: { color: "example" } });
   * ```
   */
  async updateCalendar(calendarId: number, req: UpdateCalendarCalendarRequest, requestOptions?: RequestOptions): Promise<Calendar> {
    if (!req.calendar) {
      throw Errors.validation("Calendar is required");
    }
    const response = await this.request<Calendar>(
      {
        service: "Calendars",
        operation: "UpdateCalendar",
        resourceType: "calendar",
        isMutation: true,
        resourceId: calendarId,
      },
      (init) =>
        this.client.PUT("/calendars/{calendarId}.json", {
          ...init,
          params: {
            path: { calendarId },
          },
          body: {
            calendar: req.calendar,
          },
        })
      , requestOptions
    );
    return response;
  }
}