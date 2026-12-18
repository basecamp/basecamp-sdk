# frozen_string_literal: true

module Basecamp
  # Raised when a read made with +RequestOptions.new(freshness: :require)+
  # succeeded but the server did not confirm it reflects the client's writes
  # (SPEC §13 "Read-Your-Writes Tokens", freshness mode +require+): the
  # response said +Freshness: stale+ or +invalid+, or nothing at all.
  #
  # Not one of the status-mapped errors, and never retryable: the SDK does
  # not resend the read. Keep the write's pending state, and read again with
  # +require+ while a token is live; once none is, fall back to a plain read.
  class NotConfirmedError < Error
    # @return [String] what the response said: "stale", "invalid" or "unknown"
    attr_reader :freshness

    # @param freshness [String] "stale", "invalid" or "unknown"
    # @param http_status [Integer, nil] the response's status (nil for a
    #   cache-only read, which no server answered)
    def initialize(freshness:, http_status:)
      @freshness = freshness
      super(
        code: ErrorCode::NOT_CONFIRMED,
        message: "Read not confirmed fresh (Freshness: #{freshness})",
        hint: "The server did not confirm this read reflects your writes; keep the pending state and read again.",
        http_status: http_status,
        retryable: false
      )
    end
  end
end
