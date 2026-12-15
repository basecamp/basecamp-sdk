# frozen_string_literal: true

# SPEC.md section 24: the generated link values and link siblings. Each sibling
# is driven through a real AccountClient against WebMock, so what is asserted
# is the request on the wire, the hooks, and the decoded response.

require "test_helper"

class LinksTest < Minitest::Test
  include TestHelper

  API = "https://3.basecampapi.com"

  class Recorder
    include Basecamp::Hooks

    attr_reader :events

    def initialize
      @events = []
    end

    def on_operation_start(info)
      @events << [ :operation_start, info ]
    end

    def on_operation_end(info, result)
      @events << [ :operation_end, info, result ]
    end

    def on_request_start(info)
      @events << [ :request_start, info ]
    end

    def on_retry(info, attempt, error, delay)
      @events << [ :retry, info, attempt, error, delay ]
    end
  end

  def setup
    # Count only this test's requests, whatever an earlier test left behind.
    WebMock.reset!
    @hooks = Recorder.new
    @account = create_account_client(account_id: "999", hooks: @hooks)
    @account.http.define_singleton_method(:sleep) { |_delay| }
  end

  def operations
    @hooks.events.select { |e| e.first == :operation_start }.map { |e| [ e[1].service, e[1].operation, e[1].is_mutation ] }
  end

  def request_urls
    @hooks.events.select { |e| e.first == :request_start }.map { |e| "#{e[1].method} #{e[1].url}" }
  end

  # -- Link values --

  def test_every_kind_in_openapi_has_a_link_class
    openapi = JSON.parse(File.read(File.expand_path("../../../openapi.json", __dir__), encoding: "UTF-8"))
    kinds = openapi["paths"].values.flat_map do |item|
      item.values.filter_map { |op| op.is_a?(Hash) && op.dig("x-basecamp-link-action", "kind") }
    end.uniq.sort

    assert_equal kinds, Basecamp::Links::BY_KIND.keys.sort
    assert_equal 7, kinds.length
    Basecamp::Links::BY_KIND.each do |kind, klass|
      assert_equal "#{kind}Link", klass.name.split("::").last
      assert_operator klass, :<, Basecamp::LinkValue
      assert_equal kind, klass.kind
    end
    assert_equal "my/bookmarks/*", Basecamp::Links::BookmarkLink.path_suffix
    assert_equal "todos/*/completion", Basecamp::Links::TodoCompletionLink::PATH_SUFFIX
  end

  def test_a_link_value_holds_the_string_frozen
    source = +"https://3.basecampapi.com/999/my/bookmarks/abc.json"
    link = Basecamp::Links::BookmarkLink.new(source)
    source << "?tampered"

    assert_equal "https://3.basecampapi.com/999/my/bookmarks/abc.json", link.to_s
    assert_equal link.to_s, link.url
    assert_predicate link, :frozen?
    assert_predicate link.to_s, :frozen?
    assert_equal "Bookmark", link.kind
    assert_match(/BookmarkLink/, link.inspect)
  end

  def test_link_values_compare_by_kind_and_url
    url = "https://3.basecampapi.com/999/my/bookmarks/abc.json"
    assert_equal Basecamp::Links::BookmarkLink.new(url), Basecamp::Links::BookmarkLink.new(url)
    assert_equal 1, [ Basecamp::Links::BookmarkLink.new(url), Basecamp::Links::BookmarkLink.new(url) ].uniq.length
    assert_not_equal Basecamp::Links::BookmarkLink.new(url), Basecamp::Links::UnreadLink.new(url)
    assert_not_equal Basecamp::Links::BookmarkLink.new(url), url
  end

  def test_a_link_value_takes_a_string_only
    assert_raises(Basecamp::UsageError) { Basecamp::Links::BookmarkLink.new(nil) }
    assert_raises(Basecamp::UsageError) { Basecamp::Links::BookmarkLink.new(URI.parse("https://3.basecampapi.com/999")) }
  end

  # -- Siblings, one or more per kind --

  def test_get_bookmark_by_link_sends_get_verbatim_and_decodes
    link = "#{API}/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json"
    stub = stub_request(:get, link).with(headers: { "Authorization" => "Bearer #{ACCESS_TOKEN}" })
      .to_return(status: 200, body: { "bookmarked" => true }.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.bookmarks.get_bookmark_by_link(link: Basecamp::Links::BookmarkLink.new(link))

    assert_equal({ "bookmarked" => true }, result)
    assert_requested stub, times: 1
    assert_equal [ [ "bookmarks", "get_bookmark", false ] ], operations
    assert_equal [ "GET #{link}" ], request_urls
  end

  def test_a_get_sibling_retries_a_503_to_the_same_link
    link = "#{API}/999/my/bookmarks/abc"
    stub = stub_request(:get, link)
      .to_return(status: 503, body: "{}")
      .then.to_return(status: 200, body: { "bookmarked" => false }.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.bookmarks.get_bookmark_by_link(link: link)

    assert_equal false, result["bookmarked"]
    assert_requested stub, times: 2
    assert_equal [ "GET #{link}", "GET #{link}" ], request_urls
    retry_event = @hooks.events.find { |e| e.first == :retry }
    assert_equal link, retry_event[1].url
    assert_equal [ [ "bookmarks", "get_bookmark", false ] ], operations
  end

  def test_the_get_sibling_keeps_the_operations_retry_policy
    # GetBookmark declares maxAttempts 3 and retryOn [429, 503]: 500 is not in
    # it, so the first 500 is final, exactly as for the id-addressed method.
    link = "#{API}/999/my/bookmarks/abc"
    stub = stub_request(:get, link).to_return(status: 500, body: "{}")

    assert_raises(Basecamp::ApiError) { @account.bookmarks.get_bookmark_by_link(link: link) }
    assert_requested stub, times: 1
  end

  def test_bookmark_readable_by_link_puts_with_no_body
    link = "#{API}/999/my/bookmarks/sgid--abc"
    stub = stub_request(:put, link).with { |req| req.body.to_s.empty? || req.body == "null" }.to_return(status: 204)

    assert_nil @account.bookmarks.bookmark_readable_by_link(link: Basecamp::Links::BookmarkLink.new(link))
    assert_requested stub, times: 1
    assert_equal [ [ "bookmarks", "bookmark_readable", true ] ], operations
  end

  def test_delete_bookmark_by_link_accepts_a_plain_string
    link = "#{API}/999/my/bookmarks/sgid--abc.json"
    stub = stub_request(:delete, link).to_return(status: 204)

    @account.bookmarks.delete_bookmark_by_link(link: link)
    assert_requested stub, times: 1
  end

  def test_mark_readable_unread_and_read_by_link
    link = Basecamp::Links::UnreadLink.new("#{API}/999/my/unreads/sgid--9f8e.json")
    post = stub_request(:post, link.to_s).to_return(status: 200, body: "")
    delete = stub_request(:delete, link.to_s).to_return(status: 200, body: "")

    assert_nil @account.my_notifications.mark_readable_unread_by_link(link: link)
    assert_nil @account.my_notifications.mark_readable_read_by_link(link: link)
    assert_requested post, times: 1
    assert_requested delete, times: 1
    assert_equal [ [ "mynotifications", "mark_readable_unread", true ], [ "mynotifications", "mark_readable_read", true ] ],
      operations
  end

  def test_create_bubble_up_by_link_posts_the_operations_body
    link = Basecamp::Links::BubbleUpLink.new("#{API}/999/my/readings/77/bubble_up.json")
    stub = stub_request(:post, link.to_s).with(body: { "at" => "tomorrow" }.to_json).to_return(status: 204)

    @account.bubble_ups.create_bubble_up_by_link(link: link, at: "tomorrow")

    assert_requested stub, times: 1
    assert_equal [ [ "bubbleups", "create_bubble_up", true ] ], operations
  end

  def test_get_bubble_up_by_link
    link = Basecamp::Links::BubbleUpLink.new("#{API}/999/buckets/5/recordings/42/bubble_up.json")
    stub = stub_request(:get, link.to_s)
      .to_return(status: 200, body: { "bubbled" => true, "bubble_up_at" => nil }.to_json,
                 headers: { "Content-Type" => "application/json" })

    status = @account.bubble_ups.get_bubble_up_by_link(link: link)

    assert_requested stub, times: 1
    assert_equal({ "bubbled" => true, "bubble_up_at" => nil }, status)
    assert_equal [ [ "bubbleups", "get_bubble_up", false ] ], operations
  end

  def test_delete_bubble_up_by_link
    link = "#{API}/999/buckets/5/recordings/42/bubble_up.json"
    stub = stub_request(:delete, link).to_return(status: 204)

    @account.bubble_ups.delete_bubble_up_by_link(link: Basecamp::Links::BubbleUpLink.new(link))
    assert_requested stub, times: 1
  end

  def test_star_and_unstar_bucket_by_link
    link = Basecamp::Links::StarLink.new("#{API}/999/buckets/5/stars.json")
    post = stub_request(:post, link.to_s).to_return(status: 204)
    delete = stub_request(:delete, link.to_s).to_return(status: 204)

    @account.projects.star_bucket_by_link(link: link)
    @account.projects.unstar_bucket_by_link(link: link)

    assert_requested post, times: 1
    assert_requested delete, times: 1
    assert_equal [ [ "projects", "star_bucket", true ], [ "projects", "unstar_bucket", true ] ], operations
  end

  def test_subscription_siblings_send_each_method_to_the_link
    link = Basecamp::Links::SubscriptionLink.new("#{API}/999/buckets/5/recordings/42/subscription")
    subscription = { "subscribed" => true, "count" => 1, "url" => link.to_s, "subscribers" => [] }
    json = { "Content-Type" => "application/json" }
    get = stub_request(:get, link.to_s).to_return(status: 200, body: subscription.to_json, headers: json)
    post = stub_request(:post, link.to_s).to_return(status: 200, body: subscription.to_json, headers: json)
    put = stub_request(:put, link.to_s).with(body: { "subscriptions" => [ 1, 2 ] }.to_json)
      .to_return(status: 200, body: subscription.to_json, headers: json)
    delete = stub_request(:delete, link.to_s).to_return(status: 204)

    assert_equal true, @account.subscriptions.get_by_link(link: link)["subscribed"]
    assert_equal 1, @account.subscriptions.subscribe_by_link(link: link)["count"]
    assert_equal link.to_s, @account.subscriptions.update_by_link(link: link, subscriptions: [ 1, 2 ])["url"]
    assert_nil @account.subscriptions.unsubscribe_by_link(link: link)

    [ get, post, put, delete ].each { |stub| assert_requested stub, times: 1 }
    assert_equal %w[get subscribe update unsubscribe], operations.map { |op| op[1] }
  end

  def test_a_subscription_link_written_on_the_app_host_is_sent_to_the_api_host
    stub = stub_request(:delete, "#{API}/999/buckets/5/recordings/42/subscription").to_return(status: 204)

    @account.subscriptions.unsubscribe_by_link(link: "https://app.basecamp.com/999/buckets/5/recordings/42/subscription")

    assert_requested stub, times: 1
    assert_equal [ "DELETE #{API}/999/buckets/5/recordings/42/subscription" ], request_urls
  end

  def test_todo_completion_by_link_and_its_error_mapping
    link = Basecamp::Links::TodoCompletionLink.new("#{API}/999/todos/456/completion.json")
    post = stub_request(:post, link.to_s)
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })
    delete = stub_request(:delete, link.to_s).to_return(status: 204)

    error = assert_raises(Basecamp::NotFoundError) { @account.todos.complete_by_link(link: link) }
    assert_equal "not_found", error.code
    @account.todos.uncomplete_by_link(link: link)

    assert_requested post, times: 1
    assert_requested delete, times: 1
    ends = @hooks.events.select { |e| e.first == :operation_end }
    assert_kind_of Basecamp::NotFoundError, ends.first[2].error
    assert_equal [ [ "todos", "complete", true ], [ "todos", "uncomplete", true ] ], operations
  end

  def test_subtask_completion_by_link
    link = Basecamp::Links::SubtaskCompletionLink.new("#{API}/999/subtasks/7/completion.json")
    post = stub_request(:post, link.to_s).to_return(status: 204)
    delete = stub_request(:delete, link.to_s).to_return(status: 204)

    @account.subtasks.complete_by_link(link: link)
    @account.subtasks.uncomplete_by_link(link: link)

    assert_requested post, times: 1
    assert_requested delete, times: 1
    assert_equal [ [ "subtasks", "complete", true ], [ "subtasks", "uncomplete", true ] ], operations
  end

  # -- Refusal: before any request and before the operation hooks --

  def test_a_refused_link_sends_nothing_and_fires_no_hook
    refused = [
      -> { @account.bookmarks.delete_bookmark_by_link(link: "https://evil.example.com/999/my/bookmarks/abc.json") },
      -> { @account.bookmarks.delete_bookmark_by_link(link: "#{API}/1234/my/bookmarks/abc.json") },
      -> { @account.bookmarks.get_bookmark_by_link(link: "/999/my/bookmarks/abc.json") },
      -> { @account.my_notifications.mark_readable_read_by_link(link: "#{API}/999/my/bookmarks/abc.json") },
      -> { @account.my_notifications.mark_readable_read_by_link(link: Basecamp::Links::BookmarkLink.new("#{API}/999/my/unreads/abc")) },
      -> { @account.todos.complete_by_link(link: Basecamp::Links::SubtaskCompletionLink.new("#{API}/999/subtasks/1/completion.json")) },
      -> { @account.todos.complete_by_link(link: nil) },
      -> { @account.projects.star_bucket_by_link(link: "http://localhost:3000/999/buckets/5/stars.json") }
    ]

    refused.each do |call|
      error = assert_raises(Basecamp::UsageError, &call)
      assert_equal "usage", error.code
    end
    assert_empty @hooks.events
    assert_not_requested :any, /.*/
  end

  def test_a_link_with_a_secret_is_refused_through_a_sibling_without_naming_it
    [
      "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
      "#{API}/999/my/bookmarks/x.json?token=s3cr3t"
    ].each do |link|
      error = assert_raises(Basecamp::UsageError) { @account.bookmarks.delete_bookmark_by_link(link: link) }
      assert_equal "usage", error.code
      chain = []
      cause = error
      while cause
        chain << cause
        cause = cause.cause
      end
      chain.each { |e| assert_no_match(/s3cr3t/, "#{e.message} #{e.inspect} #{e.full_message(highlight: false)}") }
    end
    assert_empty @hooks.events
    assert_not_requested :any, /.*/
  end

  def test_an_upper_case_origin_is_sent_to_the_configured_origin_with_the_path_as_written
    stub = stub_request(:get, "#{API}/999/my/bookmarks/abc").to_return(status: 200, body: "{}", headers: { "Content-Type" => "application/json" })
    @account.bookmarks.get_bookmark_by_link(link: "HTTPS://3.BasecampAPI.com:443/999/my/bookmarks/abc")
    assert_requested stub, times: 1
    assert_equal [ "GET #{API}/999/my/bookmarks/abc" ], request_urls
  end

  # -- The executor seam (SPEC §13 "Request Executor") --

  # Records each request and answers it from the block (default: 204).
  class FakeExecutor
    attr_reader :requests

    def initialize(&responder)
      @responder = responder || ->(_request) { Basecamp::ExecutorResponse.new(status: 204, body: "") }
      @requests = []
    end

    def call(request)
      @requests << request
      @responder.call(request)
    end
  end

  # Records the request it is handed, then sends it with the SDK's own stack.
  class RecordingDefaultExecutor
    attr_reader :urls

    def initialize(default)
      @default = default
      @urls = []
    end

    def call(request)
      @urls << request.url
      @default.call(request)
    end
  end

  def executor_account(executor, base_url: API)
    Basecamp::Client.new(config: Basecamp::Config.new(base_url: base_url), executor: executor, hooks: @hooks) \
      .for_account("999")
  end

  def test_a_link_siblings_request_options_reach_the_executor_as_its_operations_do
    json = ->(_request) { Basecamp::ExecutorResponse.new(status: 200, body: '{"bookmarked":true}') }
    executor = FakeExecutor.new(&json)
    account = executor_account(executor)
    key = Object.new.freeze
    options = Basecamp::RequestOptions.new(values: { key => :only_if_cached }, headers: { "X-Trace" => "t-1" })

    assert_equal({ "bookmarked" => true }, \
      account.bookmarks.get_bookmark_by_link(link: "#{API}/999/my/bookmarks/abc.json", request_options: options))
    account.bookmarks.get_bookmark(recording_id: 42, request_options: options)
    by_link, by_id = executor.requests

    assert_equal 2, executor.requests.length
    assert_same options, by_link.request_options
    assert_equal :only_if_cached, by_link.request_options.values[key]
    assert_equal "t-1", by_link.header("X-Trace")
    assert_equal "GET", by_link.method
    assert_equal "#{API}/999/my/bookmarks/abc.json", by_link.url
    assert_nil by_link.header("Authorization")
    %i[operation_id method idempotent retry_policy].each do |field|
      assert_equal by_id.public_send(field), by_link.public_send(field), "#{field} differs from the id-addressed call's"
    end
    assert_equal "GetBookmark", by_link.operation_id
    assert_equal %w[bookmarks get_bookmark], [ by_link.operation.service, by_link.operation.operation ]
    assert_equal [ by_id.operation.service, by_id.operation.operation, by_id.operation.is_mutation ], \
      [ by_link.operation.service, by_link.operation.operation, by_link.operation.is_mutation ]
    assert_nil by_link.operation.resource_id, "a link carries no id the SDK reads"
    assert_equal 42, by_id.operation.resource_id
  end

  def test_a_mutating_link_sibling_hands_the_executor_its_body_and_options
    executor = FakeExecutor.new
    account = executor_account(executor)
    options = Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => "k-1" })

    assert_nil account.bubble_ups.create_bubble_up_by_link(link: "#{API}/999/my/readings/77/bubble_up.json", at: "now",
      request_options: options)
    assert_equal 1, executor.requests.length
    request = executor.requests.first

    assert_same options, request.request_options
    assert_equal "k-1", request.header("Idempotency-Key")
    account.bubble_ups.create_bubble_up(recording_id: 77, at: "now", request_options: options)
    by_id = executor.requests.last
    assert_equal [ "POST", "CreateBubbleUp" ], [ request.method, request.operation_id ]
    %i[idempotent retry_policy headers].each do |field|
      assert_equal by_id.public_send(field), request.public_send(field), "#{field} differs from the id-addressed call's"
    end
    assert_equal({ "at" => "now" }, JSON.parse(request.body.data))
    assert_equal "#{API}/999/my/readings/77/bubble_up.json", request.url
    assert_equal [ [ "bubbleups", "create_bubble_up", true ] ] * 2, operations
  end

  # configure is refused under an app executor (SPEC §13) for a link sibling as
  # for any operation: the sibling's options take the operation's path.
  def test_configure_on_a_link_sibling_is_refused_under_an_app_executor_before_execute
    executor = FakeExecutor.new
    account = executor_account(executor)
    options = Basecamp::RequestOptions.new(configure: ->(_req) { })

    error = assert_raises(Basecamp::UsageError) do
      account.bookmarks.delete_bookmark_by_link(link: "#{API}/999/my/bookmarks/abc.json", request_options: options)
    end
    assert_match(/configure is not available with an app executor/, error.message)
    assert_empty executor.requests
  end

  def test_a_refused_link_reaches_the_executor_zero_times
    executor = FakeExecutor.new
    account = executor_account(executor)
    refused = [
      -> { account.bookmarks.delete_bookmark_by_link(link: "https://evil.example.com/999/my/bookmarks/abc.json") },
      -> { account.bookmarks.delete_bookmark_by_link(link: "#{API}/1234/my/bookmarks/abc.json") },
      -> { account.bookmarks.get_bookmark_by_link(link: "/999/my/bookmarks/abc.json") },
      -> { account.bookmarks.delete_bookmark_by_link(link: "#{API}/999/my/bookmarks/%2E%2E/x.json") },
      -> { account.my_notifications.mark_readable_read_by_link(link: "#{API}/999/my/bookmarks/abc.json") },
      -> { account.todos.complete_by_link(link: "#{API}/999/todos/1%2F2/completion.json") },
      -> { account.projects.star_bucket_by_link(link: "http://localhost:3000/999/buckets/5/stars.json") },
      lambda do
        account.bookmarks.get_bookmark_by_link(link: "#{API}/999/my/bookmarks/abc.json?x=1",
          request_options: Basecamp::RequestOptions.new(headers: { "X-Trace" => "t" }))
      end
    ]

    refused.each do |call|
      error = assert_raises(Basecamp::UsageError, &call)
      assert_equal "usage", error.code
    end
    assert_empty executor.requests
    assert_empty @hooks.events
  end

  def test_an_encoded_slash_in_an_sgid_reaches_the_executors_url_byte_for_byte
    executor = FakeExecutor.new
    link = "#{API}/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"

    executor_account(executor).my_notifications.mark_readable_read_by_link(link: Basecamp::Links::UnreadLink.new(link))

    assert_equal [ link ], executor.requests.map(&:url)
  end

  # -- The wire: an encoded slash in an sgid is sent as written --

  # Proved against a real socket, not WebMock, whose URI normalisation could
  # hide a decode or a double encode: a one-shot HTTP server records the raw
  # request line Net::HTTP (through Faraday) actually wrote. Once on a client
  # with no executor, once on a client whose executor wraps the public
  # DefaultExecutor, which takes the executor route (ExecutorRequest#url) to
  # the same stack.
  SGID_PATH = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"

  def test_an_encoded_slash_in_an_sgid_reaches_the_wire_unchanged
    request_line = with_one_shot_server do |base|
      account = create_account_client(account_id: "999", config: Basecamp::Config.new(base_url: base, max_retries: 1))
      account.my_notifications.mark_readable_read_by_link(link: Basecamp::Links::UnreadLink.new("#{base}#{SGID_PATH}"))
    end

    assert_equal "DELETE #{SGID_PATH} HTTP/1.1\r\n", request_line
  end

  def test_an_encoded_slash_in_an_sgid_reaches_the_wire_unchanged_through_the_default_executor
    executor = nil
    request_line = with_one_shot_server do |base|
      config = Basecamp::Config.new(base_url: base, max_retries: 1)
      executor = RecordingDefaultExecutor.new(Basecamp::DefaultExecutor.new(config: config, token_provider: token_provider))
      account = Basecamp::Client.new(config: config, executor: executor).for_account("999")
      account.my_notifications.mark_readable_read_by_link(link: Basecamp::Links::UnreadLink.new("#{base}#{SGID_PATH}"))
    end

    assert_equal [ SGID_PATH ], executor.urls.map { |url| url[%r{\Ahttp://[^/]+(/.*)\z}, 1] }
    assert_equal "DELETE #{SGID_PATH} HTTP/1.1\r\n", request_line
  end

  private
    # Runs the block with the base URL of a loopback server that answers one
    # request 200 and returns that request's request line.
    def with_one_shot_server
      require "socket"
      server = TCPServer.new("127.0.0.1", 0)
      base = "http://127.0.0.1:#{server.addr[1]}"
      request_line = nil
      thread = Thread.new do
        client = server.accept
        request_line = client.gets
        while (line = client.gets) && line != "\r\n"; end
        client.write("HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        client.close
      end
      WebMock.allow_net_connect!
      yield base
      thread.join(5)
      request_line
    ensure
      WebMock.disable_net_connect!
      server&.close
    end
end
