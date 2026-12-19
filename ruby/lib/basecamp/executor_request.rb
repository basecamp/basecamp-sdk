# frozen_string_literal: true

module Basecamp
  # A request the SDK hands an executor (SPEC §13 "Request Executor"). Built
  # once per call, or per page of a walk; never changed after it is handed over.
  #
  # - +operation+: the {OperationInfo} of the service call it belongs to, or nil
  #   for a raw path call ({AccountClient#get} and friends) and the download hop.
  # - +operation_id+: the canonical operation id (e.g. "ListProjects"), or nil;
  #   it is what the SDK's retry metadata is keyed by.
  # - +method+: upper-case HTTP method.
  # - +url+: absolute URL with its query, on the API origin.
  # - +headers+: User-Agent, Accept and Content-Type as the SDK sets them, plus
  #   the caller's validated headers: the complete set. An executor SETS each
  #   one, replacing any value its own stack adds under the same name (an
  #   interceptor that appends a User-Agent doubles it). Never Authorization:
  #   the executor authenticates, adding headers of its own.
  # - +body+: a {RequestBody}, or nil.
  # - +idempotent+: whether resending after a lost answer is safe (GET, HEAD,
  #   PUT, DELETE, an operation declared idempotent, or a create carrying an
  #   Idempotency-Key built while the API origin honours keys, SPEC §13; an
  #   executor that resends it resends the same key).
  # - +retry_policy+: the operation's own {RetryPolicy} (SPEC §7), read-only:
  #   what the default executor would do. The SDK never retries under an app
  #   executor; one that wants the SDK's behaviour honours this. The SDK
  #   always sets it, and {DefaultExecutor} honours the whole policy, so a
  #   wrapper may narrow it. Left nil on a request built by hand, the default
  #   executor applies the operation's declared policy (SPEC §13); to send
  #   once, give {RetryPolicy.once}.
  # - +request_options+: the call's {RequestOptions}, values untouched (an
  #   empty RequestOptions when the call gave none).
  ExecutorRequest = Data.define(:operation, :operation_id, :method, :url, :headers, :body, :idempotent,
    :retry_policy, :request_options) do
    def initialize(method:, url:, operation: nil, operation_id: nil, headers: {}, body: nil, idempotent: false,
      retry_policy: nil, request_options: RequestOptions::EMPTY)
      super
    end

    # @return [Boolean]
    def idempotent?
      idempotent
    end

    # A header's value, looked up case-insensitively.
    # @param name [String]
    # @return [String, nil]
    def header(name)
      headers.find { |key, _| key.to_s.casecmp?(name) }&.last
    end
  end
end
