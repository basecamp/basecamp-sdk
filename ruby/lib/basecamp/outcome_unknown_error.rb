# frozen_string_literal: true

module Basecamp
  # Raised when a server that honours Idempotency-Key refuses a create's key
  # in a way that leaves unknown whether the create happened (SPEC §13
  # "Idempotency Keys", "Refusals"): a 409 +idempotency_outcome_unknown+ (an
  # earlier attempt failed after it may have committed), a 409
  # +idempotency_unreplayable+ (an earlier attempt succeeded and its answer
  # can't be replayed), or a 410 +idempotency_key_expired+ (the key is older
  # than the server's window).
  #
  # Never retryable. Check whether the create happened, or resend it under
  # {#idempotency_key} (pass it as the +Idempotency-Key+ request option).
  # An {ApiError}, so a handler for API errors still catches it; its code is
  # +outcome_unknown+, and it exits 7 (+api_error+'s exit code).
  class OutcomeUnknownError < ApiError
    # @param message [String]
    # @param idempotency_key [String] the Idempotency-Key the request sent
    # @param http_status [Integer] the refusal's status (409 or 410)
    # @param hint [String, nil]
    # @param request_id [String, nil]
    # @param retry_after [Integer, nil]
    def initialize(message, idempotency_key:, http_status:, hint: nil, request_id: nil, retry_after: nil)
      super(message, http_status: http_status, \
        hint: hint || "Check whether it happened, or resend it under the same Idempotency-Key", \
        retryable: false, retry_after: retry_after)
      @code = ErrorCode::OUTCOME_UNKNOWN
      @request_id = request_id
      @idempotency_key = idempotency_key
    end
  end
end
