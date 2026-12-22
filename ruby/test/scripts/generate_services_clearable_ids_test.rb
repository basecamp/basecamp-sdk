# frozen_string_literal: true

# How the services generator reads x-basecamp-clearable (SPEC.md section 18):
# an optional integer member is documented as taking the "" that clears it, and
# is sent as given; a string already takes "" and keeps its documentation.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesClearableIdsTest < Minitest::Test
  CLEARABLE = { "x-basecamp-clearable" => {} }.freeze

  def parse(properties, required: [])
    generator = ServiceGenerator.allocate
    generator.instance_variable_set(:@schemas, {
      "UpdateWidget" => { "type" => "object", "properties" => properties, "required" => required }
    })
    op = generator.send(:parse_operation, "/widgets/{widgetId}.json", "put", {
      "operationId" => "UpdateWidget",
      "requestBody" => { "content" => { "application/json" => {
        "schema" => { "$ref" => "#/components/schemas/UpdateWidget" }
      } } },
      "responses" => { "200" => { "content" => { "application/json" => { "schema" => { "type" => "object" } } } } }
    })
    [ generator, op ]
  end

  def test_a_clearable_integer_is_documented_with_its_clear
    generator, op = parse({
      "owner_id" => { "type" => "integer", **CLEARABLE },
      "shelf_id" => { "type" => "integer" },
      "due_on" => { "type" => "string", "format" => "date", **CLEARABLE }
    })
    docs = generator.send(:param_doc_lines, op).join("\n")

    assert_includes docs, "# @param owner_id [Integer, String, nil] owner id.\n" \
                          "      #   Unset (nil) leaves it unchanged, an id sets it, and \"\" removes it."
    assert_includes docs, "# @param shelf_id [Integer, nil] shelf id\n"
    assert_includes docs, "# @param due_on [String, nil] due on (YYYY-MM-DD)"
    assert_includes generator.send(:build_body_expression, op), "owner_id: owner_id"
  end

  def test_a_clearable_member_that_cannot_say_all_three_is_refused
    required = assert_raises(RuntimeError) { parse({ "owner_id" => { "type" => "integer", **CLEARABLE } }, required: [ "owner_id" ]) }
    assert_match(/\AUpdateWidget\.owner_id: .*required member/, required.message)

    boolean = assert_raises(RuntimeError) { parse({ "pinned" => { "type" => "boolean", **CLEARABLE } }) }
    assert_match(/\AUpdateWidget\.pinned: .*string or an integer only/, boolean.message)
  end
end
