# frozen_string_literal: true

require "test_helper"
require "time"
require_relative "../../scripts/wire_formats"

# Typed values in the generated models (SPEC.md §10, Date/Time Fields and Open
# Enums). Every expectation below is derived from openapi.json, never from the
# generated constants themselves, so a generator that dropped a value, spelled
# two values as one constant, or typed a date by its member name fails here.
class GeneratedTypedValuesTest < Minitest::Test
  # Through the generators' collapse: openapi.json writes each open enum as
  # anyOf [known values, string].
  OPENAPI = WireFormats.collapse_open_enums(
    JSON.parse(File.read(File.expand_path("../../../openapi.json", __dir__), encoding: "UTF-8"))
  )
  SCHEMAS = OPENAPI.dig("components", "schemas")
  ENUMS = SCHEMAS.select { |_, s| s["enum"].is_a?(Array) }
  TYPES_RB = File.read(File.expand_path("../../lib/basecamp/generated/types.rb", __dir__), encoding: "UTF-8")

  # The model classes the generator emits (it skips the wire wrappers).
  MODELS = SCHEMAS.select do |name, s|
    s["type"] == "object" && s["properties"].is_a?(Hash) && !s["properties"].empty? &&
      !name.match?(/(ResponseContent|RequestContent|InputPayload)$/)
  end

  def test_the_spec_declares_the_fourteen_open_enums
    assert_equal %w[AdmissionsPolicy DevicePlatform EmbedStatus FilingStatus FirstWeekDay GoogleDocumentType
                    NotificationSettingsState ProjectConstructionStatus ProjectPurpose ProjectStatus RecordingStatus
                    RecordingType RecurrenceFrequency TemplateAnchorKind],
                 ENUMS.keys.sort
    assert_equal 65, ENUMS["RecordingType"]["enum"].length
  end

  # Every value of every enum, the 65 recording types included: one distinct
  # String constant per spec value, and ALL lists exactly the spec's values in
  # the spec's order.
  def test_every_enum_value_has_one_distinct_constant
    ENUMS.each do |name, schema|
      mod = Basecamp::Types.const_get(name)
      values = schema["enum"]
      named = (mod.constants - [ :ALL ]).to_h { |c| [ c, mod.const_get(c) ] }

      assert_equal values.length, named.length, "#{name}: one constant per value"
      assert_equal values.sort, named.values.sort, "#{name}: constants spell exactly the spec values"
      assert_equal values, mod::ALL, "#{name}::ALL"
      assert_predicate mod::ALL, :frozen?
      named.each do |const, value|
        assert_instance_of String, value
        assert_same value, mod.const_get(const), "#{name}::#{const} resolves to its value"
      end
    end
  end

  def test_awkward_values_spell_readable_constants
    types = Basecamp::Types

    assert_equal "Kanban::Card", types::RecordingType::KANBAN_CARD
    assert_equal "Chat::Lines::Text", types::RecordingType::CHAT_LINES_TEXT
    assert_equal "Chat::Lines::RichText", types::RecordingType::CHAT_LINES_RICH_TEXT
    assert_equal "Client::Approval::Response", types::RecordingType::CLIENT_APPROVAL_RESPONSE
    assert_equal "Schedule::Entry::Occurrence", types::RecordingType::SCHEDULE_ENTRY_OCCURRENCE
    assert_equal "company_hq", types::ProjectPurpose::COMPANY_HQ
    assert_equal "not_found", types::EmbedStatus::NOT_FOUND
    assert_equal "Sunday", types::FirstWeekDay::SUNDAY
  end

  # The committed generator output called parse_type(data["status"],
  # "RecordingStatus") for every enum member. It happened to return the String
  # (parse_type passes a non-Hash through), so a runtime check alone would have
  # passed against it; the generated source is what pins the fix.
  def test_no_enum_member_is_parsed_as_a_model
    ENUMS.each_key do |name|
      assert_no_match(/parse_(type|array)\(data\["[^"]+"\], "#{name}"\)/, TYPES_RB, name)
    end
  end

  def test_unknown_enum_value_decodes_and_reencodes_as_sent
    project = Basecamp::Types::Project.new("id" => 1, "status" => "incinerated", "purpose" => "guide")

    assert_equal "incinerated", project.status
    assert_equal "incinerated", project.to_h["status"]
    assert_equal "incinerated", JSON.parse(project.to_json)["status"]
    assert_equal Basecamp::Types::ProjectPurpose::GUIDE, project.purpose

    recording = Basecamp::Types::Recording.new(
      "id" => 2, "type" => "Kanban::Future", "status" => "copying",
      "parent" => { "id" => 3, "type" => "Chat::Lines::Text" }
    )
    round_tripped = JSON.parse(recording.to_json)

    assert_equal "Kanban::Future", recording.type
    assert_equal "Kanban::Future", round_tripped["type"]
    assert_equal Basecamp::Types::RecordingStatus::COPYING, recording.status
    assert_equal Basecamp::Types::RecordingType::CHAT_LINES_TEXT, recording.parent.type
    assert_equal "Chat::Lines::Text", round_tripped["parent"]["type"]
  end

  # The line a campfire reply quotes carries the recording's own status and
  # type (bc3 app/views/api/chats/lines/_original.json.jbuilder), open like
  # theirs.
  def test_campfire_line_original_keeps_an_unknown_status_and_type
    known = Basecamp::Types::CampfireLine.new(load_fixture("campfires/reply_line_get.json")).original
    unknown_data = load_fixture("campfires/reply_line_unknown_original.json")
    unknown = Basecamp::Types::CampfireLine.new(unknown_data).original

    assert_equal Basecamp::Types::RecordingStatus::ACTIVE, known.status
    assert_equal Basecamp::Types::RecordingType::CHAT_LINES_TEXT, known.type
    assert_equal "frozen", unknown.status
    assert_equal "Chat::Lines::Poll", unknown.type
    assert_not_includes Basecamp::Types::RecordingStatus::ALL, unknown.status
    assert_not_includes Basecamp::Types::RecordingType::ALL, unknown.type
    assert_equal unknown_data["original"].slice("status", "type"), JSON.parse(unknown.to_json).slice("status", "type")
  end

  def test_unknown_recurrence_frequency_is_kept_as_sent
    entry = Basecamp::Types::ScheduleEntry.new(
      "id" => 4101,
      "recurrence_schedule" => {
        "frequency" => "every_fortnight", "days" => nil, "hour" => 9, "minute" => 30, "start_date" => "2026-01-05"
      }
    )

    assert_equal "every_fortnight", entry.recurrence_schedule.frequency
    assert_not_includes Basecamp::Types::RecurrenceFrequency::ALL, entry.recurrence_schedule.frequency
    assert_equal "every_fortnight", JSON.parse(entry.to_json)["recurrence_schedule"]["frequency"]
  end

  def test_every_known_value_decodes_as_itself
    ENUMS.each do |name, schema|
      mod = Basecamp::Types.const_get(name)
      schema["enum"].each do |value|
        assert_includes mod::ALL, value, "#{name}: #{value} is known"
      end
    end
    Basecamp::Types::RecordingType::ALL.each do |value|
      recording = Basecamp::Types::Recording.new("type" => value)

      assert_equal value, recording.type
      assert_equal value, JSON.parse(recording.to_json)["type"]
    end
  end

  # Every member the spec marks format: date-time, in every generated model,
  # parses to Time; every format: date and every date-or-instant member keeps
  # its String. Driven by the spec, so a member typed by its name instead of its
  # format fails.
  def test_every_member_is_typed_by_its_format
    counts = Hash.new(0)
    MODELS.each do |name, schema|
      klass = Basecamp::Types.const_get(name)
      schema["properties"].each do |prop, ps|
        attr = prop.gsub(/([A-Z])/, '_\1').downcase.delete_prefix("_")
        if ps["x-basecamp-date-or-date-time"]
          %w[2016-06-01 2016-06-01T09:00:00.000-05:00].each do |wire|
            assert_equal wire, klass.new(prop => wire).public_send(attr), "#{name}.#{prop}"
          end
          counts[:date_or_date_time] += 1
        elsif ps["format"] == "date-time"
          assert_equal Time.utc(2022, 11, 22, 17, 56, 27),
                       klass.new(prop => "2022-11-22T17:56:27Z").public_send(attr), "#{name}.#{prop}"
          counts[:date_time] += 1
        elsif ps["format"] == "date"
          value = klass.new(prop => "2024-02-29").public_send(attr)

          assert_equal "2024-02-29", value, "#{name}.#{prop}"
          assert_equal "2024-02-29", klass.new(prop => "2024-02-29").to_h[prop], "#{name}.#{prop} re-encodes"
          counts[:date] += 1
        end
      end
    end

    assert_operator counts[:date_time], :>=, 100
    assert_operator counts[:date], :>=, 30
    assert_operator counts[:date_or_date_time], :>=, 6
  end

  def test_instants_decode_with_and_without_fraction_and_with_any_offset
    {
      "2022-10-28T08:23:58.169Z" => [ Time.utc(2022, 10, 28, 8, 23, 58.169r), 0 ],
      "2022-10-28T08:23:58.169+05:30" => [ Time.utc(2022, 10, 28, 2, 53, 58.169r), 19_800 ],
      "2022-11-22T17:56:27Z" => [ Time.utc(2022, 11, 22, 17, 56, 27), 0 ],
      "2022-11-22T17:56:27-08:00" => [ Time.utc(2022, 11, 23, 1, 56, 27), -28_800 ]
    }.each do |wire, (instant, offset)|
      decoded = Basecamp::Types::Project.new("created_at" => wire).created_at

      assert_instance_of Time, decoded
      assert_equal instant, decoded, wire
      assert_equal instant.subsec, decoded.subsec, "#{wire}: fraction kept"
      assert_equal offset, decoded.utc_offset, "#{wire}: offset kept"
    end
  end

  # A date is a calendar day: it never becomes a midnight instant that a time
  # zone could move to another day.
  def test_dates_stay_the_calendar_day_as_sent
    original_tz = ENV.fetch("TZ", nil)
    %w[Pacific/Kiritimati America/Adak UTC].each do |tz|
      ENV["TZ"] = tz
      project = Basecamp::Types::Project.new("start_date" => "2024-02-29", "end_date" => "2024-12-31")

      assert_equal "2024-02-29", project.start_date
      assert_equal "2024-12-31", JSON.parse(project.to_json)["end_date"]
    end
  ensure
    ENV["TZ"] = original_tz
  end

  def test_schedule_entry_bounds_stay_verbatim
    all_day = Basecamp::Types::ScheduleEntry.new("starts_at" => "2016-06-01", "ends_at" => "2016-06-02")
    timed = Basecamp::Types::ScheduleEntry.new("starts_at" => "2016-06-01T09:00:00.000-05:00")

    assert_equal "2016-06-01", all_day.starts_at
    assert_equal "2016-06-02", all_day.to_h["ends_at"]
    assert_equal "2016-06-01T09:00:00.000-05:00", timed.starts_at
  end
end
