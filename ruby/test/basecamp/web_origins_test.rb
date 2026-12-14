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

  # -- The public check --

  DEV_HOSTS = [ "Dev.Example.Test", "bad.test:3001", nil ].freeze
  # [origin, development_http_hosts]: every refusal reason, and accepted ones.
  CANDIDATES = [
    [ "https://app.example.test", [] ], [ "https://APP.example.test/", [] ], [ "https://web.example.test:8443", [] ],
    [ "http://localhost:3000", [] ], [ "http://3.basecamp.localhost:3001", [] ], [ "http://dev.example.test:3001", DEV_HOSTS ],
    [ "HTTP://DEV.EXAMPLE.TEST", DEV_HOSTS ], [ "http://dev.example.test:3001", [] ], [ "http://bad.test:3001", DEV_HOSTS ],
    [ "http://bad.test", [ "bad.test:3001" ] ], [ "http://app.example.test", [] ], [ "https://app.example.test/999", [] ],
    [ "https://u:p@app.example.test", [] ], [ "https://*.example.test", [] ], [ "", [] ], [ " https://app.example.test", [] ],
    [ "https://app.example.test\n", [] ], [ "https://é.example.test", [] ], [ "https://app.example.test:0", [] ],
    [ "ftp://app.example.test", [] ], [ "app.example.test", [] ], [ "https://app.example.test?x", [] ], [ nil, [] ], [ 1, [] ]
  ].freeze

  def test_the_check_accepts_origins
    [ "https://app.example.test", "https://web.example.test:8443/", "http://localhost:3000" ].each do |origin|
      assert_nil Basecamp::Config.web_origin_refusal(origin), origin
    end
    assert_nil Basecamp::Config.web_origin_refusal("http://dev.example.test:3001", development_http_hosts: [ "DEV.example.test" ])
  end

  def test_the_check_refuses_each_malformed_class_with_the_entry_and_a_reason
    {
      "https://app.example.test/999" => /no path/, "https://u:p@app.example.test" => /no path/, "" => /no path/,
      "https://*.example.test" => /no path/, "http://app.example.test" => /plain http/, nil => /not a string/, 1 => /not a string/
    }.each do |origin, reason|
      refusal = Basecamp::Config.web_origin_refusal(origin)

      assert_instance_of Basecamp::Config::Refusal, refusal, origin.inspect
      origin.nil? ? assert_nil(refusal.entry) : assert_same(origin, refusal.entry)
      assert_match reason, refusal.reason
      assert_equal "#{origin.inspect}: #{refusal.reason}", refusal.to_s
    end
  end

  def test_the_check_ignores_a_development_host_the_host_check_refuses
    assert Basecamp::Config.development_http_host_refusal("bad.test:3001")
    assert_equal "plain http is allowed only for localhost and development hosts",
      Basecamp::Config.web_origin_refusal("http://bad.test:3001", development_http_hosts: [ "bad.test:3001" ]).reason
    assert_equal "plain http is allowed only for localhost and development hosts",
      Basecamp::Config.web_origin_refusal("http://bad.test", development_http_hosts: [ "bad.test:3001", 42 ]).reason
    assert_nil Basecamp::Config.web_origin_refusal("http://dev.example.test", development_http_hosts: DEV_HOSTS)
  end

  def test_the_check_reads_a_hash_of_development_hosts_as_the_constructor_does
    # A Hash enumerates [key, value] pairs, which are not host names.
    assert_nil Basecamp::Config.web_origin_refusal("https://app.example.com", development_http_hosts: { "dev.test" => true })
    assert_not_nil Basecamp::Config.web_origin_refusal("http://dev.test", development_http_hosts: { "dev.test" => true })
  end

  def test_the_checks_refuse_an_object_with_no_methods
    entry = BasicObject.new
    refusal = Basecamp::Config.development_http_host_refusal(entry)
    assert_kind_of Basecamp::Config::Refusal, refusal
    assert_match(/BasicObject/, refusal.to_s)
    assert_nil Basecamp::Config.web_origin_refusal("https://app.example.com", development_http_hosts: [ entry ])
    assert_not_nil Basecamp::Config.web_origin_refusal(entry)
    assert_raises(Basecamp::UsageError) { Basecamp::Config.new(development_http_hosts: [ entry ]) }
  end

  def test_the_checks_development_hosts_must_be_a_list
    assert_nil Basecamp::Config.web_origin_refusal("https://app.example.test", development_http_hosts: nil)
    assert_raises(Basecamp::UsageError) do
      Basecamp::Config.web_origin_refusal("http://dev.example.test", development_http_hosts: "dev.example.test")
    end
  end

  # The app passes its unfiltered hosts to the check; the constructor gets
  # them filtered by the host check, as the app would build it.
  def test_the_constructor_refuses_an_origin_exactly_when_the_check_does
    CANDIDATES.each do |origin, hosts|
      refusal = Basecamp::Config.web_origin_refusal(origin, development_http_hosts: hosts)
      filtered = hosts.reject { |host| Basecamp::Config.development_http_host_refusal(host) }
      error = begin
        Basecamp::Config.new(web_origins: [ origin ], development_http_hosts: filtered)
        nil
      rescue Basecamp::UsageError => e
        e
      end

      assert_equal !refusal.nil?, !error.nil?, [ origin, hosts ].inspect
      assert_equal "web_origins entry refused: #{refusal.reason}", error.message if refusal
    end
  end

  private
    def account(account_id: "999", **options)
      Basecamp.client(access_token: "test-token", account_id: account_id, base_url: ORIGIN, **options)
    end
end
