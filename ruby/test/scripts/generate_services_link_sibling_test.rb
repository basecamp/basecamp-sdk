# frozen_string_literal: true

# The link sibling the services generator emits next to every operation with
# x-basecamp-link-action (SPEC.md section 24), and its refusals. Asserted
# against the emitted source, the way the page-sibling test does.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesLinkSiblingTest < Minitest::Test
  def setup
    @generator = ServiceGenerator.allocate
    @generator.instance_variable_set(:@schemas, {
      "PokeWidgetRequestContent" => {
        "type" => "object",
        "required" => [ "reason" ],
        "properties" => { "reason" => { "type" => "string" }, "at" => { "type" => "string" } }
      },
      "LinkBody" => { "type" => "object", "properties" => { "link" => { "type" => "string" } } },
      "UrlBody" => { "type" => "object", "properties" => { "url" => { "type" => "string" } } }
    })
  end

  def test_a_get_action_gets_a_sibling_that_validates_before_its_hooks
    emitted = render_service([ operation("GetWidget", "get", kind: "Widget", returns: true) ])

    sibling = emitted[/      def get_widget_by_link.*?\n      end\n/m]
    assert sibling, "expected get_widget_by_link in:\n#{emitted}"
    assert_match(/def get_widget_by_link\(link:, request_options: nil\)/, sibling)
    lines = sibling.lines.map(&:strip)
    assert_equal "url = link_url(link, Basecamp::Links::WidgetLink)", lines[1], "validation precedes the hooks"
    assert_equal 'with_operation(service: "widgets", operation: "get_widget", is_mutation: false) do', lines[2],
      "hooks name the id-addressed method, with no ids"
    assert_equal 'http_get(url, operation: "GetWidget", request_options: request_options).json(operation: "GetWidget")', lines[3]
    assert_match(/# @param link \[Basecamp::Links::WidgetLink, String\]/, emitted)
    assert_equal 2, emitted.scan("# @param request_options [Basecamp::RequestOptions, nil]").length, "both methods document it"
  end

  # The sibling's request is the id-addressed method's, with the validated URL
  # in place of the path: one call into the shared http_* entry points, so it
  # reaches the default or an app executor exactly as the operation does.
  def test_each_siblings_request_is_its_operations_with_the_url_for_the_path
    [
      operation("GetWidget", "get", kind: "Widget", returns: true),
      operation("PokeWidget", "post", kind: "Widget", body: "PokeWidgetRequestContent"),
      operation("PokeWidget", "put", kind: "Widget", returns: true, body: "PokeWidgetRequestContent"),
      operation("DropWidget", "delete", kind: "Widget")
    ].each do |op|
      emitted = render_service([ op ])
      id_method = emitted[/      def #{op[:method_name]}\(.*?\n      end\n/m]
      sibling = emitted[/      def #{op[:method_name]}_by_link\(.*?\n      end\n/m]
      id_request = id_method.lines[2..-3].join.sub('"/widgets/#{widget_id}.json"', "url")
      sibling_request = sibling.lines[3..-3].join

      assert_match(/\A          http_#{op[:http_method].downcase}\(url, /, sibling_request)
      assert_equal id_request, sibling_request, "#{op[:operation_id]}: sibling request differs from the operation's"
    end
  end

  def test_a_mutation_with_a_body_takes_the_body_members_as_the_id_method_does
    emitted = render_service([ operation("PokeWidget", "post", kind: "Widget", body: "PokeWidgetRequestContent") ])

    assert_match(/def poke_widget\(widget_id:, reason:, at: nil, request_options: nil\)/, emitted)
    sibling = emitted[/      def poke_widget_by_link.*?\n      end\n/m]
    assert_match(/def poke_widget_by_link\(link:, reason:, at: nil, request_options: nil\)/, sibling)
    assert_match(/http_post\(url, body: compact_params\(reason: reason, at: at\), request_options: request_options, operation: "PokeWidget"\)\n          nil/, sibling)
    assert_match(/is_mutation: true/, sibling)
  end

  def test_an_operation_without_a_link_action_gets_no_sibling
    emitted = render_service([ operation("GetWidget", "get", returns: true) ])

    assert_no_match(/_by_link/, emitted)
  end

  def test_a_sibling_name_colliding_with_an_operation_is_refused
    action = operation("GetWidget", "get", kind: "Widget", returns: true)
    clash = operation("GetWidgetByLink", "get", returns: true)

    error = assert_raises(RuntimeError) { render_service([ action, clash ]) }
    assert_match(/GetWidget: link sibling "get_widget_by_link" collides with another method of WidgetsService/, error.message)
    assert_raises(RuntimeError) { render_service([ clash, action ]) }
  end

  def test_two_siblings_with_one_name_are_refused
    first = operation("GetWidget", "get", kind: "Widget", returns: true)
    second = operation("GetGadget", "delete", kind: "Widget").merge(method_name: "get_widget")

    assert_raises(RuntimeError) { render_service([ first, second ]) }
  end

  def test_a_sibling_name_colliding_with_a_hand_written_method_is_refused
    hand_written = { "Widgets" => [ "def get_widget_by_link(link:)\n  nil\nend" ] }

    error = with_hand_written_methods(hand_written) do
      assert_raises(RuntimeError) { render_service([ operation("GetWidget", "get", kind: "Widget", returns: true) ]) }
    end
    assert_match(/collides/, error.message)
  end

  def test_an_action_requiring_a_query_is_refused
    action = operation("GetWidget", "get", kind: "Widget", returns: true, query: [ "page" ], query_required: true)

    error = assert_raises(RuntimeError) { render_service([ action ]) }
    assert_match(/required query parameter/, error.message)
  end

  def test_a_sibling_leaves_out_an_optional_query
    emitted = render_service([ operation("GetWidget", "get", kind: "Widget", returns: true, query: [ "page" ]) ])

    assert_match(/def get_widget\(widget_id:, page: nil, request_options: nil\)/, emitted)
    assert_match(/def get_widget_by_link\(link:, request_options: nil\)/, emitted)
    assert_match(/http_get\(url, operation: "GetWidget"/, emitted)
  end

  def test_a_body_member_named_link_is_refused
    action = operation("PokeWidget", "post", kind: "Widget", body: "LinkBody")

    error = assert_raises(RuntimeError) { render_service([ action ]) }
    assert_match(/shadow the link sibling's link: keyword/, error.message)
  end

  def test_a_body_member_named_url_is_refused
    action = operation("PokeWidget", "post", kind: "Widget", body: "UrlBody")

    error = assert_raises(RuntimeError) { render_service([ action ]) }
    assert_match(/shadow the link sibling's validated url/, error.message)
  end

  def test_an_action_that_walks_pages_is_refused
    action = operation("ListWidgets", "get", kind: "Widget", returns: true, array: true)

    error = assert_raises(RuntimeError) { render_service([ action ]) }
    assert_match(/walks pages/, error.message)
  end

  def test_a_delete_with_a_body_is_refused
    action = operation("PokeWidget", "delete", kind: "Widget", body: "PokeWidgetRequestContent")

    assert_raises(RuntimeError) { render_service([ action ]) }
  end

  def test_the_real_spec_emits_eighteen_siblings_one_per_action
    generator = ServiceGenerator.new(File.expand_path("../../../openapi.json", __dir__))
    services = generator.send(:group_operations)
    actions = services.values.flat_map { |s| s[:operations].select { |op| op[:link_kind] } }
    emitted = services.values.sum { |s| generator.send(:generate_service, s).scan(/def \w+_by_link\(/).length }

    assert_equal 18, actions.length
    assert_equal actions.length, emitted
  end

  private
    def with_hand_written_methods(table)
      original = ServiceGenerator::HAND_WRITTEN_METHODS
      ServiceGenerator.send(:remove_const, :HAND_WRITTEN_METHODS)
      ServiceGenerator.const_set(:HAND_WRITTEN_METHODS, table.freeze)
      yield
    ensure
      ServiceGenerator.send(:remove_const, :HAND_WRITTEN_METHODS)
      ServiceGenerator.const_set(:HAND_WRITTEN_METHODS, original)
    end

    def render_service(operations)
      @generator.send(:generate_service, {
        name: "Widgets", class_name: "WidgetsService", description: "Service for Widgets operations",
        operations: operations
      })
    end

    def operation(operation_id, method, kind: nil, returns: false, body: nil, query: [], query_required: false, array: false)
      parameters = [
        { "name" => "accountId", "in" => "path", "required" => true, "schema" => { "type" => "string" } },
        { "name" => "widgetId", "in" => "path", "required" => true, "schema" => { "type" => "integer" } }
      ] + query.map { |name| { "name" => name, "in" => "query", "required" => query_required, "schema" => { "type" => "integer" } } }
      schema = array ? { "type" => "array", "items" => { "type" => "object" } } : { "type" => "object" }
      response = returns ? { "content" => { "application/json" => { "schema" => schema } } } : {}
      operation = {
        "operationId" => operation_id,
        "description" => "#{operation_id} operation.",
        "parameters" => parameters,
        "responses" => { "200" => response }
      }
      operation["x-basecamp-link-action"] = { "kind" => kind, "pathSuffix" => "widgets/*" } if kind
      if body
        operation["requestBody"] = { "content" => { "application/json" => { "schema" => { "$ref" => "#/components/schemas/#{body}" } } } }
      end

      @generator.send(:parse_operation, "/{accountId}/widgets/{widgetId}.json", method, operation)
    end
end
