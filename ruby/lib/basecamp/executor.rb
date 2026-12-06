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
  #   retryable — the caller's to decide; the SDK never resends). Ruby's
  #   own ::Timeout::Error, Net::OpenTimeout and Net::ReadTimeout among its
  #   kinds, is read the same way;
  # - a {Basecamp::Error} (a wrapped {DefaultExecutor}'s verdict) passes
  #   through unchanged;
  # - any other StandardError is the app's own and reaches the caller, and
  #   +on_request_end+'s result, unchanged: the same instance, not wrapped as
  #   a {NetworkError}, copied or re-rendered (SPEC §13 "The executor's own
  #   errors are the app's"). A caller that wants one error type rescues
  #   {Basecamp::Error} and its executor's errors; the SDK's own failures
  #   (statuses, decoding, usage refusals) are still {Basecamp::Error}. A
  #   download's hop 1 is the exception: such an error there is the fixed
  #   {NetworkError}, holding nothing of the executor's, since the executor
  #   may have followed the redirect to the signed URL (SPEC §9, §14).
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
  #
  # Upload progress is a declared capability. An executor that calls a
  # {RequestBody#on_progress} as bytes go out says so by answering
  # +supports_upload_progress?+ with true; one that does not define it is
  # taken not to report. The SDK never depends on progress firing: a caller
  # showing progress checks {Client#supports_upload_progress?} and shows an
  # indeterminate state otherwise.
  module Executor
    # Whether an executor declares that it reports upload progress.
    # @param executor [#call]
    # @return [Boolean]
    def self.supports_upload_progress?(executor)
      executor.respond_to?(:supports_upload_progress?) && executor.supports_upload_progress? == true
    end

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
