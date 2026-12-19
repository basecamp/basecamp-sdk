# frozen_string_literal: true

module Basecamp
  # Base error class for all Basecamp SDK errors.
  # Provides structured error handling with codes, hints, and CLI exit codes.
  #
  # @example Catching errors
  #   begin
  #     client.projects.list
  #   rescue Basecamp::Error => e
  #     puts "#{e.code}: #{e.message}"
  #     puts "Hint: #{e.hint}" if e.hint
  #     exit e.exit_code
  #   end
  class Error < StandardError
    # @return [String] error category code
    attr_reader :code

    # @return [String, nil] user-friendly hint for resolving the error
    attr_reader :hint

    # @return [Integer, nil] HTTP status code that caused the error
    attr_reader :http_status

    # @return [Boolean] whether the operation can be retried
    attr_reader :retryable

    # @return [Integer, nil] seconds to wait before retrying (for rate limits)
    attr_reader :retry_after

    # @return [String, nil] X-Request-Id from the response
    attr_reader :request_id

    # @return [Exception, nil] original error that caused this error. A
    #   Faraday error is kept as a stand-in, see {Error.scrubbed_cause}.
    attr_reader :cause

    # @return [PendingUpload, nil] on an error raised by the PUT of
    #   {Services::AttachmentsExtensions#upload}: the direct upload, content
    #   type and Content-MD5 a resend needs; nil on any other error
    attr_reader :pending_upload

    # @return [String, nil] the Idempotency-Key a create sent, on any error
    #   that create failed with (SPEC §13 "Idempotency Keys"): resend it
    #   under this key, by the +Idempotency-Key+ request option, to keep a
    #   server that honours keys from creating twice. nil on every other
    #   request.
    attr_reader :idempotency_key

    # @param code [String] error category code
    # @param message [String] error message
    # @param hint [String, nil] user-friendly hint
    # @param http_status [Integer, nil] HTTP status code
    # @param retryable [Boolean] whether operation can be retried
    # @param retry_after [Integer, nil] seconds to wait before retry
    # @param request_id [String, nil] X-Request-Id from response
    # @param cause [Exception, nil] underlying cause
    def initialize(code:, message:, hint: nil, http_status: nil, retryable: false, retry_after: nil, request_id: nil, cause: nil)
      super(message)
      @code = code
      @hint = hint
      @http_status = http_status
      @retryable = retryable
      @retry_after = retry_after
      @request_id = request_id
      @cause = Error.scrubbed_cause(cause)
    end

    # The exception an SDK error may keep as its cause. A Faraday error holds
    # the request it failed on: raise_error builds its status errors from the
    # request env, Authorization header and body included, an adapter or a
    # middleware may attach the env to a transport error too, and
    # Faraday::Error#inspect renders it. An app that logs or reports the SDK's
    # error (an error tracker walks #cause) would publish the credential. So a
    # Faraday error stands in by a fresh instance of its class with its
    # message and its backtrace alone: no response, and no wrapped exception,
    # whose own cause chain can lead back to a request-bearing error. The
    # original is never changed: the caller's middleware may still hold it.
    # Anything else is kept as it is.
    # @api private
    # @param exception [Exception, nil]
    # @return [Exception, nil]
    def self.scrubbed_cause(exception)
      if defined?(::Faraday::Error) && exception.is_a?(::Faraday::Error)
        stand_in = exception.class.allocate
        Exception.instance_method(:initialize).bind_call(stand_in, exception.message)
        stand_in.instance_variable_set(:@wrapped_exception, nil)
        stand_in.instance_variable_set(:@response, nil)
        stand_in.set_backtrace(exception.backtrace) if exception.backtrace
        stand_in
      else
        exception
      end
    end

    # Returns the exit code for CLI applications.
    # @return [Integer]
    def exit_code
      self.class.exit_code_for(@code)
    end

    # Returns whether this error can be retried.
    # @return [Boolean]
    def retryable?
      @retryable
    end

    # Maps error codes to exit codes.
    # @param code [String]
    # @return [Integer]
    def self.exit_code_for(code)
      case code
      when ErrorCode::USAGE then ExitCode::USAGE
      when ErrorCode::NOT_FOUND then ExitCode::NOT_FOUND
      when ErrorCode::AUTH then ExitCode::AUTH
      when ErrorCode::FORBIDDEN then ExitCode::FORBIDDEN
      when ErrorCode::RATE_LIMIT then ExitCode::RATE_LIMIT
      when ErrorCode::NETWORK then ExitCode::NETWORK
      when ErrorCode::API then ExitCode::API
      when ErrorCode::AMBIGUOUS then ExitCode::AMBIGUOUS
      when ErrorCode::VALIDATION then ExitCode::VALIDATION
      when ErrorCode::LIMIT_EXCEEDED then ExitCode::LIMIT_EXCEEDED
      when ErrorCode::CACHE_MISS then ExitCode::CACHE_MISS
      when ErrorCode::OUTCOME_UNKNOWN then ExitCode::API
      else ExitCode::API
      end
    end
  end
end
