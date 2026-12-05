# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Calendars operations
    #
    # @generated from OpenAPI spec
    class CalendarsService < BaseService

      # Get a calendar by its bucket id. A Calendar is a top-level BC5 bucketable
      # @param calendar_id [Integer] calendar id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_calendar(calendar_id:, request_options: nil)
        with_operation(service: "calendars", operation: "get_calendar", is_mutation: false, resource_id: calendar_id) do
          http_get("/calendars/#{calendar_id}.json", operation: "GetCalendar", request_options: request_options).json(operation: "GetCalendar")
        end
      end

      # Update a calendar's display color. An unknown color returns 422 with a JSON
      # @param calendar_id [Integer] calendar id ID
      # @param calendar [Hash] The writable calendar payload — the wire body is the nested
      #   {calendar: {color}} envelope.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_calendar(calendar_id:, calendar:, request_options: nil)
        with_operation(service: "calendars", operation: "update_calendar", is_mutation: true, resource_id: calendar_id) do
          http_put("/calendars/#{calendar_id}.json", body: compact_params(calendar: calendar), operation: "UpdateCalendar", request_options: request_options).json(operation: "UpdateCalendar")
        end
      end
    end
  end
end
