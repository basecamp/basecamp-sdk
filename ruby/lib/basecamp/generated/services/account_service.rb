# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Account operations
    #
    # @generated from OpenAPI spec
    class AccountService < BaseService

      # Get the account for the current access token
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_account(request_options: nil)
        with_operation(service: "account", operation: "get_account", is_mutation: false) do
          http_get("/account.json", operation: "GetAccount", request_options: request_options).json(operation: "GetAccount")
        end
      end

      # Upload or replace the account logo.
      # @param io [IO, String] File data to upload (IO object or string)
      # @param filename [String] Display name for the uploaded file
      # @param content_type [String] MIME type of the file (e.g., "image/png")
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_account_logo(io:, filename:, content_type:, request_options: nil)
        with_operation(service: "account", operation: "update_account_logo", is_mutation: true) do
          http_put_multipart("/account/logo.json", io: io, filename: filename, content_type: content_type, field: "logo", request_options: request_options, operation: "UpdateAccountLogo")
          nil
        end
      end

      # Remove the account logo. Only administrators and account owners can use this endpoint.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def remove_account_logo(request_options: nil)
        with_operation(service: "account", operation: "remove_account_logo", is_mutation: true) do
          http_delete("/account/logo.json", request_options: request_options, operation: "RemoveAccountLogo")
          nil
        end
      end

      # Rename the current account. Only account owners can use this endpoint.
      # @param name [String] name
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_account_name(name:, request_options: nil)
        with_operation(service: "account", operation: "update_account_name", is_mutation: true) do
          http_put("/account/name.json", body: compact_params(name: name), operation: "UpdateAccountName", request_options: request_options).json(operation: "UpdateAccountName")
        end
      end
    end
  end
end
