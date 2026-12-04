# frozen_string_literal: true

# The page sibling the services generator emits next to every link-paginated
# walk (SPEC section 8, "Single-Page Reads"), and its refusal of a sibling name
# that would collide with another method on the same service. Asserted against
# the emitted source, so the test fails if the emission changes shape rather
# than re-implementing the generator's predicates.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesPageSiblingTest < Minitest::Test
  def setup
    @generator = ServiceGenerator.allocate
  end

  def test_a_link_walk_gets_a_page_sibling_without_max_items
    emitted = render_service([ operation("ListWidgets", query: [ "status" ]) ])

    assert_match(/def list_widgets\(status: nil, max_items: nil, request_options: nil\)/, emitted)
    assert_match(/def list_widgets_page\(status: nil, continuation: nil, request_options: nil\)/, emitted)
    sibling = emitted[/def list_widgets_page.*?\n      end\n/m]
    assert_match(/with_operation\(service: "widgets", operation: "list_widgets", is_mutation: false\)/, sibling,
      "hooks name the walking operation")
    assert_match(/read_page\("\/widgets\.json", params: params, operation: "ListWidgets", continuation: continuation, request_options: request_options\)/, sibling)
    assert_no_match(/max_items/, sibling)
    sibling_doc = emitted[/((?:      #.*\n)+)      def list_widgets_page/, 1]
    assert_match(/A non-empty continuation wins: this call's filters and page are ignored/, sibling_doc)
    assert_match(/A nil or empty one reads the first page/, sibling_doc)
  end

  def test_a_wrapped_walk_gets_a_wrapped_page_sibling
    emitted = render_service([ operation("GetWidgetProgress", key: "events", path_param: "widgetId") ])

    sibling = emitted[/def get_widget_progress_page.*?\n      end\n/m]
    assert sibling, "expected a get_widget_progress_page sibling in:\n#{emitted}"
    assert_match(/def get_widget_progress_page\(widget_id:, continuation: nil, request_options: nil\)/, sibling)
    assert_match(/read_page_wrapped\("\/widgets\/\#\{widget_id\}\.json", key: "events", operation: "GetWidgetProgress", continuation: continuation, request_options: request_options\)/, sibling)
  end

  def test_a_cursor_operation_gets_no_page_sibling
    emitted = render_service([ operation("PollWidgets", style: "cursor", key: "events") ])

    assert_no_match(/_page\(/, emitted)
  end

  # An object response without the pagination trait: a real single-request
  # read, not a bare array the walking path would still take.
  def test_an_unpaginated_operation_gets_no_page_sibling
    emitted = render_service([ operation("GetWidget", style: nil, key: "widget") ])

    assert_match(/def get_widget\(request_options: nil\)/, emitted)
    assert_no_match(/paginate|read_page|_page\(/, emitted)
  end

  def test_a_sibling_name_colliding_with_an_operation_is_refused
    walk = operation("ListWidgets")
    clash = operation("ListWidgetsPage", style: nil).merge(method_name: "list_widgets_page")

    error = assert_raises(RuntimeError) { render_service([ walk, clash ]) }
    assert_match(/ListWidgets: page sibling "list_widgets_page" collides/, error.message)

    # Order does not matter: the clash is found before anything is emitted.
    assert_raises(RuntimeError) { render_service([ clash, walk ]) }
  end

  def test_a_sibling_name_colliding_with_a_hand_written_method_is_refused
    hand_written = { "Widgets" => [ "        def list_widgets_page(id:)\n          nil\n        end" ] }

    error = with_hand_written_methods(hand_written) do
      assert_raises(RuntimeError) { render_service([ operation("ListWidgets") ]) }
    end
    assert_match(/ListWidgets: page sibling "list_widgets_page" collides with another method on WidgetsService/, error.message)

    # The same service with no hand-written methods emits the sibling.
    emitted = with_hand_written_methods({}) { render_service([ operation("ListWidgets") ]) }
    assert_match(/def list_widgets_page\(/, emitted)
  end

  def test_two_walks_whose_siblings_collide_are_refused
    first = operation("ListWidgets")
    second = operation("ListGadgets").merge(method_name: "list_widgets")

    assert_raises(RuntimeError) { render_service([ first, second ]) }
  end

  private
    # Swaps the generator's hand-written method table for the block, restoring
    # it after, so a test can stand up a hand-written method on its service.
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

    def operation(operation_id, style: "link", key: nil, query: [], path_param: nil)
      parameters = query.map { |name| { "name" => name, "in" => "query", "schema" => { "type" => "string" } } }
      path = "/{accountId}/widgets.json"
      if path_param
        parameters << { "name" => path_param, "in" => "path", "required" => true, "schema" => { "type" => "integer" } }
        path = "/{accountId}/widgets/{#{path_param}}.json"
      end

      operation = {
        "operationId" => operation_id,
        "description" => "#{operation_id} operation.",
        "parameters" => parameters,
        "responses" => { "200" => { "content" => { "application/json" => { "schema" => { "type" => key ? "object" : "array" } } } } }
      }
      if style
        operation["x-basecamp-pagination"] = { "style" => style }
        operation["x-basecamp-pagination"]["key"] = key if key
      end

      @generator.send(:parse_operation, path, "get", operation)
    end
end
