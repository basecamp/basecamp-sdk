# frozen_string_literal: true

module Basecamp
  # The SDK's own stack as a request executor (SPEC §13 "Request Executor"):
  # auth with 401 refresh-and-replay, retry (GET only, as the SDK has always
  # done; governed by the operation's declared retry block), per-call headers
  # and +configure+, and Faraday beneath — exactly what a {Client} built with
  # no executor uses. Its {#call} returns the final response whatever its
  # status; a transport failure that outlives the retries raises
  # {NetworkError}, already mapped, so a client on an app executor that
  # wraps this one surfaces it as itself (SPEC §13), as a client with no
  # executor does.
  #
  # Public so an app can wrap it rather than replace it: to log, or to send
  # some operations through its own runtime and the rest through this.
  #
  # @example Route uploads to the app's runtime, everything else to the SDK's stack
  #   default = Basecamp::DefaultExecutor.new(config: config, token_provider: provider)
  #   executor = lambda do |request|
  #     request.operation_id == "CreateAttachment" ? my_uploader.call(request) : default.call(request)
  #   end
  #   client = Basecamp::Client.new(config: config, executor: executor)
  class DefaultExecutor
    # @param config [Config] configuration (timeouts, retry cap, base URL for the origin checks)
    # @param token_provider [TokenProvider, nil] OAuth token provider
    # @param auth_strategy [AuthStrategy, nil] authentication strategy
    # @param hooks [Hooks, nil] request hooks for this stack's own attempts and
    #   retries. None by default: a client on this executor already fires its
    #   hooks once per call, and giving both the same hooks would count each
    #   request twice.
    # @param faraday [#call, nil] the Faraday seam, as {Client#initialize} takes it
    def initialize(config:, token_provider: nil, auth_strategy: nil, hooks: nil, faraday: nil)
      raise ArgumentError, "provide either token_provider or auth_strategy, not both" if token_provider && auth_strategy
      raise ArgumentError, "provide token_provider or auth_strategy" if !token_provider && !auth_strategy

      @http = Http.new(config: config, token_provider: token_provider, auth_strategy: auth_strategy, \
        hooks: hooks || NoopHooks.new, faraday: faraday)
    end

    # True: the default stack wraps a body with +on_progress+ in a reader that
    # reports each chunk as Net::HTTP takes it for the socket (cumulative
    # bytes; the last report equals the length when it is known).
    # @return [Boolean]
    def supports_upload_progress?
      true
    end

    # @param request [ExecutorRequest]
    # @return [ExecutorResponse]
    # @raise [NetworkError] when the request could not be sent
    def call(request)
      @http.execute_default(request)
    end
  end
end
