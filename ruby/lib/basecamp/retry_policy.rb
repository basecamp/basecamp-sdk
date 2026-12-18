# frozen_string_literal: true

module Basecamp
  # An operation's own retry policy (SPEC §7), as an {ExecutorRequest} carries
  # it: what the default executor would do, for an app executor that wants to
  # honour it exactly. Read-only; the SDK never retries under an app executor
  # and does not check what the executor did with it. A Retry-After on a
  # retried status replaces the computed delay (§7).
  #
  # - +max_attempts+: total attempts, the first included; 1 when the default
  #   stack would not retry the request. Ruby's default stack retries only
  #   GETs and confirmed creates (a POST whose operation the server confirmed
  #   honours Idempotency-Key, SPEC §13), so every other method is 1 whatever
  #   its idempotent trait: an executor honouring this never resends more
  #   than the SDK would.
  # - +retry_on+: the statuses retried (frozen Array of Integer).
  # - +base_delay_ms+: the first retry's delay before jitter.
  # - +backoff+: "exponential", "linear" or "constant".
  RetryPolicy = Data.define(:max_attempts, :retry_on, :base_delay_ms, :backoff) do
    # The policy for an operation, from the generated per-operation metadata
    # the default stack reads. A request with no operation id is either the
    # download hop (§14's status set) or a raw path call, which the default
    # stack retries by the error taxonomy under the client's default cap.
    # @api private
    # @param operation_id [String, nil]
    # @param method [String] the upper-case HTTP method
    # @param idempotent [Boolean]
    # @param confirmed_create [Boolean] a create whose operation the server
    #   confirmed honours Idempotency-Key: it retries under its declared block
    # @return [RetryPolicy]
    def self.for(operation_id, method:, idempotent:, cap: Config::DEFAULT_MAX_RETRIES,
      base_delay: Config::DEFAULT_BASE_DELAY, confirmed_create: false)
      declared = Http.operation_retry(operation_id)
      # Under the client's cap (SPEC §13): a declared ceiling only lowers it.
      cap = [ cap, 1 ].max
      # The client's base delay, which is what the default stack waits; an
      # operation's declared base delay is not applied at runtime today.
      delay_ms = (base_delay * 1000).to_i
      fields = if declared
        { max_attempts: [ cap, declared.fetch("maxAttempts") ].min, retry_on: declared.fetch("retryOn"),
          base_delay_ms: delay_ms, backoff: declared.fetch("backoff") }
      else
        { max_attempts: cap,
          retry_on: operation_id == "DownloadURL" ? Http::DOWNLOAD_RETRY_ON : [ 429, 500, 502, 503, 504 ],
          base_delay_ms: delay_ms, backoff: "exponential" }
      end
      fields[:max_attempts] = 1 unless (method == "GET" && idempotent) || confirmed_create
      new(**fields)
    end

    # One attempt, nothing retried: the default for a request built by hand.
    # @return [RetryPolicy]
    def self.once
      new(max_attempts: 1, retry_on: [], base_delay_ms: 0, backoff: "constant")
    end

    def initialize(max_attempts:, retry_on:, base_delay_ms:, backoff:)
      super(max_attempts: max_attempts, retry_on: retry_on.dup.freeze, base_delay_ms: base_delay_ms, backoff: backoff)
    end

    # Whether a response with this status is retried, attempts permitting.
    # @param status [Integer]
    # @return [Boolean]
    def retries?(status)
      max_attempts > 1 && retry_on.include?(status)
    end
  end
end
