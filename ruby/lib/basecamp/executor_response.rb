# frozen_string_literal: true

module Basecamp
  # What an executor returns (SPEC §13 "Request Executor"): the final response,
  # whatever its status. A 4xx or 5xx is a response, not an error: the SDK maps
  # it (SPEC §6), Retry-After and X-Request-Id included.
  #
  # - +status+: Integer HTTP status.
  # - +headers+: a Hash of header names to values; looked up case-insensitively.
  # - +body+: the response body as a String (binary is fine).
  # - +url+: where the final response came from when the executor followed a
  #   redirect, or nil. A walk resolves its next link against it.
  ExecutorResponse = Data.define(:status, :headers, :body, :url) do
    def initialize(status:, headers: {}, body: "", url: nil)
      super
    end
  end
end
