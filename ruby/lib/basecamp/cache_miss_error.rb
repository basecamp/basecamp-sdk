# frozen_string_literal: true

module Basecamp
  # Raised when a cache-only read found nothing (SPEC §6 cache_miss, §13
  # "Request Executor"): an executor raised {Executor::CacheMiss}, or a 504
  # answered a request whose Cache-Control carried only-if-cached. Not
  # retryable: the request asked not to reach the origin, and a resend cannot
  # change the answer.
  class CacheMissError < Error
    # @param message [String] error message
    # @param http_status [Integer, nil] 504 when a status said so; nil for the typed miss
    # @param hint [String, nil] user-friendly hint
    # @param cause [Exception, nil] underlying cause
    def initialize(message = "Cache-only read found nothing", http_status: nil, hint: nil, cause: nil)
      super(
        code: ErrorCode::CACHE_MISS,
        message: message,
        hint: hint || "Nothing is cached for this request; read it from the network.",
        http_status: http_status,
        retryable: false,
        cause: cause
      )
    end
  end
end
