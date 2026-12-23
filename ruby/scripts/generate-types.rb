#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates Ruby type classes from OpenAPI schemas.
# Creates classes with JSON serialization support.
#
# Usage: ruby scripts/ruby/generate-types.rb > lib/basecamp/generated/types.rb

require 'json'
require 'set'
require 'time'
require_relative 'wire_formats'

# Schemas to skip (internal/generated response wrappers)
SKIP_PATTERNS = [
  /ResponseContent$/,
  /RequestContent$/,
  /InputPayload$/,
  /ErrorResponseContent$/
].freeze

def header
  <<~HEADER
    # frozen_string_literal: true

    # Auto-generated from OpenAPI spec. Do not edit manually.
    # Generated: #{Time.now.utc.iso8601}

    require "json"
    require "time"
  HEADER
end

def generate_helpers
  <<~HELPERS

    # Type conversion helpers
    module TypeHelpers
      module_function

      def identity(value)
        value
      end

      # A Float reads as its nearest integer, half away from zero (Go's
      # math.Round): the API serves fractional pixel dimensions (538.125 for a
      # PDF page in points, 1012.5 for a scaled image), and to_i would truncate
      # 751.9999999999999 to 751. Anything else keeps to_i's reading.
      def parse_integer(value)
        case value
        when nil then nil
        when Float then value.round
        else value.to_i
        end
      end

      # A PERSON's id: the one field in this model the reference decodes
      # flexibly (x-go-type: types.FlexibleInt64), and the only one that may
      # arrive as a JSON string.
      #
      # Read with Basecamp::Ids.person_from_wire, which is Go's
      # strconv.ParseInt(s, 10, 64) and is already the rule at the other two
      # person-id sites (the pre-decode normalizer in Basecamp::Http and the
      # flexible reader itself). NOT parse_integer, whose to_i answers 0 for
      # "basecamp" without recording the label, 8 for "010", and — since the
      # normalizer now leaves an out-of-range id as a String for the reader to
      # refuse — a bignum for "18446744073709551616x", which is not an id any
      # API can hold. A refused id is nil here, the same nil a malformed value
      # of any other type gets.
      def parse_flexible_person_id(value)
        Basecamp::Ids.person_from_wire(value)
      end

      def parse_float(value)
        return nil if value.nil?
        value.to_f
      end

      def parse_boolean(value)
        return nil if value.nil?
        !!value
      end

      def parse_datetime(value)
        return nil if value.nil?
        return value if value.is_a?(Time)
        Time.parse(value.to_s)
      rescue ArgumentError
        nil
      end

      def parse_type(value, type_name)
        return nil if value.nil?
        return value unless value.is_a?(Hash)

        type_class = Basecamp::Types.const_get(type_name)
        type_class.new(value)
      rescue NameError
        value
      end

      def parse_array(value, type_name)
        return nil if value.nil?
        return value unless value.is_a?(Array)

        type_class = Basecamp::Types.const_get(type_name)
        value.map { |item| item.is_a?(Hash) ? type_class.new(item) : item }
      rescue NameError
        value
      end
    end
  HELPERS
end

# Renders a deprecation +reason+ as one or more Ruby comment lines (#406).
#
# A reason can be sourced from a multi-line OpenAPI description. Interpolating
# one into a single "# @deprecated ..." line would leave every continuation on a
# bare, un-commented source line, which is a syntax error in the generated
# types.rb — Ruby is the only owned generator exposed this way (Python escapes
# the reason, Kotlin/TypeScript emit block comments). Splitting on line
# boundaries and prefixing each line with the comment leader keeps the output
# valid for any reason.
#
# +indent+ is the leading source indentation; +tag_prefix+ is inserted between
# the "# " leader and the YARD tag (the per-attribute site nests its tag under
# an @!attribute directive). Continuation lines are indented two columns past
# the tag so YARD folds them into the same tag's text.
#
# Single-line reasons render byte-identically to the previous single-line
# interpolation, so this is output-neutral for the current spec.
def deprecation_doc_lines(reason, indent:, tag_prefix: '')
  lines = reason.to_s.split(/\r?\n/, -1)
  out = [ "#{indent}# #{tag_prefix}@deprecated #{lines.first}" ]
  continuation = "#{indent}# #{tag_prefix}  "
  lines.drop(1).each do |line|
    out << (line.empty? ? "#{indent}#" : "#{continuation}#{line}")
  end
  out
end

# Whether the main loop emits a class for this component. The alias pass checks
# its targets against exactly this predicate, so an alias can never name a
# class that was not emitted (a *RequestContent target used to produce
# `Alias = CreateCardStepRequestContent`, a NameError the moment types.rb loads).
def emits_class?(name, schema)
  return false if SKIP_PATTERNS.any? { |p| name.match?(p) }

  schema.is_a?(Hash) && schema['type'] == 'object' && !(schema['properties'] || {}).empty?
end

DEPRECATED_ALIAS_KEYS = %w[$ref deprecated description x-deprecated-reason].freeze

# A component that is nothing but a deprecated $ref: a rename kept for
# compatibility, e.g. CardStep -> Subtask. `deprecated` must be the JSON boolean
# true, as in every other generator; 1 or "false" is not an alias.
def deprecated_alias?(schema)
  schema.is_a?(Hash) && schema['deprecated'] == true && schema['$ref'].is_a?(String) &&
    (schema.keys - DEPRECATED_ALIAS_KEYS).empty?
end

# Constants Basecamp::Types already holds besides the generated classes.
RESERVED_TYPE_CONSTANTS = %w[TypeHelpers].freeze

# Every open enum (SPEC.md §10, Open Enums) as [name, schema], sorted by name.
# Each becomes a module of String constants; the values themselves stay
# Strings on every model, so a value BC3 adds later reads and re-encodes as
# sent. Aborts on an enum this generator cannot place: one not marked open
# (every enum the spec emits is), one whose values are not all Strings, two
# values that spell the same constant, or a value whose constant would shadow
# the generated ALL list.
def open_enums(schemas)
  schemas.keys.sort.filter_map do |name|
    schema = schemas[name]
    next unless WireFormats.enum_schema?(schema)

    problem =
      if schema['x-basecamp-open-enum'] != true
        'not marked x-basecamp-open-enum; every enum is open (SPEC.md section 10, Open Enums)'
      elsif schema['type'] != 'string' || !schema['enum'].all?(String)
        'only string enums are supported'
      elsif RESERVED_TYPE_CONSTANTS.include?(name)
        "#{name} collides with an existing constant in Basecamp::Types"
      else
        constants = schema['enum'].map { |v| WireFormats.enum_constant_name(v) }
        dupes = constants.tally.select { |_, n| n > 1 }.keys
        if dupes.any?
          "values spell the same constant: #{dupes.join(', ')}"
        elsif constants.include?(WireFormats::ENUM_ALL_CONSTANT)
          "a value spells the reserved constant #{WireFormats::ENUM_ALL_CONSTANT}"
        end
      end
    abort "Error: enum #{name}: #{problem}" if problem

    [ name, schema ]
  end
end

# The Ruby expression initialize assigns a member from data[prop_name]. An
# open-enum member keeps the raw String (SPEC.md §10, Open Enums), and so does
# an array of them; only object refs become model instances. Instants key off
# the OpenAPI format, never the member name or a Go type spelling.
def member_converter(prop_name, prop_schema, schemas)
  raw = "data[\"#{prop_name}\"]"
  if WireFormats.enum_ref_name(prop_schema, schemas)
    raw
  elsif prop_schema['$ref']
    "parse_type(#{raw}, \"#{prop_schema['$ref'].split('/').last}\")"
  elsif prop_schema['type'] == 'array' && WireFormats.enum_ref_name(prop_schema['items'], schemas)
    raw
  elsif prop_schema['type'] == 'array' && prop_schema.dig('items', '$ref')
    "parse_array(#{raw}, \"#{prop_schema['items']['$ref'].split('/').last}\")"
  elsif prop_schema['x-go-type']&.include?('FlexibleInt64')
    "parse_flexible_person_id(#{raw})"
  elsif prop_schema['type'] == 'integer'
    "parse_integer(#{raw})"
  elsif prop_schema['type'] == 'number'
    "parse_float(#{raw})"
  elsif prop_schema['type'] == 'boolean'
    "parse_boolean(#{raw})"
  elsif WireFormats.wire_format(prop_schema) == :date_time
    "parse_datetime(#{raw})"
  else
    raw
  end
end

# Whether a property is a bearer member: its x-basecamp-sensitive has bearer
# true. Every SDK renders exactly that set as [REDACTED] (SPEC.md section 9
# "Bearer Members Render Redacted").
def redacted_member?(prop_schema)
  sensitive = prop_schema['x-basecamp-sensitive']
  sensitive.is_a?(Hash) && sensitive['bearer'] == true
end

def ruby_attr_name(prop_name)
  prop_name.gsub(/([A-Z])/, '_\1').downcase.gsub(/^_/, '')
end

# The YARD @return line for a member whose Ruby value is not what its JSON type
# alone says: an open-enum String, an instant parsed to Time, or a date kept as
# its wire String. nil for every other member.
def typed_member_doc(prop_schema, schemas, required:)
  nullable = prop_schema['type'].is_a?(Array) && prop_schema['type'].include?('null')
  suffix = nullable || !required ? ', nil' : ''
  if (enum_name = WireFormats.enum_ref_name(prop_schema, schemas))
    "@return [String#{suffix}] one of Basecamp::Types::#{enum_name}::ALL, or a value BC3 added " \
      'since (open enum: kept as sent)'
  else
    case WireFormats.wire_format(prop_schema)
    when :date_time
      "@return [Time#{suffix}] instant (format: date-time, RFC 3339 on the wire)"
    when :date
      "@return [String#{suffix}] calendar date as sent, YYYY-MM-DD (format: date)"
    when :date_or_date_time
      "@return [String#{suffix}] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim"
    end
  end
end

# Every deprecated alias as [alias, target], sorted by alias. Aborts on one this
# generator cannot place, the same cases every SDK generator refuses: a missing
# target, an alias of an alias (rejected, not resolved), a target that is not an
# object model, a target this generator does not emit, and a name collision.
def deprecated_aliases(schemas)
  schemas.keys.sort.filter_map do |name|
    schema = schemas[name]
    next unless deprecated_alias?(schema)

    target = schema['$ref'].split('/').last
    target_schema = schemas[target]
    problem =
      if !schemas.key?(target)
        'target schema does not exist'
      elsif deprecated_alias?(target_schema)
        "target is itself a deprecated alias; point #{name} at the model directly"
      elsif !(target_schema.is_a?(Hash) && target_schema['type'] == 'object' &&
              !(target_schema['properties'] || {}).empty?)
        'target is not an object model'
      elsif !emits_class?(target, target_schema)
        'target class was not emitted (SKIP_PATTERNS excludes it)'
      elsif RESERVED_TYPE_CONSTANTS.include?(name)
        "#{name} collides with an existing constant in Basecamp::Types"
      end
    abort "Error: deprecated alias #{name} -> #{target}: #{problem}" if problem

    [ name, target ]
  end
end

# The server-provided link kinds (SPEC.md section 24) as [kind, path_suffix],
# sorted by kind: every kind a schema member carries (x-basecamp-link) or an
# operation acts on (x-basecamp-link-action). Aborts on what it cannot emit: a
# kind no operation acts on (its link value would have no method to take it),
# a kind whose operations disagree on the path suffix, and a kind that is not
# a Ruby constant name.
def link_kinds(openapi)
  suffixes = Hash.new { |h, k| h[k] = [] }
  openapi.fetch('paths', {}).each_value do |path_item|
    next unless path_item.is_a?(Hash)

    path_item.each do |field, operation|
      action = operation.is_a?(Hash) && !field.start_with?('x-') && operation['x-basecamp-link-action']
      suffixes[action['kind']] << action['pathSuffix'] if action
    end
  end

  members = (openapi.dig('components', 'schemas') || {}).flat_map do |schema_name, schema|
    (schema['properties'] || {}).filter_map do |member, prop|
      kind = prop.is_a?(Hash) && prop.dig('x-basecamp-link', 'kind')
      [ kind, "#{schema_name}.#{member}" ] if kind
    end
  end

  members.each do |kind, site|
    abort "Error: #{site} is a #{kind} link, but no operation acts on #{kind} links (x-basecamp-link-action)" \
      unless suffixes.key?(kind)
  end

  suffixes.keys.sort.map do |kind|
    distinct = suffixes[kind].uniq
    abort "Error: link kind #{kind.inspect} is not a Ruby constant name" unless kind.is_a?(String) && kind.match?(/\A[A-Z][A-Za-z0-9]*\z/)
    abort "Error: #{kind} link operations declare different path suffixes: #{distinct.inspect}" unless distinct.length == 1

    [ kind, distinct.first ]
  end
end

# Basecamp::Links: one LinkValue subclass per link kind, and BY_KIND.
def generate_links(kinds)
  lines = []
  lines << ''
  lines << 'module Basecamp'
  lines << '  # Server-provided link values, one class per link kind (SPEC.md section 24).'
  lines << '  # Generated from the link kinds in openapi.json; see Basecamp::LinkValue.'
  lines << '  module Links'
  kinds.each do |kind, suffix|
    lines << "    # #{kind} link: its path ends with #{suffix}."
    lines << "    class #{kind}Link < Basecamp::LinkValue"
    lines << "      KIND = #{kind.dump}"
    lines << "      PATH_SUFFIX = #{suffix.dump}"
    lines << '    end'
    lines << ''
  end
  lines << '    # Every link class, keyed by kind.'
  lines << '    BY_KIND = {'
  kinds.each { |kind, _| lines << "      #{kind.dump} => #{kind}Link," }
  lines << '    }.freeze'
  lines << '  end'
  lines << 'end'
  lines.join("\n")
end

# Main execution
if __FILE__ == $PROGRAM_NAME
  openapi_path = ARGV[0] || File.expand_path('../../openapi.json', __dir__)

  unless File.exist?(openapi_path)
    warn "Error: OpenAPI file not found: #{openapi_path}"
    exit 1
  end

  # UTF-8 regardless of process locale — see generate-metadata.rb
  openapi = WireFormats.collapse_open_enums(JSON.parse(File.read(openapi_path, encoding: 'UTF-8')))
  schemas = openapi['components']['schemas'] || {}
  sorted = schemas.keys.sort
  # Validated before the first line is printed, so a refusal leaves no partial
  # types.rb on stdout.
  aliases = deprecated_aliases(schemas)
  enums = open_enums(schemas)
  links = link_kinds(openapi)

  puts header
  puts generate_helpers
  puts ''
  puts 'module Basecamp'
  puts '  module Types'
  puts '    include TypeHelpers'

  # Open enums first: plain constant modules, referenced by the models' docs.
  enums.each do |name, schema|
    puts ''
    puts "    # #{name}: open enum (SPEC.md §10, Open Enums). Values are plain Strings;"
    puts '    # a model keeps one BC3 added after this SDK was built exactly as sent.'
    puts "    module #{name}"
    schema['enum'].each do |value|
      puts "      #{WireFormats.enum_constant_name(value)} = #{value.dump}"
    end
    puts ''
    puts '      # Every value this SDK knows, in spec order.'
    puts "      #{WireFormats::ENUM_ALL_CONSTANT} = ["
    schema['enum'].each do |value|
      puts "        #{WireFormats.enum_constant_name(value)},"
    end
    puts '      ].freeze'
    puts '    end'
  end

  sorted.each do |name|
    schema = schemas[name]
    next unless emits_class?(name, schema)

    properties = schema['properties']

    required_fields = schema['required'] || []
    required_set = required_fields.to_set

    required_props = properties.keys.select { |k| required_set.include?(k) }.sort
    optional_props = properties.keys.reject { |k| required_set.include?(k) }.sort
    ordered_props = required_props + optional_props

    puts ''
    puts "    # #{name}"
    # Documentation-only deprecation (see #406): YARD marks a whole class/method,
    # not individual params, so a class-level @deprecated tag documents a wholly
    # deprecated type.
    if schema['deprecated']
      puts deprecation_doc_lines(schema['x-deprecated-reason'] || 'deprecated', indent: '    ')
    end
    puts "    class #{name}"
    puts '      include TypeHelpers'

    attr_names = ordered_props.map { |k| ruby_attr_name(k) }
    # Add system_label for schemas with flexible integer fields
    has_flexible = ordered_props.any? { |k| properties[k]['x-go-type']&.include?('FlexibleInt64') }
    attr_names << 'system_label' if has_flexible

    # Per-attribute docs: a wire format or open enum, and deprecation. The
    # accessors are declared in one grouped attr_accessor, so a bare comment
    # would wrongly document every attribute; a YARD @!attribute directive
    # scopes the tags to just this one.
    ordered_props.each do |k|
      ps = properties[k]
      typed_doc = typed_member_doc(ps, schemas, required: required_set.include?(k))
      next unless typed_doc || ps['deprecated']

      puts "      # @!attribute [rw] #{ruby_attr_name(k)}"
      puts "      #   #{typed_doc}" if typed_doc
      if ps['deprecated']
        puts deprecation_doc_lines(ps['x-deprecated-reason'] || 'deprecated', indent: '      ', tag_prefix: '  ')
      end
    end

    puts "      attr_accessor #{attr_names.map { |n| ":#{n}" }.join(", ")}"

    unless required_props.empty?
      required_symbols = required_props.map { |k| ruby_attr_name(k) }
      puts ''
      puts '      # @return [Array<Symbol>]'
      puts '      def self.required_fields'
      puts "        %i[#{required_symbols.join(' ')}].freeze"
      puts '      end'
    end

    puts ''

    puts '      def initialize(data = {})'
    ordered_props.each do |prop_name|
      prop_schema = properties[prop_name]
      attr_name = ruby_attr_name(prop_name)

      converter = member_converter(prop_name, prop_schema, schemas)

      puts "        @#{attr_name} = #{converter}"
      # Add system_label after flexible integer id fields
      if prop_schema['x-go-type']&.include?('FlexibleInt64')
        puts '        @system_label = data["system_label"]'
      end
    end
    puts '      end'
    puts ''

    puts '      def to_h'
    puts '        {'
    ordered_props.each do |prop_name|
      attr_name = ruby_attr_name(prop_name)
      puts "          \"#{prop_name}\" => @#{attr_name},"
    end
    # A required-and-nullable field (OpenAPI 3.1 `type: [..., "null"]`) carries an
    # explicit null that must survive to_h; plain .compact would drop it. Keep
    # nil for exactly those keys — required-but-non-nullable fields still get
    # dropped when nil, like any other nil. Everything else keeps .compact.
    required_nullable = required_fields.select do |k|
      t = properties[k] && properties[k]['type']
      t.is_a?(Array) && t.include?('null')
    end
    if required_nullable.any?
      keep_list = required_nullable.map { |k| "\"#{k}\"" }.join(', ')
      puts "        }.reject { |k, v| v.nil? && ![#{keep_list}].include?(k) }"
    else
      puts '        }.compact'
    end
    puts '      end'
    puts ''

    puts '      def to_json(*args)'
    puts '        to_h.to_json(*args)'
    puts '      end'

    # SPEC.md §9 "Bearer Members Render Redacted": inspect (and so pp, and
    # irb) shows each redacted member as [REDACTED]; a nil or empty one shows as
    # itself, as Rust's SensitiveString does. to_h and to_json keep the value.
    redacted = ordered_props.select { |k| redacted_member?(properties[k]) }
    unless redacted.empty?
      puts ''
      puts '      # Every redacted member as [REDACTED] (SPEC.md section 9).'
      parts = attr_names.map do |n|
        prop = ordered_props.find { |k| ruby_attr_name(k) == n }
        if prop && redacted.include?(prop)
          "#{n}=" + '#{@' + n + '.nil? || @' + n + '.to_s.empty? ? @' + n + '.inspect : "[REDACTED]"}'
        else
          "#{n}=" + '#{@' + n + '.inspect}'
        end
      end
      puts '      def inspect'
      puts '        "#<#{self.class.name} ' + parts.join(', ') + '>"'
      puts '      end'
    end

    puts '    end'
  end

  # Deprecated former names (see deprecated_aliases), emitted after every class
  # because the alias must reference an already-defined constant. The alias
  # also keeps Basecamp::Types.const_get("CardStep") resolving.
  aliases.each do |name, target|
    schema = schemas[name]
    puts ''
    puts "    # #{name}"
    puts deprecation_doc_lines(schema['x-deprecated-reason'] || 'deprecated', indent: '    ')
    puts "    #{name} = #{target}"
  end

  puts '  end'
  puts 'end'
  puts generate_links(links)
end
