# frozen_string_literal: true

# How the Ruby generators read a member's wire form from the OpenAPI document
# (SPEC.md §10, Date/Time Fields and Open Enums), extracted so the generator and
# its tests share one definition.
#
# The document says which strings are dates, and nothing else does: a member is
# an instant because it carries `format: date-time`, never because its name ends
# in `_at` or because the Go generator spells it `time.Time`.
module WireFormats
  module_function

  # The constant each open-enum module holds its known values in.
  ENUM_ALL_CONSTANT = 'ALL'

  # :date_time, :date, :date_or_date_time, or nil.
  #
  # The schedule-entry bounds carry no `format` and
  # `x-basecamp-date-or-date-time: true` instead: a bare date for an all-day
  # entry, an instant otherwise. They stay the verbatim String.
  def wire_format(prop_schema)
    return nil unless prop_schema.is_a?(Hash)
    return :date_or_date_time if prop_schema['x-basecamp-date-or-date-time'] == true

    case prop_schema['format']
    when 'date-time' then :date_time
    when 'date' then :date
    end
  end

  def enum_schema?(schema)
    schema.is_a?(Hash) && schema['enum'].is_a?(Array)
  end

  # The enum component a member `$ref`s, or nil when it refs anything else.
  def enum_ref_name(prop_schema, schemas)
    ref = prop_schema.is_a?(Hash) && prop_schema['$ref']
    return nil unless ref.is_a?(String) && ref.start_with?('#/components/schemas/')

    name = ref.split('/').last
    enum_schema?(schemas[name]) ? name : nil
  end

  # The constant a value is spelled as: words split at any run of
  # non-alphanumerics (`::`, `_`) and at camel-case boundaries, upcased and
  # joined with `_`. "Chat::Lines::RichText" -> CHAT_LINES_RICH_TEXT,
  # "company_hq" -> COMPANY_HQ. The generator refuses an enum where two values
  # spell the same constant.
  def enum_constant_name(value)
    words = value.to_s
                 .gsub(/([a-z\d])([A-Z])/, '\1 \2')
                 .gsub(/([A-Z]+)([A-Z][a-z])/, '\1 \2')
                 .split(/[^A-Za-z0-9]+/)
                 .reject(&:empty?)
    name = words.join('_').upcase
    name.match?(/\A[A-Z]/) ? name : "V_#{name}"
  end
end
