# frozen_string_literal: true

module Basecamp
  # Raised when an update carried the +content_version+ of a read and the message,
  # document or comment has been edited since (HTTP 409, BC3 #15108, #15264).
  # Nothing was saved.
  #
  # Read the record again, reapply the change to what is there now, and send that
  # read's version. Resending the same update with {#content_version} overwrites
  # the edit the conflict protected.
  class ContentVersionConflictError < ApiError
    # @return [String] the version Basecamp holds now
    attr_reader :content_version

    def initialize(message, content_version:, hint: nil, retry_after: nil)
      super(message, http_status: 409, retryable: false, hint: hint, retry_after: retry_after)
      @content_version = content_version
    end
  end
end
