# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MyNotifications operations
    #
    # @generated from OpenAPI spec
    class MyNotificationsService < BaseService

      # Get the current user's notification settings: whether notifications are on,
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_notification_settings(request_options: nil)
        with_operation(service: "mynotifications", operation: "get_my_notification_settings", is_mutation: false) do
          http_get("/my/notifications.json", operation: "GetMyNotificationSettings", request_options: request_options).json(operation: "GetMyNotificationSettings")
        end
      end

      # Turn the current user's notifications on. The answered `state` may still be off.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def enable_my_notifications(request_options: nil)
        with_operation(service: "mynotifications", operation: "enable_my_notifications", is_mutation: true) do
          http_post("/my/notifications.json", operation: "EnableMyNotifications", request_options: request_options).json(operation: "EnableMyNotifications")
        end
      end

      # Choose whether Pings come first among the current user's notifications.
      # @param sort_pings_first [Boolean] Whether Pings sort above other notifications.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_my_notification_settings(sort_pings_first:, request_options: nil)
        with_operation(service: "mynotifications", operation: "update_my_notification_settings", is_mutation: true) do
          http_put("/my/notifications.json", body: compact_params(sort_pings_first: sort_pings_first), operation: "UpdateMyNotificationSettings", request_options: request_options).json(operation: "UpdateMyNotificationSettings")
        end
      end

      # Turn the current user's notifications off until they turn them on again.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def disable_my_notifications(request_options: nil)
        with_operation(service: "mynotifications", operation: "disable_my_notifications", is_mutation: true) do
          http_delete("/my/notifications.json", operation: "DisableMyNotifications", request_options: request_options).json(operation: "DisableMyNotifications")
        end
      end

      # Snooze the current user's notifications for `duration` seconds.
      # @param duration [Integer] How long to snooze for, in seconds.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def snooze_my_notifications(duration:, request_options: nil)
        with_operation(service: "mynotifications", operation: "snooze_my_notifications", is_mutation: true) do
          http_put("/my/notifications/snooze.json", body: compact_params(duration: duration), operation: "SnoozeMyNotifications", request_options: request_options).json(operation: "SnoozeMyNotifications")
        end
      end

      # Get the current user's notifications (the "Hey!" menu in Basecamp 4).
      # @param page [Integer, nil] Page number for paginating through read items. Defaults to 1. This
      #   operation is not auto-paginated in any SDK, so a page is returned as
      #   asked for and later pages are not followed.
      # @param limit_bubble_ups [Boolean, nil] Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the
      #   `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated
      #   bubble-ups endpoint (GetBubbleUps) to page through all current and
      #   scheduled bubble-ups.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_notifications(page: nil, limit_bubble_ups: nil, request_options: nil)
        with_operation(service: "mynotifications", operation: "get_my_notifications", is_mutation: false) do
          http_get("/my/readings.json", params: compact_query_params(page: page, limit_bubble_ups: limit_bubble_ups), operation: "GetMyNotifications", request_options: request_options).json(operation: "GetMyNotifications")
        end
      end

      # Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
      # @param page [Integer, nil] Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def get_bubble_ups(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "mynotifications", operation: "get_bubble_ups", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/my/readings/bubble_ups.json", params: params, operation: "GetBubbleUps", max_items: max_items, request_options: request_options)
        end
      end

      # Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param page [Integer, nil] Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def get_bubble_ups_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "mynotifications", operation: "get_bubble_ups", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/my/readings/bubble_ups.json", params: params, operation: "GetBubbleUps", continuation: continuation, request_options: request_options)
        end
      end

      # Get what is unread for the current user, one short entry each: enough to
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def get_my_unreads(request_options: nil)
        with_operation(service: "mynotifications", operation: "get_my_unreads", is_mutation: false) do
          http_get("/my/unreads.json", operation: "GetMyUnreads", request_options: request_options).json(operation: "GetMyUnreads")
        end
      end

      # Mark specified items as read
      # @param readables [Array] Array of readable_sgid values identifying the items to mark as read.
      #   At most 500 per request.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def mark_as_read(readables:, request_options: nil)
        with_operation(service: "mynotifications", operation: "mark_as_read", is_mutation: true) do
          http_put("/my/unreads.json", body: compact_params(readables: readables), request_options: request_options, operation: "MarkAsRead")
          nil
        end
      end

      # Mark one readable unread for the current user, by its `readable_sgid`.
      # @param readable_sgid [String] The readable's signed global id (`readable_sgid`).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def mark_readable_unread(readable_sgid:, request_options: nil)
        with_operation(service: "mynotifications", operation: "mark_readable_unread", is_mutation: true) do
          http_post("/my/unreads/#{path_segment(readable_sgid)}.json", request_options: request_options, operation: "MarkReadableUnread")
          nil
        end
      end

      # Mark one readable unread for the current user, by its `readable_sgid`.
      #
      # Sent to a server-provided Unread link rather than built from ids: the
      # same request, hooks and response as {#mark_readable_unread} (SPEC.md section 24).
      # @param link [Basecamp::Links::UnreadLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Unread link for this client's
      #   origin and account; nothing is sent
      def mark_readable_unread_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::UnreadLink)
        with_operation(service: "mynotifications", operation: "mark_readable_unread", is_mutation: true) do
          http_post(url, request_options: request_options, operation: "MarkReadableUnread")
          nil
        end
      end

      # Mark one readable read for the current user, by its `readable_sgid`.
      # @param readable_sgid [String] The readable's signed global id (`readable_sgid`).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def mark_readable_read(readable_sgid:, request_options: nil)
        with_operation(service: "mynotifications", operation: "mark_readable_read", is_mutation: true) do
          http_delete("/my/unreads/#{path_segment(readable_sgid)}.json", request_options: request_options, operation: "MarkReadableRead")
          nil
        end
      end

      # Mark one readable read for the current user, by its `readable_sgid`.
      #
      # Sent to a server-provided Unread link rather than built from ids: the
      # same request, hooks and response as {#mark_readable_read} (SPEC.md section 24).
      # @param link [Basecamp::Links::UnreadLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Unread link for this client's
      #   origin and account; nothing is sent
      def mark_readable_read_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::UnreadLink)
        with_operation(service: "mynotifications", operation: "mark_readable_read", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "MarkReadableRead")
          nil
        end
      end
    end
  end
end
