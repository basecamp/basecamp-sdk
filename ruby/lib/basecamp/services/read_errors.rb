# frozen_string_literal: true

module Basecamp
  module Services
    # Errors for a successful response a hand-written composite can't read.
    #
    # Ruby has no typed decoder between a generated read and the composite
    # that reads it (the generated services return a raw Hash), so a composite
    # that reads a field checks its shape itself and raises one of these.
    module ReadErrors
      module_function

      # Renders a value for an error message without ever throwing.
      #
      # The error path must not fail while explaining a failure: +inspect+ is
      # arbitrary user code and can raise. The class name is always available;
      # the rendering is a bonus, capped per SPEC section 9 and dropped if it
      # fails.
      def describe(value)
        kind = value.class.to_s
        begin
          Security.truncate("#{kind} #{value.inspect}")
        rescue StandardError
          kind
        end
      end

      # Builds the malformed-response error.
      #
      # ApiError, not UsageError: the value arrived in a successful API
      # response, so nothing the caller passed is at fault. Non-retryable,
      # because re-requesting cannot repair a malformed body.
      def malformed(message, hint)
        ApiError.new(Security.truncate(message), hint: hint, retryable: false)
      end
    end
  end
end
