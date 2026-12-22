# frozen_string_literal: true

# The requestHeaderSame assertion (SPEC §19): one header on two requests,
# exactly once each, compared for equality, with `expected` saying which
# outcome holds. It pins a value the SDK minted (one Idempotency-Key on every
# attempt of a call, a new one per call), which no fixture can spell.
#
# Run: `bundle exec ruby request_header_same_test.rb`

require "minitest/autorun"
require_relative "runner"

class RequestHeaderSameTest < Minitest::Test
  KEY = "Idempotency-Key"

  def check(a, b, expected)
    RequestHeaderSame.check(a, b, KEY, expected, 1, 2)
  end

  def test_equal_values_hold_when_expected_same
    assert_nil check({ KEY => %("k") }, { KEY => %("k") }, true)
  end

  def test_different_values_hold_when_expected_different
    assert_nil check({ KEY => %("k") }, { KEY => %("j") }, false)
  end

  def test_equal_values_fail_when_expected_different
    assert_match(/to be different/, check({ KEY => %("k") }, { KEY => %("k") }, false))
  end

  def test_different_values_fail_when_expected_same
    assert_match(/to be the same/, check({ KEY => %("k") }, { KEY => %("j") }, true))
  end

  def test_the_name_matches_case_insensitively
    assert_nil check({ "idempotency-key" => %("k") }, { "IDEMPOTENCY-KEY" => %("k") }, true)
  end

  def test_missing_on_either_request_fails_whatever_expected_says
    [ true, false ].each do |expected|
      assert_match(/request index 1, but it was missing/, check({}, { KEY => %("k") }, expected))
      assert_match(/request index 2, but it was missing/, check({ KEY => %("k") }, nil, expected))
    end
  end

  def test_a_repeated_header_fails
    assert_match(/once on request index 2/, check({ KEY => %("k") }, { KEY => [ %("k"), %("k") ] }, true))
  end

  def test_expected_must_be_a_boolean
    assert_match(/must be a boolean/, check({ KEY => %("k") }, { KEY => %("k") }, "true"))
  end
end
