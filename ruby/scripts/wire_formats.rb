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

  OPEN_ENUM = 'x-basecamp-open-enum'

  # The document with every component open enum read back as one enum
  # (SPEC.md §10, Open Enums). openapi.json writes an open enum as
  # `anyOf: [{type, enum}, {type}]` beside `x-basecamp-open-enum: true`, the
  # form generators outside this repo decode a new value with; every generator
  # here reads it through this collapse, so its output does not depend on which
  # form the document uses. The contract each language's collapse meets is
  # openapi-consumers/open-enum-collapse.json. Raises ArgumentError on a
  # malformed wrapper; the input is not modified.
  def collapse_open_enums(doc)
    schemas = doc.dig('components', 'schemas')
    return doc unless schemas.is_a?(Hash)

    collapsed = schemas.to_h { |name, schema| [ name, collapse_open_enum(name, schema) ] }
    doc.merge('components' => doc['components'].merge('schemas' => collapsed))
  end

  def collapse_open_enum(name, schema)
    return schema unless schema.is_a?(Hash)

    if schema[OPEN_ENUM] != true
      raise ArgumentError, "#{name}: anyOf [enum, string] without #{OPEN_ENUM}: true" if open_enum_wrapper?(schema['anyOf'])

      return schema
    end
    return schema unless schema.key?('anyOf')

    if schema.key?('enum') || schema.key?('type') || !open_enum_wrapper?(schema['anyOf'])
      raise ArgumentError, "#{name}: #{OPEN_ENUM} wrapper must be exactly anyOf [{type, enum}, {type}] " \
                           'of one type, with no type or enum beside it'
    end

    known = schema['anyOf'].first
    { 'type' => known['type'] }
      .merge(schema.reject { |k, _| %w[anyOf].include?(k) || k == OPEN_ENUM })
      .merge('enum' => known['enum'], OPEN_ENUM => true)
  end

  def open_enum_wrapper?(any_of)
    return false unless any_of.is_a?(Array) && any_of.size == 2

    known, open = any_of
    known.is_a?(Hash) && known.keys.sort == %w[enum type] && known['type'].is_a?(String) &&
      known['enum'].is_a?(Array) && !known['enum'].empty? &&
      open.is_a?(Hash) && open.keys == [ 'type' ] && open['type'] == known['type']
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
