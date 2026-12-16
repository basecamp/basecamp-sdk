# frozen_string_literal: true

require "test_helper"

# Config#development_http_hosts: hosts that may use plain http, so an app on a
# physical device can reach a local server over a LAN name. The exemption is
# from HTTPS only. Unlike localhost, a listed host gets no same-origin waiver:
# credentials still go only to the base URL's origin.
class DevelopmentHostsTest < Minitest::Test
  include TestHelpers

  DEV = "3.basecamp.10.0.1.1.nip.io"
  STORAGE = "storage.3.basecamp.10.0.1.1.nip.io"
  DEV_BASE = "http://#{DEV}:3001"

  def dev_config(base_url: DEV_BASE, hosts: [ DEV ], **opts)
    Basecamp::Config.new(base_url: base_url, development_http_hosts: hosts, timeout: 5, max_retries: 1, **opts)
  end

  def dev_account(**opts)
    create_account_client(config: dev_config(**opts))
  end

  def dev_http(**opts)
    Basecamp::Http.new(config: dev_config(**opts), token_provider: token_provider)
  end

  # -- Construction --

  def test_default_is_empty_and_frozen
    config = Basecamp::Config.new

    assert_equal [], config.development_http_hosts
    assert_predicate config.development_http_hosts, :frozen?
  end

  def test_listed_http_base_constructs_and_its_request_is_sent_with_the_credential
    stub = stub_request(:get, "#{DEV_BASE}/12345/projects.json")
      .with(headers: { "Authorization" => "Bearer #{access_token}" })
      .to_return(status: 200, body: "[]", headers: { "Content-Type" => "application/json" })

    assert_equal [], dev_account.projects.list.to_a
    assert_requested stub, times: 1
  end

  def test_basecamp_client_passes_the_hosts_through
    stub = stub_request(:get, "#{DEV_BASE}/12345/projects.json")
      .to_return(status: 200, body: "[]", headers: { "Content-Type" => "application/json" })

    account = Basecamp.client(access_token: access_token, account_id: account_id, base_url: DEV_BASE, \
      development_http_hosts: [ DEV ])

    assert_equal [], account.projects.list.to_a
    assert_requested stub, times: 1
  end

  def test_unlisted_http_base_is_still_usage
    assert_raises(Basecamp::UsageError) { Basecamp::Config.new(base_url: DEV_BASE) }
  end

  def test_listing_one_host_does_not_admit_another
    assert_raises(Basecamp::UsageError) { dev_config(base_url: "http://evil.example.com") }
  end

  def test_a_subdomain_of_a_listed_host_is_not_matched
    assert_raises(Basecamp::UsageError) { dev_config(base_url: "http://#{STORAGE}:3001") }
  end

  def test_a_parent_of_a_listed_host_is_not_matched
    assert_raises(Basecamp::UsageError) { dev_config(base_url: "http://nip.io", hosts: [ DEV ]) }
  end

  def test_match_is_case_insensitive_both_ways
    config = dev_config(base_url: "http://3.BASECAMP.10.0.1.1.nip.io:3001", hosts: [ "3.Basecamp.10.0.1.1.NIP.io" ])

    assert_equal [ DEV ], config.development_http_hosts
  end

  def test_any_port_is_accepted
    [ "http://#{DEV}", "http://#{DEV}:80", "http://#{DEV}:3001", "http://#{DEV}:8443" ].each do |base|
      assert_equal base, dev_config(base_url: base).base_url
    end
  end

  def test_ipv4_literal_is_accepted
    assert_equal "http://192.168.1.5:3001", dev_config(base_url: "http://192.168.1.5:3001", hosts: [ "192.168.1.5" ]).base_url
  end

  def test_userinfo_spelling_of_a_listed_host_is_not_matched
    # URI.parse, the parser Faraday dials with, reads the host as evil.test.
    assert_raises(Basecamp::UsageError) do
      dev_config(base_url: "http://listed.test@evil.test", hosts: [ "listed.test" ])
    end
  end

  def test_malformed_entries_are_rejected
    [
      "http://#{DEV}", "#{DEV}:3001", "#{DEV}/", "#{DEV}/path", "*", "*.nip.io", "", " #{DEV}",
      "user@#{DEV}", "a..b", ".a.test", "a.test.", "::1", "[::1]", nil, 42
    ].each do |entry|
      assert_raises(Basecamp::UsageError, "entry #{entry.inspect}") do
        Basecamp::Config.new(development_http_hosts: [ entry ])
      end
    end
  end

  # -- The public check --

  # One table: every refusal branch of the reason, and accepted entries.
  CANDIDATES = [
    DEV, DEV.upcase, "localhost", "192.168.1.5", "a_b.test", "x", "\u212A.test",
    "http://#{DEV}", "#{DEV}:3001", "#{DEV}/", "#{DEV}/path", "*", "*.nip.io", "", " #{DEV}", "#{DEV}\n",
    "user@#{DEV}", "a..b", ".a.test", "a.test.", "-a.test", "::1", "[::1]", "é.test", "\xFF".dup.force_encoding("UTF-8"),
    "a.test".encode("UTF-16LE"), nil, 42, :sym
  ].freeze

  def test_the_check_accepts_bare_hosts
    [ DEV, DEV.upcase, "localhost", "192.168.1.5", "a_b.test" ].each do |entry|
      assert_nil Basecamp::Config.development_http_host_refusal(entry), entry
    end
  end

  def test_the_check_refuses_each_malformed_class_with_the_entry_and_a_reason
    {
      "#{DEV}:3001" => /port/, "http://#{DEV}" => /scheme/, "#{DEV}/path" => /path/, "user@#{DEV}" => /userinfo/,
      "*.nip.io" => /wildcard/, "" => /empty/, " #{DEV}" => /whitespace/, "é.test" => /non-ASCII/, "[::1]" => /IPv6/,
      "a..b" => /not a host name/, nil => /not a string/, 42 => /not a string/
    }.each do |entry, reason|
      refusal = Basecamp::Config.development_http_host_refusal(entry)

      assert_instance_of Basecamp::Config::Refusal, refusal, entry.inspect
      entry.nil? ? assert_nil(refusal.entry) : assert_same(entry, refusal.entry)
      assert_match reason, refusal.reason
      assert_equal "#{entry.inspect}: #{refusal.reason}", refusal.to_s
    end
  end

  def test_a_refusal_is_a_value
    refusal = Basecamp::Config.development_http_host_refusal("#{DEV}:3001")

    assert_equal refusal, Basecamp::Config.development_http_host_refusal("#{DEV}:3001")
    assert_equal "carries a port; any port is allowed for a listed host", refusal.reason
    assert_equal "\"#{DEV}:3001\": carries a port; any port is allowed for a listed host", refusal.to_s
    assert_predicate refusal, :frozen?
  end

  def test_the_constructor_refuses_an_entry_exactly_when_the_check_does
    CANDIDATES.each do |entry|
      refusal = Basecamp::Config.development_http_host_refusal(entry)
      error = begin
        Basecamp::Config.new(development_http_hosts: [ entry ])
        nil
      rescue Basecamp::UsageError => e
        e
      end

      assert_equal !refusal.nil?, !error.nil?, entry.inspect
      assert_includes error.message, refusal.reason, entry.inspect if refusal
    end
  end

  def test_a_bare_string_instead_of_a_list_is_rejected
    assert_raises(Basecamp::UsageError) { Basecamp::Config.new(development_http_hosts: DEV) }
  end

  def test_any_enumerable_of_strings_is_accepted
    config = Basecamp::Config.new(development_http_hosts: Set[DEV, DEV.upcase])

    assert_equal [ DEV ], config.development_http_hosts
  end

  def test_from_env_never_reads_the_hosts
    ENV["BASECAMP_BASE_URL"] = DEV_BASE
    ENV["BASECAMP_DEVELOPMENT_HTTP_HOSTS"] = DEV

    assert_raises(Basecamp::UsageError) { Basecamp::Config.from_env }
  ensure
    ENV.delete("BASECAMP_BASE_URL")
    ENV.delete("BASECAMP_DEVELOPMENT_HTTP_HOSTS")
  end

  def test_from_file_never_reads_the_hosts
    Dir.mktmpdir do |dir|
      path = File.join(dir, "config.json")
      File.write(path, JSON.generate("base_url" => DEV_BASE, "development_http_hosts" => [ DEV ]))

      assert_raises(Basecamp::UsageError) { Basecamp::Config.from_file(path) }
    end
  end

  def test_load_from_env_checks_against_the_configs_own_hosts
    config = dev_config(base_url: "https://3.basecampapi.com")
    ENV["BASECAMP_BASE_URL"] = DEV_BASE
    config.load_from_env

    assert_equal DEV_BASE, config.base_url

    ENV["BASECAMP_BASE_URL"] = "http://#{STORAGE}:3001"
    assert_raises(Basecamp::UsageError) { config.load_from_env }
  ensure
    ENV.delete("BASECAMP_BASE_URL")
  end

  # -- Same origin still holds --

  def test_a_two_page_walk_on_a_listed_base_follows_its_own_origin
    stub_request(:get, "#{DEV_BASE}/12345/projects.json")
      .to_return(status: 200, body: '[{"id":1}]',
        headers: { "Content-Type" => "application/json", "Link" => "<#{DEV_BASE}/12345/projects.json?page=2>; rel=\"next\"" })
    page2 = stub_request(:get, "#{DEV_BASE}/12345/projects.json?page=2")
      .with(headers: { "Authorization" => "Bearer #{access_token}" })
      .to_return(status: 200, body: '[{"id":2}]', headers: { "Content-Type" => "application/json" })

    assert_equal [ 1, 2 ], dev_account.projects.list.map { |p| p["id"] }
    assert_requested page2, times: 1
  end

  def test_a_link_to_another_listed_host_is_refused_and_never_sent
    stub_request(:get, "#{DEV_BASE}/12345/projects.json")
      .to_return(status: 200, body: '[{"id":1}]',
        headers: { "Content-Type" => "application/json", "Link" => "<http://#{STORAGE}:3001/12345/projects.json?page=2>; rel=\"next\"" })
    foreign = stub_request(:any, /#{Regexp.escape(STORAGE)}/)

    assert_raises(Basecamp::ApiError) { dev_account(hosts: [ DEV, STORAGE ]).projects.list.to_a }
    assert_not_requested foreign
  end

  def test_an_absolute_url_on_another_listed_host_is_refused_and_gets_no_bearer
    foreign = stub_request(:any, /#{Regexp.escape(STORAGE)}/)
    http = dev_http(hosts: [ DEV, STORAGE ])

    assert_raises(Basecamp::UsageError) { http.get("http://#{STORAGE}:3001/12345/projects.json") }
    assert_raises(Basecamp::UsageError) { http.get_absolute("http://#{STORAGE}:3001/authorization.json") }
    assert_not_requested foreign
  end

  # Under an app executor build_url is the only origin gate (the credential
  # guard runs in the default stack), so this pins the listed host's
  # same-origin requirement there.
  def test_an_app_executor_is_never_handed_another_listed_host
    calls = []
    executor = lambda do |request|
      calls << request.url
      Basecamp::ExecutorResponse.new(status: 200, headers: {}, body: "[]")
    end
    http = Basecamp::Http.new(config: dev_config(hosts: [ DEV, STORAGE ]), executor: executor)

    error = assert_raises(Basecamp::UsageError) { http.get("http://#{STORAGE}:3001/12345/projects.json") }
    assert_match(/origin does not match/, error.message)
    assert_raises(Basecamp::UsageError) { http.get("http://#{DEV}:3002/12345/projects.json") }
    assert_empty calls

    http.get("#{DEV_BASE}/12345/projects.json")
    assert_equal [ "#{DEV_BASE}/12345/projects.json" ], calls
  end

  def test_an_absolute_url_on_the_listed_base_origin_is_accepted
    stub = stub_request(:get, "#{DEV_BASE}/12345/projects.json")
      .with(headers: { "Authorization" => "Bearer #{access_token}" })
      .to_return(status: 200, body: "[]")
    http = dev_http

    http.get("#{DEV_BASE}/12345/projects.json")
    http.get_absolute("#{DEV_BASE}/12345/projects.json")
    assert_requested stub, times: 2
  end

  def test_an_https_base_never_goes_down_to_a_listed_http_host
    http = dev_http(base_url: "https://#{DEV}")
    foreign = stub_request(:any, /\Ahttp:/)

    assert_raises(Basecamp::UsageError) { http.get("http://#{DEV}/12345/projects.json") }
    assert_raises(Basecamp::UsageError) { http.get_absolute("http://#{DEV}/12345/projects.json") }
    assert_not_requested foreign
  end

  def test_an_https_base_refuses_a_link_down_to_a_listed_http_host
    stub_request(:get, "https://#{DEV}/12345/projects.json")
      .to_return(status: 200, body: '[{"id":1}]',
        headers: { "Content-Type" => "application/json", "Link" => "<http://#{DEV}/12345/projects.json?page=2>; rel=\"next\"" })
    down = stub_request(:any, /\Ahttp:/)

    assert_raises(Basecamp::ApiError) { dev_account(base_url: "https://#{DEV}").projects.list.to_a }
    assert_not_requested down
  end

  def test_an_https_base_does_not_follow_a_redirect_down_to_a_listed_http_host
    stub_request(:get, "https://#{DEV}/12345/projects.json")
      .to_return(status: 302, headers: { "Location" => "http://#{DEV}/12345/projects.json" })
    down = stub_request(:any, /\Ahttp:/)

    assert_raises(Basecamp::ApiError) { dev_account(base_url: "https://#{DEV}").projects.list.to_a }
    assert_not_requested down
  end

  # -- Download --

  def test_download_hop2_to_a_listed_http_storage_host_carries_no_authorization
    stub_request(:get, "#{DEV_BASE}/12345/attachments/abc/download/report.pdf")
      .with(headers: { "Authorization" => "Bearer #{access_token}" })
      .to_return(status: 302, headers: { "Location" => "http://#{STORAGE}:3001/blobs/signed?sig=xyz" })
    hop2 = stub_request(:get, "http://#{STORAGE}:3001/blobs/signed?sig=xyz")
      .to_return(status: 200, body: "pdf", headers: { "Content-Type" => "application/pdf" })

    result = dev_account(hosts: [ DEV, STORAGE ]).download_url("#{DEV_BASE}/12345/attachments/abc/download/report.pdf")

    assert_equal "pdf", result.body
    assert_requested hop2, times: 1
    assert_not_requested :get, "http://#{STORAGE}:3001/blobs/signed?sig=xyz", headers: { "Authorization" => /.*/ }
  end

  # A plain-http signed URL is refused before hop 2 is sent unless it is on
  # localhost, or hop 1 was itself plain http and it is on a listed
  # development host: an https hop 1 never downgrades (parity with Rust).
  HTTPS_BASE = "https://3.basecampapi.com"

  def assert_hop2_scheme_refused(base:, hosts:, location:)
    hop1 = stub_request(:get, "#{base}/12345/attachments/abc/download/report.pdf")
      .to_return(status: 302, headers: { "Location" => location })
    hop2 = stub_request(:get, location).to_return(status: 200, body: "pdf")

    error = assert_raises(Basecamp::UsageError) do
      dev_account(base_url: base, hosts: hosts).download_url("#{base}/12345/attachments/abc/download/report.pdf")
    end

    assert_requested hop1, times: 1
    assert_not_requested hop2
    assert_match(/insecure origin/, error.message)
    assert_no_match(/sig=|blobs/, error.message)
  end

  def test_download_hop2_refuses_http_storage_after_an_https_hop1
    assert_hop2_scheme_refused(base: HTTPS_BASE, hosts: [], location: "http://storage.example.com/blobs/signed?sig=xyz")
  end

  def test_download_hop2_refuses_a_listed_http_host_after_an_https_hop1
    assert_hop2_scheme_refused(base: HTTPS_BASE, hosts: [ STORAGE ], location: "http://#{STORAGE}:3001/blobs/signed?sig=xyz")
  end

  def test_download_hop2_refuses_an_unlisted_http_host_after_a_plain_http_hop1
    assert_hop2_scheme_refused(base: DEV_BASE, hosts: [ DEV ], location: "http://storage.example.com/blobs/signed?sig=xyz")
  end

  def test_download_hop2_allows_http_localhost_after_an_https_hop1
    stub_request(:get, "#{HTTPS_BASE}/12345/attachments/abc/download/report.pdf")
      .to_return(status: 302, headers: { "Location" => "http://localhost:9/blobs/signed?sig=xyz" })
    hop2 = stub_request(:get, "http://localhost:9/blobs/signed?sig=xyz").to_return(status: 200, body: "pdf")

    result = dev_account(base_url: HTTPS_BASE, hosts: []).download_url("#{HTTPS_BASE}/12345/attachments/abc/download/report.pdf")

    assert_equal "pdf", result.body
    assert_requested hop2, times: 1
  end

  # -- Predicate --

  def test_permits_cleartext_predicate
    hosts = [ DEV ]

    assert Basecamp::Security.permits_cleartext?("http://#{DEV}:3001/x", hosts)
    assert Basecamp::Security.permits_cleartext?("HTTP://#{DEV.upcase}/x", hosts)
    assert Basecamp::Security.permits_cleartext?("http://localhost:3000/x", hosts)
    assert Basecamp::Security.permits_cleartext?("http://localhost:3000/x")
    assert_not Basecamp::Security.permits_cleartext?("http://#{DEV}/x")
    assert_not Basecamp::Security.permits_cleartext?("http://#{STORAGE}/x", hosts)
    assert_not Basecamp::Security.permits_cleartext?("http://#{DEV}@evil.test/x", hosts)
    assert_not Basecamp::Security.permits_cleartext?("ws://#{DEV}/x", hosts)
    assert_not Basecamp::Security.permits_cleartext?("http://[bad", hosts)
  end
end
