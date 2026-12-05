# frozen_string_literal: true

# The Basecamp::Links classes generate-types.rb emits (SPEC.md section 24), and
# the kinds it refuses to emit.

require "test_helper"
require_relative "../../scripts/generate-types"

class GenerateTypesLinksTest < Minitest::Test
  def spec(actions:, members: {})
    paths = actions.each_with_index.to_h do |(kind, suffix), index|
      [ "/{accountId}/w#{index}", { "post" => { "operationId" => "W#{index}", "x-basecamp-link-action" => { "kind" => kind, "pathSuffix" => suffix } } } ]
    end
    properties = members.transform_values { |kind| { "type" => "string", "x-basecamp-link" => { "kind" => kind } } }
    { "paths" => paths, "components" => { "schemas" => { "Widget" => { "type" => "object", "properties" => properties } } } }
  end

  def refusal
    _out, err = capture_subprocess_io do
      assert_raises(SystemExit) { yield }
    end
    err
  end

  def test_kinds_come_from_actions_sorted_with_their_suffix
    kinds = link_kinds(spec(actions: [ [ "Zed", "z/*" ], [ "Alpha", "a" ], [ "Zed", "z/*" ] ], members: { "a_url" => "Alpha" }))

    assert_equal [ [ "Alpha", "a" ], [ "Zed", "z/*" ] ], kinds
  end

  def test_a_member_kind_no_operation_acts_on_is_refused
    assert_match(/Widget\.orphan_url is a Orphan link, but no operation acts on Orphan links/,
      refusal { link_kinds(spec(actions: [ [ "Alpha", "a" ] ], members: { "orphan_url" => "Orphan" })) })
  end

  def test_one_kind_with_two_suffixes_is_refused
    assert_match(/different path suffixes/, refusal { link_kinds(spec(actions: [ [ "Alpha", "a" ], [ "Alpha", "b" ] ])) })
  end

  def test_a_kind_that_is_not_a_constant_name_is_refused
    assert_match(/not a Ruby constant name/, refusal { link_kinds(spec(actions: [ [ "alpha", "a" ] ])) })
  end

  def test_the_emitted_module_parses_and_defines_each_class
    source = generate_links([ [ "Alpha", "a/*" ], [ "Beta", "b" ] ])
    sandbox = Module.new
    sandbox.module_eval(source.sub("module Basecamp", "module SandboxBasecamp").gsub("Basecamp::LinkValue", "::Basecamp::LinkValue"))
    links = sandbox.const_get(:SandboxBasecamp)::Links

    assert_equal %w[Alpha Beta], links::BY_KIND.keys
    assert_equal "a/*", links::AlphaLink.path_suffix
    assert_equal "Beta", links::BetaLink.new("https://x/1/b").kind
  end

  def test_the_committed_types_match_the_spec
    openapi = JSON.parse(File.read(File.expand_path("../../../openapi.json", __dir__), encoding: "UTF-8"))
    kinds = link_kinds(openapi)

    assert_equal kinds.map(&:first), Basecamp::Links::BY_KIND.keys
    kinds.each { |kind, suffix| assert_equal suffix, Basecamp::Links::BY_KIND.fetch(kind).path_suffix }
  end
end
