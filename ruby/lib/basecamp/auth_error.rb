# frozen_string_literal: true

module Basecamp
  # Raised when authentication fails (401), or when the SDK refuses a
  # credential before sending it, which has no status (http_status: nil).
  class AuthError < Error
    def initialize(message = "Authentication required", hint: nil, cause: nil, http_status: 401)
      super(
        code: ErrorCode::AUTH,
        message: message,
        hint: hint || "Check your access token or refresh it if expired",
        http_status: http_status,
        cause: cause
      )
    end
  end
end
