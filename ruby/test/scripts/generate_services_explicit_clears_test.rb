# frozen_string_literal: true

# Explicit clears (SPEC.md section 18): an operation's x-basecamp-write-semantics
# lists the members its replace sends cleared when the caller leaves them unset,
# and the generator emits that fill into the body expression. Read from the
# spec, never keyed on an operation name, and refused loudly when a listed
# member can't take a clear. Such an operation also gets a private partial
# sibling that sends exactly the members it is given.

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
    assert_match(/\Acompact_params\(/, body_expression("mode" => "replace"))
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

  def parsed(write_semantics)
    with_path = operation(write_semantics).merge(
      "parameters" => [ { "name" => "widgetId", "in" => "path", "required" => true, "schema" => { "type" => "integer" } } ]
    )
    @generator.send(:parse_operation, "/widgets/{widgetId}.json", "put", with_path)
  end

  def partial_sibling(write_semantics)
    @generator.send(:generate_partial_sibling, parsed(write_semantics), service_name: "widgets").join("\n")
  end

  def service(*ops, name: "widgets")
    { name: name, class_name: "WidgetsService", operations: ops }
  end

  def test_an_operation_with_explicit_clears_gets_a_partial_sibling
    op = parsed("explicitClears" => %w[description])

    assert @generator.send(:partial_sibling?, op)
    assert_equal "#{op[:method_name]}_partial", @generator.send(:partial_sibling_name, op)
    assert_not @generator.send(:partial_sibling?, parsed(nil))
    assert_not @generator.send(:partial_sibling?, parsed("mode" => "replace"))
  end

  def test_the_partial_sibling_is_private_optional_and_sends_no_clears
    op = parsed("explicitClears" => %w[description assignee_ids])
    code = partial_sibling("explicitClears" => %w[description assignee_ids])
    signature = code[/private def #{op[:method_name]}_partial\((.*)\)$/, 1]

    assert signature, code
    assert_match(/\Awidget_id:, content: nil, /, signature, "the path member stays required; every body member is optional")
    assert_match(/request_options: nil\z/, signature)
    assert_includes code, "body: compact_params("
    assert_not_includes code, "explicit_clears("
    assert_includes code, \
                    "with_operation(#{@generator.send(:build_hook_kwargs, op, "widgets")}) do", "same hooks and operation"
    assert_includes code, 'operation: "ReplaceWidget"'
  end

  def test_a_partial_sibling_name_already_taken_is_refused
    op = parsed("explicitClears" => %w[description])
    clash = op.merge(operation_id: "OtherWidget", method_name: "#{op[:method_name]}_partial", explicit_clears: [])

    error = assert_raises(RuntimeError) { @generator.send(:check_partial_sibling_names!, service(op, clash)) }
    assert_match(/ReplaceWidget: partial sibling "#{op[:method_name]}_partial" collides/, error.message)
  end

  def test_a_partial_sibling_with_query_parameters_is_refused
    op = parsed("explicitClears" => %w[description]).merge(query_params: [ { name: "q" } ])

    error = assert_raises(RuntimeError) { @generator.send(:check_partial_sibling_names!, service(op)) }
    assert_match(/takes path and JSON body members only/, error.message)
  end
end
