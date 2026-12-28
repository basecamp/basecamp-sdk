# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Internal operations
    #
    # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
    #
    # @generated from OpenAPI spec
    class InternalService < BaseService

      # Register this device for push notifications on the current user in this
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param name [String] The device's name as the person would recognize it ("Annie's iPhone").
      # @param token [String] The push token APNs or FCM issued for this install.
      # @param platform [String] Which push service `token` belongs to.
      # @param uuid [String] A stable identifier the app keeps for this install; the upsert key.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_device(name:, token:, platform:, uuid:, request_options: nil)
        with_operation(service: "internal", operation: "create_device", is_mutation: true) do
          http_post("/internal/devices.json", body: compact_params(name: name, token: token, platform: platform, uuid: uuid), operation: "CreateDevice", request_options: request_options).json(operation: "CreateDevice")
        end
      end

      # Get one of the current user's registered devices. Internal: Basecamp's own
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param device_id [Integer] device id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_device(device_id:, request_options: nil)
        with_operation(service: "internal", operation: "get_device", is_mutation: false, resource_id: device_id) do
          http_get("/internal/devices/#{device_id}.json", operation: "GetDevice", request_options: request_options).json(operation: "GetDevice")
        end
      end

      # Update one of the current user's registered devices: only the members sent
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param device_id [Integer] device id ID
      # @param name [String, nil] The device's name as the person would recognize it.
      # @param token [String, nil] The push token APNs or FCM issued for this install.
      # @param platform [String, nil] Which push service `token` belongs to.
      # @param uuid [String, nil] The install's stable identifier, the key CreateDevice upserts on.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_device(device_id:, name: nil, token: nil, platform: nil, uuid: nil, request_options: nil)
        with_operation(service: "internal", operation: "update_device", is_mutation: true, resource_id: device_id) do
          http_put("/internal/devices/#{device_id}.json", body: compact_params(name: name, token: token, platform: platform, uuid: uuid), request_options: request_options, operation: "UpdateDevice")
          nil
        end
      end

      # Unregister one of the current user's devices, so it gets no more push
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param device_id [Integer] device id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_device(device_id:, request_options: nil)
        with_operation(service: "internal", operation: "delete_device", is_mutation: true, resource_id: device_id) do
          http_delete("/internal/devices/#{device_id}.json", request_options: request_options, operation: "DeleteDevice")
          nil
        end
      end

      # Reply to a recording from its push notification. 204 even when nothing is made.
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param recording_id [Integer] The recording the notification is about.
      # @param content [String] The reply's text: the new comment's content, or the new chat line's.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def create_reply(recording_id:, content:, request_options: nil)
        with_operation(service: "internal", operation: "create_reply", is_mutation: true, resource_id: recording_id) do
          http_post("/internal/replies/#{recording_id}.json", body: compact_params(content: content), request_options: request_options, operation: "CreateReply")
          nil
        end
      end

      # Get the navigation menu's assignments: the current user's prioritized
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_navigation_assignments(request_options: nil)
        with_operation(service: "internal", operation: "get_navigation_assignments", is_mutation: false) do
          http_get("/my/navigation/assignment.json", operation: "GetNavigationAssignments", request_options: request_options).json(operation: "GetNavigationAssignments")
        end
      end

      # Get the navigation menu's Pings: the current user's unread Pings and, when
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param limit [Integer, nil] How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_navigation_pings(limit: nil, request_options: nil)
        with_operation(service: "internal", operation: "get_navigation_pings", is_mutation: false) do
          http_get("/my/navigation/pings.json", params: compact_query_params(limit: limit), operation: "GetNavigationPings", request_options: request_options).json(operation: "GetNavigationPings")
        end
      end

      # Get the time zone to offer a device in another one, or nothing if none is.
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.
      # @param device_time_zone_name [String] The device's IANA time zone, such as `Asia/Tokyo`.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash, nil] response data, or nil when there is none
      def get_time_zone_suggestion(device_time_zone_name:, request_options: nil)
        with_operation(service: "internal", operation: "get_time_zone_suggestion", is_mutation: false) do
          http_get("/my/time_zone_suggestion.json", params: compact_query_params(device_time_zone_name: device_time_zone_name), operation: "GetTimeZoneSuggestion", request_options: request_options).json(operation: "GetTimeZoneSuggestion", may_be_empty: true)
        end
      end
    end
  end
end
