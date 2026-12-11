# frozen_string_literal: true

# SPEC.md §25 URL Resolution: every shared conformance vector, then the Ruby
# surface the vectors cannot see.

require "test_helper"
require "json"

class ResolveUrlTest < Minitest::Test
  VECTORS_PATH = File.expand_path("../../../conformance/vectors/url-resolution.json", __dir__)
  # Read as UTF-8 whatever the locale: CI runs some jobs under LC_ALL=C, and a
  # vector holds a non-ASCII URL.
  VECTORS = JSON.parse(File.read(VECTORS_PATH, encoding: "UTF-8"))
  ROUTE_BY_NAME = Basecamp::ResourceRoutes::ROUTES.to_h { |route| [ route[:name], route ] }

  def account(base_url: VECTORS["config"]["base_url"], account_id: VECTORS["config"]["account_id"], development_http_hosts: nil)
    config = Basecamp::Config.new(base_url: base_url, development_http_hosts: development_http_hosts)
    Basecamp::Client.new(config: config, token_provider: Basecamp::StaticTokenProvider.new("test")).for_account(account_id)
  end

  def test_the_vectors_are_all_here
    assert_equal 460, VECTORS["cases"].size
    assert VECTORS["cases"].any? { |c| c["expect"]["error"] }
    assert VECTORS["cases"].any? { |c| c["expect"]["anchor"] }
    assert VECTORS["cases"].any? { |c| c["expect"]["has_unapplied_query"] }
  end

  BASE_URL_VECTORS = JSON.parse(File.read(File.expand_path("../../../conformance/vectors/url-resolution-base-urls.json", __dir__), encoding: "UTF-8"))

  # SPEC.md §25 "Which configuration it reads": a client that refuses a base
  # URL passes a case expecting foreign (that base gives no origin) or marked
  # client_may_refuse.
  def test_every_base_url_vector
    assert_not_empty BASE_URL_VECTORS["cases"]
    failures = BASE_URL_VECTORS["cases"].filter_map do |c|
      resolver = \
        begin
          account(base_url: c["base_url"], account_id: "1234567")
        rescue Basecamp::Error, ArgumentError
          nil
        end
      got = \
        if resolver
          resolver.resolve_url(c["url"]).outcome.to_s
        elsif c["client_may_refuse"]
          c["expect"]["outcome"]
        else
          "foreign"
        end
      "#{c["name"]}: #{got}, want #{c["expect"]["outcome"]}" unless got == c["expect"]["outcome"]
    end

    assert_empty failures, failures.join("\n")
  end

  def test_every_conformance_vector
    resolver = account
    failures = VECTORS["cases"].filter_map do |c|
      problem = check_case(resolver, c)
      "#{c["name"]} (#{c["url"]}): #{problem}" if problem
    end

    assert_empty failures, failures.join("\n")
  end

  def check_case(resolver, c)
    expect = c["expect"]
    if expect["error"]
      begin
        got = resolver.resolve_url(c["url"], origins: c["origins"])
        "want a #{expect["error"]} error, got #{got.inspect}"
      rescue Basecamp::UsageError => e
        e.code == expect["error"] ? nil : "error code #{e.code}"
      end
    else
      got = resolver.resolve_url(c["url"], origins: c["origins"])
      [
        [ got.outcome, expect["outcome"].to_sym, "outcome" ],
        [ got.account_id, expect["account_id"], "account_id" ],
        *resource_checks(got.resource, expect)
      ].filter_map { |actual, wanted, what| "#{what} = #{actual.inspect}, want #{wanted.inspect}" unless actual == wanted }.first
    end
  end

  # Absences are compared too: a nil bucket or anchor must be nil.
  def resource_checks(ref, expect)
    if expect["outcome"] != "resource"
      [ [ ref, nil, "resource" ] ]
    elsif ref.nil?
      [ [ nil, :a_resource, "resource" ] ]
    else
      route = ROUTE_BY_NAME.fetch(expect["kind"])
      keys = route[:labels].to_h { |label| [ label[:name], label[:key] ] }
      params = expect["params"].to_h { |param| [ keys.fetch(param["name"]), param["value"] ] }
      # Types are compared too, since 2 == 2.0 in Ruby; and the kind's symbol is
      # derived here from the vector, not read back from the emitted table.
      typed = ->(value) { value.is_a?(Hash) ? value.map { |k, v| [ k, v, v.class ] } : [ value, value.class ] }
      [
        [ ref.kind, expect["kind"].gsub(/([a-z0-9])([A-Z])/, '\1_\2').downcase.to_sym, "kind" ],
        [ ref.kind, route[:kind], "kind (table)" ],
        [ ref.operation, expect["operation"], "operation" ],
        [ typed.(ref.bucket_id), typed.(expect["bucket_id"]), "bucket_id" ],
        [ typed.(ref.params), typed.(params), "params" ],
        [ typed.(ref.anchor), typed.(expect["anchor"]), "anchor" ],
        [ ref.has_unapplied_query, expect.fetch("has_unapplied_query", false), "has_unapplied_query" ]
      ]
    end
  end

  # params splat into the generated read: the operation's method takes exactly
  # these keywords (besides request_options).
  def test_params_are_the_generated_read_methods_keywords
    services = Dir[File.expand_path("../../lib/basecamp/generated/services/*_service.rb", __dir__)].map { |f| File.read(f, encoding: "UTF-8") }

    Basecamp::ResourceRoutes::ROUTES.each do |route|
      source = services.find { |s| s.include?("operation: #{route[:operation].inspect}") }
      assert source, "#{route[:operation]}: no generated service calls it"
      method = source[/def (\w+)\(([^)]*)\)\n\s+(?:with_operation|wrap_paginated)\([^\n]*\n(?:\s+params = [^\n]*\n)?[^\n]*operation: #{Regexp.escape(route[:operation].inspect)}/, 2]
      assert method, "#{route[:operation]}: no generated method found"
      keywords = method.scan(/(\w+):(?!\s*nil)/).flatten.map(&:to_sym) - [ :request_options ]

      assert_equal route[:labels].map { |label| label[:key] }, keywords, route[:operation]
    end
  end

  def test_the_kinds_are_the_routes_kinds
    assert_equal 74, Basecamp::ResourceRoutes::KINDS.size
    assert_equal Basecamp::ResourceRoutes::ROUTES.map { |route| route[:kind] }, Basecamp::ResourceRoutes::KINDS
  end

  def test_the_result_is_frozen_all_the_way_down
    got = account.resolve_url("https://3.basecamp.com/1234567/buckets/1/chats/2@3#__recording_4")

    assert_predicate got, :resource?
    assert_predicate got, :frozen?
    assert_predicate got.account_id, :frozen?
    assert_predicate got.resource, :frozen?
    assert_predicate got.resource.params, :frozen?
    assert_equal({ campfire_id: 2, line_id: 3 }, got.resource.params)
    assert_equal 3, got.resource[:line_id]
    assert_equal 4, got.resource.anchor
    assert_raises(FrozenError) { got.resource.params[:line_id] = 5 }

    occurrence = account.resolve_url("https://3.basecamp.com/1234567/schedule_entries/5/occurrences/20261208").resource
    assert_raises(FrozenError) { occurrence[:date].replace("2026-12-09") }
  end

  def test_predicates
    {
      "https://3.basecamp.com/1234567/buckets/1/todos/2" => :resource?,
      "https://3.basecamp.com/7654321/buckets/1/todos/2" => :other_account?,
      "https://3.basecamp.com/1234567/buckets/1/todos" => :unrecognized?,
      "https://example.com/1234567/buckets/1/todos/2" => :foreign?,
      "nope" => :invalid?
    }.each do |url, predicate|
      got = account.resolve_url(url)
      assert got.public_send(predicate), "#{url}: #{got.inspect}"
      assert_equal 1, Basecamp::ResolvedUrl.outcomes.count { |o| got.public_send(:"#{o}?") }
    end
  end

  # Ruby's split drops trailing empty fields unless told not to.
  def test_trailing_and_inner_empty_segments
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2/"), :resource?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2//"), :invalid?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets//todos/2"), :invalid?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets/1/chats/2@"), :unrecognized?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets/1/chats/@3"), :unrecognized?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/buckets/1/chats/2@3@4"), :unrecognized?
    assert_predicate account.resolve_url("https://3.basecamp.com.:443/1234567/buckets/1/todos/2"), :invalid?
  end

  # Date's default calendar is Julian before 1582-10-15; the spec's is
  # proleptic Gregorian.
  def test_dates_are_proleptic_gregorian
    occurrence = ->(date) { account.resolve_url("https://3.basecamp.com/1234567/schedule_entries/5/occurrences/#{date}") }

    assert_equal "1582-10-10", occurrence.("15821010").resource[:date]
    assert_equal "1600-02-29", occurrence.("1600-02-29").resource[:date]
    assert_equal "0001-01-01", occurrence.("00010101").resource[:date]
    assert_predicate occurrence.("1500-02-29"), :unrecognized?
    assert_predicate occurrence.("00000101"), :unrecognized?
    assert_predicate occurrence.("2026-0101"), :unrecognized?
    assert_predicate occurrence.("2026-02-30"), :unrecognized?
  end

  # Integer() and to_i accept spellings an id label must not.
  def test_id_spellings
    todo = ->(id) { account.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/#{id}") }

    assert_equal 9_007_199_254_740_991, todo.("9007199254740991").resource[:todo_id]
    %w[9007199254740992 1_000 12abc 0x1F 012 0 +1 -1].each do |id|
      assert_predicate todo.(id), :unrecognized?, id
    end
  end

  def test_what_is_not_a_url_string_is_invalid
    assert_predicate account.resolve_url(nil), :invalid?
    assert_predicate account.resolve_url(42), :invalid?
    assert_predicate account.resolve_url(BasicObject.new), :invalid?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/\xFF".dup.force_encoding("UTF-8")), :invalid?
    assert_predicate account.resolve_url("https://3.basecamp.com/1234567/café"), :invalid?
    assert_predicate account.resolve_url(URI("https://3.basecamp.com/1234567/buckets/1/todos/2")), :resource?
  end

  def test_a_padded_account_slug_is_returned_as_bc3_writes_it
    short = account(account_id: "1234")

    [ "0001234", "000001234" ].each do |slug|
      got = short.resolve_url("https://3.basecamp.com/#{slug}/buckets/1/todos/2")
      assert_equal [ :resource, "0001234" ], [ got.outcome, got.account_id ], slug
    end
    assert_predicate short.resolve_url("https://3.basecamp.com/1234/buckets/1/todos/2"), :unrecognized?
    other = short.resolve_url("https://3.basecamp.com/007654321/buckets/1/todos/2")
    assert_equal [ :other_account, "7654321" ], [ other.outcome, other.account_id ]
  end

  def test_a_development_host_origin_may_use_plain_http
    dev = account(base_url: "http://bc3.example.test:3001", development_http_hosts: [ "bc3.example.test" ])
    got = dev.resolve_url("http://bc3.example.test:3000/1234567/buckets/1/todos/2", origins: [ "http://bc3.example.test:3000" ])

    assert_equal :todo, got.resource.kind
    assert_predicate dev.resolve_url("http://bc3.example.test:3001/1234567/buckets/1/todos/2"), :resource?
    assert_raises(Basecamp::UsageError) { dev.resolve_url("x", origins: [ "http://other.example.test" ]) }
  end

  # A bad origin is refused before the URL is so much as looked at.
  def test_origins_are_validated_before_the_url_is_read
    untouchable = Class.new(String) do
      def b = raise("the url was read")
      def is_a?(*) = raise("the url was read")
    end.new("https://3.basecamp.com/1234567/buckets/1/todos/2")

    assert_raises(Basecamp::UsageError) { account.resolve_url(untouchable, origins: [ "ftp://example.com" ]) }
  end

  def test_origins_are_read_one_at_a_time_and_any_encoding
    assert_raises(Basecamp::UsageError) { account.resolve_url("x", origins: (1..)) }
    assert_raises(Basecamp::UsageError) { account.resolve_url("x", origins: :nope) }
    pairs = Enumerator.new { |y| y.yield "https://example.net", :bad }
    assert_raises(Basecamp::UsageError) { account.resolve_url("x", origins: pairs) }
    assert_raises(Basecamp::UsageError) { account.resolve_url("x", origins: [ BasicObject.new ]) }
    jis = "https://app.bc4-staging.com".dup.force_encoding("ISO-2022-JP")
    assert_predicate account.resolve_url("https://app.bc4-staging.com/1234567/buckets/1/todos/2", origins: [ jis ]), :resource?
    assert_raises(Basecamp::UsageError) { account.resolve_url("x", origins: [ "https://a.example/x".dup.force_encoding("ISO-2022-JP") ]) }
  end

  def test_the_base_url_is_read_as_the_client_reads_it
    padded = account(base_url: "https://3.basecampapi.com:000443")

    assert_predicate padded.resolve_url("https://app.basecamp.com/1234567/buckets/1/todos/2"), :resource?
    assert_predicate padded.resolve_url("https://3.basecampapi.com/1234567/buckets/1/todos/2"), :resource?
  end

  def test_origins_are_validated
    assert_predicate account.resolve_url("https://app.bc4-staging.com/1234567/buckets/1/todos/2", origins: "https://APP.bc4-staging.com:443"), :resource?
    [ 42, "https://a.example/x", "https://a.example?x", "https://u@a.example", "https://a.example:0", "https:// a.example", "https://[::1]" ].each do |origin|
      assert_raises(Basecamp::UsageError, origin.inspect) { account.resolve_url("https://3.basecamp.com/", origins: [ origin ]) }
    end
  end

  def test_a_staging_base_url_gets_no_production_family
    staging = account(base_url: "https://staging-3.basecampapi.com")

    assert_predicate staging.resolve_url("https://staging-3.basecampapi.com/1234567/buckets/1/todos/2"), :resource?
    assert_predicate staging.resolve_url("https://3.basecamp.com/1234567/buckets/1/todos/2"), :foreign?
  end

  # The flag joined ResourceRef after five members; an array pattern written
  # against those five keeps matching, and the flag matches by name.
  def test_an_array_pattern_still_sees_five_members
    ref = account.resolve_url("https://3.basecamp.com/1234567/reports/timesheet?start_date=2026-10-01").resource
    matched = \
      case ref
      in [ :timesheet_report, "GetTimesheetReport", nil, _, nil ] then true
      else false
      end
    assert matched
    flagged = \
      case ref
      in { has_unapplied_query: true } then true
      else false
      end
    assert flagged
  end
end
