# frozen_string_literal: true

# A wire parameter named after a Ruby keyword (GetProgressReport's `until`)
# keeps its name as the keyword argument, but the method body can't read it by
# that name: `until: until` doesn't parse. These tests run the emitted methods,
# so a body that doesn't parse, or sends the wrong value, fails.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesKeywordParamTest < Minitest::Test
  # Stands in for the base service and records what a generated body hands it.
  class Recorder
    attr_reader :sent

    def wrap_paginated(**) = yield
    def with_operation(**) = yield
    def compact_query_params(**params) = params.compact
    def compact_params(**params) = params.compact
    def paginate(path, params:, **) = @sent = [ path, params ]
    def read_page(path, params:, **) = @sent = [ path, params ]

    def http_post(path, body:, **)
      @sent = [ path, body ]
      Struct.new(:body) { def json(**) = body }.new(body)
    end
  end

  def setup
    @generator = ServiceGenerator.allocate
    @generator.instance_variable_set(:@schemas, {})
  end

  def test_a_walk_and_its_page_sibling_send_query_params_named_for_keywords
    service = service_with(walk(%w[since until end page]))

    service.list_widgets(since: "2026-08-01", until: "2026-08-30", end: "z")
    assert_equal [ "/widgets.json", { since: "2026-08-01", until: "2026-08-30", end: "z" } ], service.sent

    service.list_widgets_page(until: "2026-08-30", page: 2)
    assert_equal [ "/widgets.json", { until: "2026-08-30", page: 2 } ], service.sent

    service.list_widgets
    assert_equal [ "/widgets.json", {} ], service.sent
  end

  def test_path_and_body_params_named_for_keywords_are_read_too
    service = service_with(write(path_param: "in", members: %w[title end]))

    service.create_widget(in: 7, title: "A", end: "2026-08-30")
    assert_equal [ "/widgets/7.json", { title: "A", end: "2026-08-30" } ], service.sent
  end

  def test_other_params_are_read_by_name
    emitted = render(walk(%w[since]))

    assert_match(/compact_query_params\(since: since\)/, emitted)
    assert_no_match(/binding/, emitted)
  end

  private
    def service_with(operation)
      Class.new(Recorder).tap { |service| service.class_eval(render(operation)) }.new
    end

    # The methods alone, without the module and class around them.
    def render(operation)
      methods = @generator.send(:generate_method, operation, service_name: "Widgets")
      methods += @generator.send(:generate_page_method, operation, service_name: "Widgets") if operation[:has_pagination]
      methods.join("\n")
    end

    def walk(query)
      parse("ListWidgets", "get", "/{accountId}/widgets.json",
        "x-basecamp-pagination" => { "style" => "link" },
        "parameters" => query.map { |name| { "name" => name, "in" => "query", "schema" => { "type" => "string" } } },
        "responses" => json_response("array"))
    end

    def write(path_param:, members:)
      parse("CreateWidget", "post", "/{accountId}/widgets/{#{path_param}}.json",
        "parameters" => [ { "name" => path_param, "in" => "path", "schema" => { "type" => "integer" } } ],
        "requestBody" => { "content" => { "application/json" => { "schema" => {
          "type" => "object", "properties" => members.to_h { |name| [ name, { "type" => "string" } ] }
        } } } },
        "responses" => json_response("object"))
    end

    def parse(operation_id, verb, path, operation)
      @generator.send(:parse_operation, path, verb, { "operationId" => operation_id }.merge(operation))
    end

    def json_response(type)
      { "200" => { "content" => { "application/json" => { "schema" => { "type" => type } } } } }
    end
end
