# frozen_string_literal: true

# requestQueryParam's failing branches, which no committed fixture can reach.
#
# Run: `bundle exec ruby query_param_test.rb`

require "minitest/autorun"
require_relative "runner"

class QueryParamTest < Minitest::Test
  QUERY = "q=hello&ids%5B%5D=1&ids%5B%5D=2&blank="

  def test_first_value
    assert_nil QueryParam.check(QUERY, "q", "hello")
    refute_nil QueryParam.check(QUERY, "q", "bye")
  end

  def test_all_values_in_order
    assert_nil QueryParam.check(QUERY, "ids[]", %w[1 2])
    refute_nil QueryParam.check(QUERY, "ids[]", %w[2 1])
    refute_nil QueryParam.check(QUERY, "ids[]", %w[1])
  end

  def test_string_compares_the_first_value_only
    assert_nil QueryParam.check(QUERY, "ids[]", "1")
  end

  def test_present_but_empty_is_present
    assert_nil QueryParam.check(QUERY, "blank", "")
  end

  def test_missing_fails
    refute_nil QueryParam.check(QUERY, "absent", "")
    refute_nil QueryParam.check(QUERY, "absent", [])
    refute_nil QueryParam.check(nil, "q", "hello")
  end
end
