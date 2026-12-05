# frozen_string_literal: true

# The Ruby types generator reads a member's wire form from its OpenAPI format,
# never from its name or a Go type spelling (SPEC.md §10, Date/Time Fields).
# The generated-types tests assert the current output; these pin the predicates
# against inputs the checked-in spec does not happen to contain.

require "test_helper"

require_relative "../../scripts/wire_formats"

class WireFormatsTest < Minitest::Test
  def test_format_decides_the_wire_form
    assert_equal :date_time, WireFormats.wire_format("type" => "string", "format" => "date-time")
    assert_equal :date_time, WireFormats.wire_format("type" => %w[string null], "format" => "date-time")
    assert_equal :date, WireFormats.wire_format("type" => "string", "format" => "date")
    assert_equal :date_or_date_time,
                 WireFormats.wire_format("type" => "string", "x-basecamp-date-or-date-time" => true)
  end

  # The suffix and Go-spelling rules this replaced: neither makes a member a
  # date without a format.
  def test_names_and_go_spellings_do_not_make_a_date
    assert_nil WireFormats.wire_format("type" => "string")
    assert_nil WireFormats.wire_format("type" => "string", "x-go-type" => "time.Time")
    assert_nil WireFormats.wire_format("type" => "string", "x-go-type" => "*time.Time")
    assert_nil WireFormats.wire_format("type" => "string", "x-go-type" => "types.FlexibleTime")
    assert_nil WireFormats.wire_format(nil)
  end

  def test_enum_ref_name_resolves_only_enum_components
    schemas = {
      "RecordingStatus" => { "type" => "string", "enum" => %w[active] },
      "Person" => { "type" => "object", "properties" => { "id" => {} } }
    }

    assert_equal "RecordingStatus", WireFormats.enum_ref_name({ "$ref" => "#/components/schemas/RecordingStatus" }, schemas)
    assert_nil WireFormats.enum_ref_name({ "$ref" => "#/components/schemas/Person" }, schemas)
    assert_nil WireFormats.enum_ref_name({ "type" => "string" }, schemas)
  end

  def test_enum_constant_names
    {
      "active" => "ACTIVE",
      "company_hq" => "COMPANY_HQ",
      "Kanban::Card" => "KANBAN_CARD",
      "Chat::Lines::RichText" => "CHAT_LINES_RICH_TEXT",
      "AutolinkedImage" => "AUTOLINKED_IMAGE",
      "Sunday" => "SUNDAY",
      "2fa" => "V_2FA"
    }.each do |value, constant|
      assert_equal constant, WireFormats.enum_constant_name(value), value
    end
  end

  # The shared contract every language's open-enum collapse meets (SPEC.md §10).
  COLLAPSE_CONTRACT = JSON.parse(
    File.read(File.expand_path("../../../openapi-consumers/open-enum-collapse.json", __dir__), encoding: "UTF-8")
  )

  def test_collapse_reads_the_anyof_wrapper_back_as_one_enum_key_order_included
    out = WireFormats.collapse_open_enums(COLLAPSE_CONTRACT["wrapped"])
    assert_equal JSON.generate(COLLAPSE_CONTRACT["collapsed"]), JSON.generate(out)
  end

  def test_collapse_leaves_the_collapsed_form_as_it_is
    out = WireFormats.collapse_open_enums(COLLAPSE_CONTRACT["collapsed"])
    assert_equal JSON.generate(COLLAPSE_CONTRACT["collapsed"]), JSON.generate(out)
  end

  def test_collapse_refuses_a_malformed_wrapper
    COLLAPSE_CONTRACT["refused"].each do |entry|
      error = assert_raises(ArgumentError, entry["why"]) { WireFormats.collapse_open_enum("Bad", entry["schema"]) }
      assert_match(/Bad/, error.message)
    end
  end
end
