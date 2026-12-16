# frozen_string_literal: true

# Explicit clears (SPEC.md section 18): an operation's x-basecamp-write-semantics
# lists the members its replace sends cleared when the caller leaves them unset,
# and the generator emits that fill into the body expression. Read from the
# spec, never keyed on an operation name, and refused loudly when a listed
# member can't take a clear.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesExplicitClearsTest < Minitest::Test
  REQUEST = {
    "type" => "object",
    "required" => [ "content" ],
    "properties" => {
      "content" => { "type" => "string" },
      "description" => { "type" => "string" },
      "assignee_ids" => { "type" => "array", "items" => { "type" => "integer" } },
      "done" => { "type" => "boolean" },
      "due_on" => { "type" => "string", "format" => "date" },
      "starts_on" => { "type" => "string", "format" => "date" },
      "count" => { "type" => "integer" },
      "schedule" => { "$ref" => "#/components/schemas/Schedule" },
      "notify" => { "type" => "boolean" }
    }
  }.freeze

  def setup
    @generator = ServiceGenerator.allocate
    @generator.instance_variable_set(:@schemas, {
      "WidgetRequest" => REQUEST,
      "Schedule" => { "type" => "object", "properties" => {} }
    })
  end

  def operation(write_semantics)
    {
      "operationId" => "ReplaceWidget",
      "requestBody" => { "content" => { "application/json" => {
        "schema" => { "$ref" => "#/components/schemas/WidgetRequest" }
      } } },
      "responses" => { "200" => { "content" => { "application/json" => { "schema" => { "type" => "object" } } } } }
    }.tap { |op| op["x-basecamp-write-semantics"] = write_semantics if write_semantics }
  end

  def body_expression(write_semantics)
    op = @generator.send(:parse_operation, "/widgets/{widgetId}.json", "put", operation(write_semantics))
    @generator.send(:build_body_expression, op)
  end

  def refusal(write_semantics)
    assert_raises(RuntimeError) { body_expression(write_semantics) }.message
  end

  def test_each_type_is_spelled_with_its_own_clear
    expr = body_expression("mode" => "replace", "explicitClears" => %w[description assignee_ids done])

    assert_match(/\Aexplicit_clears\(compact_params\(.*\), clears: \{ description: "", assignee_ids: \[\], done: false \}\)\z/, expr)
    assert_no_match(/nil/, expr.sub(/\Aexplicit_clears\(compact_params\(.*?\), /, ""), "a clear is never nil")
  end

  def test_a_default_source_is_emitted_beside_the_clears
    expr = body_expression("explicitClears" => %w[due_on starts_on], "explicitClearDefaults" => { "due_on" => "starts_on" })

    assert_match(/clears: \{ due_on: "", starts_on: "" \}, defaults: \{ due_on: :starts_on \}\)\z/, expr)
  end

  def test_no_declaration_keeps_the_plain_compacted_body
    assert_match(/\Acompact_params\(/, body_expression(nil))
    assert_match(/\Acompact_params\(/, body_expression("mode" => "replace", "clearsOmitted" => true))
  end

  def test_an_absent_member_is_refused_by_name
    assert_match(/ReplaceWidget: explicitClears names "title", which is not a request body member/,
                 refusal("explicitClears" => %w[title]))
  end

  def test_a_required_member_is_refused_by_name
    assert_match(/ReplaceWidget: explicitClears names "content", a required member/,
                 refusal("explicitClears" => %w[content]))
  end

  def test_a_type_with_no_clear_is_refused_by_name
    assert_match(/explicitClears names "count", whose type "integer" has no explicit clear/,
                 refusal("explicitClears" => %w[count]))
    assert_match(/explicitClears names "schedule", whose type "object" has no explicit clear/,
                 refusal("explicitClears" => %w[schedule]))
  end

  def test_a_default_outside_the_clears_or_from_an_absent_source_is_refused
    assert_match(/explicitClearDefaults names "due_on", which is not in explicitClears/,
                 refusal("explicitClears" => %w[starts_on], "explicitClearDefaults" => { "due_on" => "starts_on" }))
    assert_match(/explicitClearDefaults source "begins_on" \(for "due_on"\) is not a request body member/,
                 refusal("explicitClears" => %w[due_on], "explicitClearDefaults" => { "due_on" => "begins_on" }))
  end
end
