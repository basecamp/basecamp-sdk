# frozen_string_literal: true

# requestQueryAbsent and foreignRequestCount (SPEC §19, conformance/schema.json),
# and the {{foreignOrigin}} header token they ride with. A walk's first request
# must carry no page parameter when given page 0 or less, and a walk must not
# reach an origin a redirect or a Link named: these pin the assertion contracts
# those cases rest on, so neither can pass vacuously.
#
# Run: `bundle exec ruby request_query_test.rb`

require "minitest/autorun"
require_relative "runner"

class RequestQueryTest < Minitest::Test
  URIS = [
    "https://3.basecampapi.com/999/projects.json",
    "https://3.basecampapi.com/999/projects.json?page=2",
    "https://3.basecampapi.com/999/projects.json?status=active&page="
  ].freeze

  def test_absent_passes
    assert_nil RequestQuery.absent_failure(URIS, "page", 0)
  end

  def test_present_fails
    refute_nil RequestQuery.absent_failure(URIS, "page", 1)
  end

  def test_present_with_an_empty_value_is_present
    refute_nil RequestQuery.absent_failure(URIS, "page", -1)
    refute_nil RequestQuery.absent_failure(URIS, "page", 2)
  end

  def test_another_parameter_does_not_count
    assert_nil RequestQuery.absent_failure(URIS, "status", 1)
  end

  def test_an_index_past_the_requests_fails
    refute_nil RequestQuery.absent_failure(URIS, "page", 3)
    refute_nil RequestQuery.absent_failure(URIS, "page", -4)
    refute_nil RequestQuery.absent_failure([], "page", 0)
  end
end

class ForeignRequestCountTest < Minitest::Test
  def test_exact_expected
    assert_nil ForeignRequestCount.failure(0, 0, nil)
    refute_nil ForeignRequestCount.failure(1, 0, nil)
    refute_nil ForeignRequestCount.failure(0, 1, nil)
  end

  def test_expected_wins_over_max
    refute_nil ForeignRequestCount.failure(1, 0, 5)
  end

  def test_max_without_expected
    assert_nil ForeignRequestCount.failure(0, nil, 1)
    assert_nil ForeignRequestCount.failure(1, nil, 1)
    refute_nil ForeignRequestCount.failure(2, nil, 1)
  end

  def test_a_non_integer_expected_fails
    refute_nil ForeignRequestCount.failure(0, "0", nil)
    refute_nil ForeignRequestCount.failure(0, 0.5, nil)
  end

  # Raised while serving, the resolver's error would reach the SDK as a
  # transport error, and errorRaised would take it for the SDK's own. The case
  # fails before dispatch instead: ErrorMapper raising here would otherwise
  # satisfy errorRaised.
  def test_an_unresolved_header_token_fails_the_case_before_dispatch
    test_case = {
      "name" => "typo'd token",
      "operation" => "ListProjects",
      "mockResponses" => [
        { "status" => 200, "headers" => { "Link" => '<{{foreignOrign}}/projects.json?page=2>; rel="next"' }, "body" => [] }
      ],
      "assertions" => [ { "type" => "errorRaised" } ]
    }
    result = TestRunner.new(test_case, TestTracker.new, ErrorMapper.new(RuntimeError.new("the SDK failed"))).run
    refute result.passed
    assert_includes result.message, "fixture error: mockResponses[0].headers.Link"
  end
end

class ForeignRequestHeaderAbsentTest < Minitest::Test
  def test_holds_with_no_foreign_request
    assert_nil ForeignRequestHeaderAbsent.failure([], "Authorization")
  end

  def test_names_the_foreign_request_carrying_the_header_case_insensitively
    foreign = [{ "Accept" => "*/*" }, { "X-Api-Key" => "" }]
    assert_nil ForeignRequestHeaderAbsent.failure(foreign, "Authorization")
    assert_match(/foreign request 1/, ForeignRequestHeaderAbsent.failure(foreign, "x-api-key"))
  end
end
