# frozen_string_literal: true

require "zeitwerk"

loader = Zeitwerk::Loader.for_gem
loader.collapse("#{__dir__}/basecamp/generated")
# The generated class owns the Basecamp::Services::TodosService constant
# (generated/ is collapsed), so the hand-written update/edit composites are
# prepended onto it as soon as zeitwerk loads it.
loader.on_load("Basecamp::Services::TodosService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::TodosExtensions)
end
# Same shape for cards: the generated class owns the constant and the
# tri-state `due_on` update is prepended over the generated update_verbatim.
loader.on_load("Basecamp::Services::CardsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::CardsExtensions)
end
# And for todolists: the generated class owns `replace` and its private
# partial sibling, and the update/edit composites are prepended.
loader.on_load("Basecamp::Services::TodolistsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::TodolistsExtensions)
end
# And for documents: the generated class owns `replace` and its private
# partial sibling, and the update/edit composites are prepended.
loader.on_load("Basecamp::Services::DocumentsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::DocumentsExtensions)
end
# And for schedule entries: the generated class owns `replace_entry` and its
# private partial sibling, and the `update_entry`/`edit_entry` composites are
# prepended.
loader.on_load("Basecamp::Services::SchedulesService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::SchedulesExtensions)
end
# And for recordings: the generated class owns the status writes, and the
# hand-written `summarize` projection — one typed read per recording type, plus
# Campfire discovery for chat lines — is prepended over it.
loader.on_load("Basecamp::Services::RecordingsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::RecordingsExtensions)
end
# And for comments: the generated class owns `create`, and the mention-expanding
# `create_with_mentions`/`expand_mentions` surface is prepended over it.
loader.on_load("Basecamp::Services::CommentsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::CommentsExtensions)
end
# And for attachments: the generated class owns create_direct_upload and
# upload_direct_upload, and the two-request `upload` composite is prepended.
loader.on_load("Basecamp::Services::AttachmentsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::AttachmentsExtensions)
end
# And for reports: the generated class owns `upcoming` and
# `get_my_upcoming_schedule`, and the read-only merged-schedule composites
# `upcoming_merged`/`my_upcoming_schedule_merged` are prepended over them.
loader.on_load("Basecamp::Services::ReportsService") do |klass, _abspath|
  klass.prepend(Basecamp::Services::ReportsExtensions)
end
loader.setup

# Load generated types if available
begin
  require_relative "basecamp/generated/types"
rescue LoadError
  # Generated types not available yet
end

# Main entry point for the Basecamp SDK.
#
# The SDK follows a Client -> AccountClient pattern:
# - Client: Holds shared resources (HTTP client, token provider, hooks)
# - AccountClient: Bound to a specific account ID, provides service accessors
#
# @example Basic usage
#   config = Basecamp::Config.new(base_url: "https://3.basecampapi.com")
#   token = Basecamp::StaticTokenProvider.new(ENV["BASECAMP_TOKEN"])
#
#   client = Basecamp::Client.new(config: config, token_provider: token)
#   account = client.for_account("12345")
#
#   # Use services (returns lazy Enumerator)
#   projects = account.projects.list.to_a
#
# @example With hooks for logging
#   class MyHooks
#     include Basecamp::Hooks
#
#     def on_request_start(info)
#       puts "Starting #{info.method} #{info.url}"
#     end
#
#     def on_request_end(info, result)
#       puts "Completed in #{result.duration}s"
#     end
#   end
#
#   client = Basecamp::Client.new(config: config, token_provider: token, hooks: MyHooks.new)
module Basecamp
  # Creates a new Basecamp client.
  #
  # This is a convenience method that creates a Client with the given options.
  #
  # @param access_token [String, nil] OAuth access token
  # @param auth [AuthStrategy, nil] custom authentication strategy
  # @param account_id [String, nil] Basecamp account ID (optional)
  # @param base_url [String] Base URL for API requests
  # @param hooks [Hooks, nil] Observability hooks
  # @param faraday [#call, nil] the app's transport seam, as {Client#initialize}
  #   takes it: called with the API Faraday::Connection to install middleware
  #   or an adapter
  # @param executor [#call, nil] the app's request executor, as {Client#initialize}
  #   takes it; with one, no access_token or auth is needed
  # @param development_http_hosts [Enumerable<String>, nil] hosts that may use
  #   plain http, as {Config#initialize} takes them; set only in debug builds
  # @param web_origins [Enumerable<String>, nil] further web origins whose links
  #   are this client's Basecamp's, as {Config#initialize} takes them
  # @return [Client, AccountClient] Client if no account_id, AccountClient if account_id provided
  #
  # @example With access token
  #   client = Basecamp.client(access_token: "abc123", account_id: "12345")
  #   projects = client.projects.list.to_a
  #
  # @example With custom auth strategy
  #   client = Basecamp.client(auth: MyCustomAuth.new, account_id: "12345")
  def self.client(
    access_token: nil,
    auth: nil,
    account_id: nil,
    base_url: Config::DEFAULT_BASE_URL,
    hooks: nil,
    faraday: nil,
    executor: nil,
    development_http_hosts: nil,
    web_origins: nil
  )
    raise ArgumentError, "provide either access_token or auth, not both" if access_token && auth
    raise ArgumentError, "provide access_token or auth" if !access_token && !auth && !executor

    config = Config.new(base_url: base_url, development_http_hosts: development_http_hosts, web_origins: web_origins)

    client = if auth
      Client.new(config: config, auth_strategy: auth, hooks: hooks, faraday: faraday, executor: executor)
    elsif access_token
      token_provider = StaticTokenProvider.new(access_token)
      Client.new(config: config, token_provider: token_provider, hooks: hooks, faraday: faraday, executor: executor)
    else
      Client.new(config: config, hooks: hooks, faraday: faraday, executor: executor)
    end

    account_id ? client.for_account(account_id) : client
  end

  # Maps an HTTP response to the appropriate error class.
  #
  # @param status [Integer] HTTP status code
  # @param body [String, nil] response body (will attempt JSON parse)
  # @param retry_after [Integer, nil] Retry-After header value
  # @return [Error]
  def self.error_from_response(status, body = nil, retry_after: nil, cache_only: false)
    # SPEC §6 step 3: a body's error_description becomes the hint. Step 5:
    # with no body message, the else arm falls back (via from_status) to the
    # fixed code-bearing phrase, never a reason phrase.
    hint = parse_error_hint(body)
    server_message = parse_error_message(body)
    message = server_message || "Request failed"

    err = case status
    when ->(code) { code == 504 && cache_only }
      # SPEC §6 step 10: a 504 answering only-if-cached is the cache's miss.
      CacheMissError.new(http_status: 504)
    when 400, 422
      field_errors = parse_field_errors(body)
      message = Security.truncate(compose_validation_message(server_message, field_errors) || "Request failed")
      people = status == 422 ? parse_template_library_confirmation_people(body) : nil
      if people
        PeopleConfirmationRequiredError.new(
          message, people: people, hint: hint, http_status: status, field_errors: field_errors
        )
      else
        ValidationError.new(message, hint: hint, http_status: status, field_errors: field_errors)
      end
    when 401
      AuthError.new(message, hint: hint)
    when 403
      ForbiddenError.new(message, hint: hint)
    when 404
      NotFoundError.new(message: message, hint: hint)
    when 429
      RateLimitError.new(retry_after: retry_after, hint: hint)
    when 409
      conflict_error_from(body, server_message, hint: hint, retry_after: retry_after)
    when 507
      # Decided before the 5xx arms: a 507 is an account limit, not a
      # transient server failure, and no retry can satisfy it.
      LimitExceededError.new(Security.truncate(message), hint: hint)
    when 500
      ApiError.new("Server error (500)", http_status: 500, retryable: true, hint: hint, retry_after: retry_after)
    when 502, 503, 504
      ApiError.new("Gateway error (#{status})", http_status: status, retryable: true, hint: hint, retry_after: retry_after)
    else
      ApiError.from_status(status, server_message, hint: hint, retry_after: retry_after)
    end

    # Every status carries the parsed Retry-After (SPEC §6 "HTTP Status Mapping
    # Algorithm"), including the arms whose error classes take no such
    # argument — the same back-fill Http#handle_error applies, so this public
    # mapper and the private one answer alike.
    err.instance_variable_set(:@retry_after, retry_after) if retry_after && err.retry_after.nil?
    err
  end

  # The error for a 409 (SPEC §6 "Content Version Conflicts"): a
  # {ContentVersionConflictError} when the body names the +content_version+
  # Basecamp holds now, and a plain {ApiError} for any other 409.
  #
  # @api private
  def self.conflict_error_from(body, message, hint: nil, retry_after: nil)
    message = Security.truncate(message || "Request failed (HTTP 409)")
    if (version = parse_content_version(body))
      ContentVersionConflictError.new(message, content_version: version, hint: hint, retry_after: retry_after)
    else
      ApiError.from_status(409, message, hint: hint, retry_after: retry_after)
    end
  end

  # @api private
  def self.parse_content_version(body)
    data = JSON.parse(body.to_s)
    version = data.is_a?(Hash) ? data["content_version"] : nil
    version if version.is_a?(String) && !version.empty?
  rescue JSON::ParserError, EncodingError
    nil
  end

  # Extracts a filename from the last path segment of a URL.
  # Falls back to "download" if the URL is unparseable or has no path segments.
  def self.filename_from_url(raw_url)
    uri = URI.parse(raw_url)
    path = uri.path
    return "download" if path.nil? || path.empty? || path == "/" || path.end_with?("/")

    segments = path.split("/").reject(&:empty?)
    return "download" if segments.empty?

    last = segments.last
    return "download" if last.nil? || last.empty? || last == "." || last == "/"

    URI::RFC2396_PARSER.unescape(last)
  rescue URI::InvalidURIError
    "download"
  end

  # Parses error message from response body. A key is used only when its
  # value is a String (SPEC section 6), so a malformed scalar member such as
  # {"error": {}} cannot raise or leak a non-string into the message.
  # @param body [String, nil]
  # @return [String, nil]
  def self.parse_error_message(body)
    return nil if body.nil? || body.empty?

    Security.check_body_size!(body, Security::MAX_ERROR_BODY_BYTES, "Error")

    data = JSON.parse(body)
    msg = data.is_a?(Hash) ? [ data["error"], data["message"] ].find { |value| value.is_a?(String) } : nil
    msg ? Security.truncate(msg) : nil
  rescue JSON::ParserError, ApiError
    nil
  end

  # Parses the SPEC section 6 step-3 hint from a response body: the
  # "error_description" key, used only when its value is a non-empty String,
  # truncated like the message.
  # @param body [String, nil]
  # @return [String, nil]
  def self.parse_error_hint(body)
    return nil if body.nil? || body.empty?

    Security.check_body_size!(body, Security::MAX_ERROR_BODY_BYTES, "Error")

    data = JSON.parse(body)
    hint = data.is_a?(Hash) ? data["error_description"] : nil
    hint.is_a?(String) && !hint.empty? ? Security.truncate(hint) : nil
  rescue JSON::ParserError, ApiError
    nil
  end

  # Extracts the people whose destination-project access requires confirmation.
  # @param body [String, nil]
  # @return [Array<Basecamp::Types::TemplateLibraryConfirmationPerson>, nil]
  def self.parse_template_library_confirmation_people(body)
    return nil if body.nil? || body.empty?

    Security.check_body_size!(body, Security::MAX_ERROR_BODY_BYTES, "Error")
    data = JSON.parse(body)
    people = data.is_a?(Hash) ? data["people"] : nil
    return nil unless people.is_a?(Array) && !people.empty?

    valid = people.all? do |person|
      person.is_a?(Hash) && person["id"].is_a?(Integer) && person["id"].positive? &&
        person["name"].is_a?(String) && !person["name"].empty? &&
        person["avatar_url"].is_a?(String) && !person["avatar_url"].empty?
    end
    return nil unless valid

    people.map { |person| Types::TemplateLibraryConfirmationPerson.new(person) }
  rescue JSON::ParserError, ApiError
    nil
  end

  # Extracts the field-keyed validation errors map from a response body — the
  # Rails RecordInvalid rendering {"errors" => {"field" => ["msg", ...]}}.
  # Entries whose value is not an array are skipped, non-string elements are
  # dropped, and a map with no usable entries is treated as absent (nil).
  # @param body [String, nil]
  # @return [Hash{String => Array<String>}, nil]
  def self.parse_field_errors(body)
    return nil if body.nil? || body.empty?

    Security.check_body_size!(body, Security::MAX_ERROR_BODY_BYTES, "Error")

    data = JSON.parse(body)
    errors = data.is_a?(Hash) ? data["errors"] : nil
    if errors.is_a?(Array)
      parse_row_errors(errors)
    elsif errors.is_a?(Hash)
      field_errors = errors.each_with_object({}) do |(field, values), result|
        next unless values.is_a?(Array)

        messages = values.grep(String)
        result[field.to_s] = messages unless messages.empty?
      end
      field_errors.empty? ? nil : field_errors
    else
      parse_bare_field_errors(data)
    end
  rescue JSON::ParserError, ApiError
    nil
  end

  # Extracts a row-keyed errors list — the batch-invite rendering
  # {"errors" => [{"email_address" => "...", "messages" => ["..."]}, ...]}
  # (SPEC section 6 step 1b), one element per rejected row. Rows are keyed by
  # their email_address when it is a non-empty string, else by an integer
  # index, else by their position in the list; a repeated key appends.
  # All-or-nothing: one element without a usable messages array means this is
  # some other list, and the slot stays absent.
  # @param rows [Array] the parsed "errors" array
  # @return [Hash{String => Array<String>}, nil]
  def self.parse_row_errors(rows)
    return nil if rows.empty?

    rows.each_with_index.each_with_object({}) do |(row, position), result|
      return nil unless row.is_a?(Hash) && row["messages"].is_a?(Array)

      messages = row["messages"].select { |message| message.is_a?(String) && !message.empty? }
      return nil if messages.empty?

      key = if row["email_address"].is_a?(String) && !row["email_address"].empty?
        row["email_address"]
      elsif row["index"].is_a?(Integer)
        row["index"].to_s
      else
        position.to_s
      end
      (result[key] ||= []).concat(messages)
    end
  end

  # Extracts an unwrapped field map — the `render json: @webhook.errors`
  # rendering, where the whole body is {"field" => ["msg", ...]}. The gate is
  # all-or-nothing by design (SPEC section 6 step 2): with no "errors" key to
  # declare intent, only shape distinguishes a field map from any other JSON
  # object, so a single non-conforming member means this is not one.
  # @param data [Object] the parsed body
  # @return [Hash{String => Array<String>}, nil]
  def self.parse_bare_field_errors(data)
    return nil unless data.is_a?(Hash) && !data.empty?
    # Only "errors" is structurally reserved (it belongs to the wrapped path).
    # "error" and "message" are not excluded by name: a flat body carries them
    # as strings, which the shape gate below already rejects.
    return nil if data.key?("errors")

    data.each_with_object({}) do |(field, values), result|
      return nil unless values.is_a?(Array) && !values.empty?
      return nil unless values.all? { |message| message.is_a?(String) && !message.empty? }

      result[field.to_s] = values
    end
  end

  # Merges the top-level error message with the flattened field-keyed errors:
  # appended in parentheses when both are present, standing alone when only the
  # field errors are. The flattened shape — fields sorted lexicographically, a
  # field's messages joined with "; ", fields joined with ", " — is shared by
  # all six SDKs; change it everywhere or nowhere. Callers truncate the
  # composed result so the appended tail is capped too.
  # @param message [String, nil]
  # @param field_errors [Hash{String => Array<String>}, nil]
  # @return [String, nil]
  def self.compose_validation_message(message, field_errors)
    if field_errors.nil?
      message
    else
      flat = field_errors.keys.sort \
        .map { |field| "#{field}: #{field_errors[field].join("; ")}" } \
        .join(", ")
      message ? "#{message} (#{flat})" : flat
    end
  end
end
