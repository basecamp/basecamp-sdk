# frozen_string_literal: true

# The web_origins option (SPEC.md section 24 step 2, section 25 acceptedOrigins).

require "test_helper"

class WebOriginsTest < Minitest::Test
  include TestHelper

  ORIGIN = "https://staging-3.example.test"
  PATH = "/999/buckets/5/recordings/42/subscription"
  ACCEPTED = %w[
    https://app.example.test https://APP.example.test/ https://app.example.test:443
    https://web.example.test:8443 http://3.basecamp.localhost:3001 http://dev.example.test:3001
  ].freeze
  OTHER_ORIGINS = %w[
    https://x.app.example.test https://example.test https://app.example.test.evil.test https://app.example.test.
    https://app.example.test:8443 http://app.example.test https://u@app.example.test https://app.basecamp.com
  ].freeze
  MALFORMED = [
    "", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
    "https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test", "https://app.example.test:0",
    "https://app.example.test:", "ftp://app.example.test", " https://app.example.test", "https://app.example.test\n",
    "http://app.example.test", 1, nil
  ].freeze

  def test_a_link_on_a_listed_origin_goes_to_the_base_urls_origin_with_the_credential
    ACCEPTED.each do |origin|
      WebMock.reset!
      stub = stub_request(:delete, "#{ORIGIN}#{PATH}").with(headers: { "Authorization" => "Bearer test-token" }).to_return(status: 204)

      account(web_origins: [ origin ], development_http_hosts: [ "dev.example.test" ])
        .subscriptions.unsubscribe_by_link(link: "#{origin.chomp("/")}#{PATH}")

      assert_requested stub, times: 1
      assert_not_requested :any, /\A#{Regexp.escape(origin.chomp("/"))}/
    end
  end

  def test_the_match_is_exact_and_a_refusal_sends_nothing
    links = OTHER_ORIGINS.map { |origin| "#{origin}#{PATH}" } +
      [ "/1234/buckets/5/recordings/42/subscription", "/999/my/bookmarks/x", "#{PATH}?x=1" ].map { |path| "https://app.example.test#{path}" }

    links.each do |link|
      assert_raises(Basecamp::UsageError, link) do
        account(web_origins: [ "https://app.example.test" ]).subscriptions.unsubscribe_by_link(link: link)
      end
    end
    assert_not_requested :any, /.*/
  end

  def test_none_is_listed_by_default
    assert_empty Basecamp::Config.new.web_origins
    assert_raises(Basecamp::UsageError) { account.subscriptions.unsubscribe_by_link(link: "https://app.example.test#{PATH}") }
  end

  def test_a_malformed_entry_is_refused_at_construction
    MALFORMED.each do |origin|
      assert_raises(Basecamp::UsageError, origin.inspect) { account(web_origins: [ "https://fine.example.test", origin ]) }
    end
    assert_raises(Basecamp::UsageError) { account(web_origins: "https://app.example.test") }
  end

  def test_it_is_resolve_urls_default_which_a_calls_origins_add_to
    client = account(account_id: "1234567", web_origins: [ "https://app.example.test" ])
    outcome = ->(origin, **options) { client.resolve_url("#{origin}/1234567/buckets/1/todos/2", **options).outcome }

    assert_equal :resource, outcome.("https://app.example.test")
    assert_equal :resource, outcome.("https://app.example.test", origins: [ "https://call.example.test" ])
    assert_equal :resource, outcome.("https://call.example.test", origins: [ "https://call.example.test" ])
    assert_equal :foreign, outcome.("https://call.example.test")
  end

  private
    def account(account_id: "999", **options)
      Basecamp.client(access_token: "test-token", account_id: account_id, base_url: ORIGIN, **options)
    end
end
