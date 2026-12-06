# frozen_string_literal: true

# Contracts for the requestBodyRaw and requestHeaderValue assertions, pinned
# against the shapes every runner must agree on: raw bytes compared exactly
# (utf8 default, base64 optional, no body as zero bytes), and a header name
# matched case-insensitively with its first value compared exactly.
#
# Run: `bundle exec ruby request_assertions_test.rb`

require "minitest/autorun"
require_relative "runner"

class RequestAssertionsTest < Minitest::Test
  def test_raw_body_matches_utf8_bytes
    assert_nil RequestBodyRaw.check("hello upload".b, "hello upload")
    assert_nil RequestBodyRaw.check("hello upload".b, "hello upload", "utf8")
  end

  def test_raw_body_compares_multibyte_utf8_as_bytes
    assert_nil RequestBodyRaw.check("caf\u00e9".encode("UTF-8").b, "caf\u00e9")
  end

  def test_raw_body_decodes_base64
    assert_nil RequestBodyRaw.check("\x89PNG".b, ["\x89PNG".b].pack("m0"), "base64")
  end

  def test_raw_body_mismatch_fails
    refute_nil RequestBodyRaw.check("hello".b, "hello upload")
  end

  def test_no_body_is_zero_bytes
    assert_nil RequestBodyRaw.check(nil, "")
    refute_nil RequestBodyRaw.check(nil, "hello upload")
  end

  def test_raw_body_rejects_an_unknown_encoding
    refute_nil RequestBodyRaw.check("x", "x", "latin1")
  end

  def test_raw_body_rejects_invalid_base64
    refute_nil RequestBodyRaw.check("x", "not base64!", "base64")
  end

  def test_raw_body_refuses_a_non_string_expected
    # nil.to_s is "" and 12.to_s is "12": coercing would pass a bodyless request
    # against a missing expected and "12" against an Integer.
    assert_match(/expected must be a string/, RequestBodyRaw.check(nil, nil).to_s)
    assert_match(/expected must be a string/, RequestBodyRaw.check("12".b, 12).to_s)
    assert_match(/expected must be a string/, RequestBodyRaw.check("12".b, 12, "base64").to_s)
  end

  def test_header_refuses_a_non_string_expected
    assert_match(/expected must be a string/, RequestHeaderValue.check({ "X-N" => "1" }, "X-N", 1).to_s)
    assert_match(/expected must be a string/, RequestHeaderValue.check({}, "X-N", nil).to_s)
    assert_match(/expected must be a string/, RequestHeaderValue.check({ "X-N" => "" }, "X-N", nil).to_s)
  end

  def test_header_matches_case_insensitively
    assert_nil RequestHeaderValue.check({ "Content-Type" => "image/png" }, "content-type", "image/png")
  end

  def test_header_compares_exactly
    refute_nil RequestHeaderValue.check({ "Content-Type" => "image/png; charset=binary" }, "Content-Type", "image/png")
  end

  def test_repeated_header_fails
    refute_nil RequestHeaderValue.check({ "X-A" => [ "one", "two" ] }, "x-a", "one")
    assert_nil RequestHeaderValue.check({ "X-A" => [ "one" ] }, "x-a", "one")
  end

  def test_missing_header_fails
    refute_nil RequestHeaderValue.check({}, "Content-Type", "image/png")
    refute_nil RequestHeaderValue.check(nil, "Content-Type", "image/png")
  end
end
