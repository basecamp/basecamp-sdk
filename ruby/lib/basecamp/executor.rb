# frozen_string_literal: true

module Basecamp
  # The request executor seam (SPEC §13 "Request Executor").
  #
  # An executor is any object responding to +call(request)+, taking a
  # {ExecutorRequest} and returning an {ExecutorResponse} whatever its status.
  # Give one to {Client#initialize} as +executor:+ and every API request goes
  # through it: the SDK then neither authenticates, retries, caches nor follows
  # redirects. The SDK still builds the request, validates the caller's
  # headers, maps the response's status to an error (SPEC §6), decodes it,
  # follows a walk's next links and fires the hooks (once per call, attempt 1).
  #
  # {DefaultExecutor} is today's stack as an executor an app can wrap.
  #
  # Typed outcomes an executor raises:
  # - {Executor::CacheMiss}: an only-if-cached request it cannot answer
  #   (becomes {CacheMissError}, +cache_miss+, not retryable);
  # - {Executor::Timeout}: it gave up waiting (becomes {NetworkError},
  #   retryable — the caller's to decide; the SDK never resends);
  # - any other StandardError: a failure to send (becomes {NetworkError} with
  #   the error as its cause);
  # - a {Basecamp::Error} passes through unchanged.
  # Cancellation is Ruby's own: +Timeout.timeout+ around the call, or
  # +Thread#raise+/+Thread#kill+ with an exception that is not a
  # StandardError. The SDK rescues StandardError only, so it propagates
  # unwrapped.
  #
  # @example An executor that sends through the app's own runtime
  #   executor = lambda do |request|
  #     reply = MyRuntime.send(request.method, request.url, headers: request.headers,
  #       body: request.body&.read_all, retry: request.idempotent)
  #     Basecamp::ExecutorResponse.new(status: reply.code, headers: reply.headers, body: reply.body)
  #   end
  #   client = Basecamp::Client.new(config: config, executor: executor)
  module Executor
    # Raise from an executor when a cache-only request (Cache-Control:
    # only-if-cached) finds nothing stored.
    class CacheMiss < StandardError
      def initialize(message = "cache-only request found nothing stored")
        super
      end
    end

    # Raise from an executor when it gave up waiting for an answer.
    class Timeout < StandardError
      def initialize(message = "executor timed out")
        super
      end
    end
  end
end
