# frozen_string_literal: true

# open_enums refuses an enum it cannot place as a constant module, before any
# output is written (SPEC.md §10, Open Enums).

require "test_helper"

require_relative "../../scripts/generate-types"

class GenerateTypesOpenEnumsTest < Minitest::Test
  def refusal(schemas)
    _out, err = capture_subprocess_io do
      assert_raises(SystemExit) { open_enums(schemas) }
    end
    err
  end

  def enum(values, open: true)
    { "type" => "string", "enum" => values }.tap { |s| s["x-basecamp-open-enum"] = true if open }
  end

  def test_accepts_open_string_enums_sorted_by_name
    names = open_enums("B" => enum(%w[x]), "A" => enum(%w[y]), "Model" => { "type" => "object" }).map(&:first)

    assert_equal %w[A B], names
  end

  def test_refuses_an_enum_not_marked_open
    assert_match(/not marked x-basecamp-open-enum/, refusal("E" => enum(%w[a], open: false)))
  end

  def test_refuses_two_values_spelling_one_constant
    assert_match(/same constant: MESSAGE_BOARD/, refusal("E" => enum(%w[Message::Board MessageBoard])))
  end

  def test_refuses_a_non_string_enum
    assert_match(/only string enums/, refusal("E" => { "type" => "integer", "enum" => [ 1, 2 ], "x-basecamp-open-enum" => true }))
  end

  def test_refuses_an_enum_named_like_an_existing_types_constant
    assert_match(/TypeHelpers collides/, refusal("TypeHelpers" => enum(%w[a])))
  end

  def test_refuses_a_value_spelling_the_all_constant
    assert_match(/reserved constant ALL/, refusal("E" => enum(%w[all])))
  end

  def test_an_open_enum_member_and_an_array_of_them_keep_the_raw_strings
    schemas = { "Status" => enum(%w[active]), "Person" => { "type" => "object" } }
    ref = ->(name) { { "$ref" => "#/components/schemas/#{name}" } }

    assert_equal 'data["status"]', member_converter("status", ref.("Status"), schemas)
    assert_equal 'data["statuses"]', member_converter("statuses", { "type" => "array", "items" => ref.("Status") }, schemas)
    assert_equal 'parse_array(data["people"], "Person")', member_converter("people", { "type" => "array", "items" => ref.("Person") }, schemas)
  end
end
