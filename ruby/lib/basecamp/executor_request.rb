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
  #   the caller's validated headers. Never Authorization: the executor
  #   authenticates.
  # - +body+: a {RequestBody}, or nil.
  # - +idempotent+: whether resending after a lost answer is safe (GET, HEAD,
  #   PUT, DELETE, or an operation declared idempotent).
  # - +request_options+: the call's {RequestOptions}, values untouched (an
  #   empty RequestOptions when the call gave none).
  ExecutorRequest = Data.define(:operation, :operation_id, :method, :url, :headers, :body, :idempotent,
    :request_options) do
    def initialize(method:, url:, operation: nil, operation_id: nil, headers: {}, body: nil, idempotent: false,
      request_options: RequestOptions::EMPTY)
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
