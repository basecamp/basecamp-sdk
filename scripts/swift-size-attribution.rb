#!/usr/bin/env ruby
# frozen_string_literal: true

# swift-size-attribution.rb LINK_MAP
#
# Where the one-operation app's bytes come from, read from the linker's map
# (check-swift-size-budget writes one): bytes per object file, which under
# whole-module optimization is bytes per Swift module, then bytes per kind of
# symbol across the binary. Diagnostic output only: the verdict is
# swift-size-verdict.rb's. Kinds need swift-demangle (Xcode); without it the
# per-module table still prints.

map = ARGV.fetch(0)
objects = {}
symbols = []
section = nil
File.foreach(map, encoding: "UTF-8", invalid: :replace) do |line|
  case line
  when /^# Object files:/ then section = :objects
  when /^# Sections:/ then section = :sections
  when /^# Symbols:/ then section = :symbols
  when /^# Dead Stripped Symbols:/ then section = :dead
  when /^#/ then next
  else
    case section
    when :objects
      objects[$1] = File.basename($2.strip) if line =~ /^\[\s*(\d+)\]\s+(.*)$/
    when :symbols
      symbols << [Integer($1, 16), $2, $3.strip] if line =~ /^0x\h+\s+0x(\h+)\s+\[\s*(\d+)\]\s+(.*)$/
    end
  end
end

def table(title, totals, limit)
  puts title
  totals.sort_by { |_, bytes| -bytes }.first(limit).each { |name, bytes| puts format("  %9d  %s", bytes, name) }
end

per_object = Hash.new(0)
symbols.each { |size, object, _| per_object[objects.fetch(object, "?")] += size }
table("Bytes per object file (a module, under whole-module optimization):", per_object, 25)

demangled = IO.popen(["xcrun", "swift-demangle"], "r+") do |io|
  writer = Thread.new { symbols.each { |_, _, name| io.puts(name) }; io.close_write }
  out = io.read.split("\n")
  writer.join
  out
end rescue nil
if demangled && demangled.size == symbols.size
  kinds = [
    ["Codable", /Decodable|Encodable|init\(from: Swift\.Decoder\)|encode\(to: Swift\.Encoder\)|CodingKey/],
    ["Hashable/Equatable", /Hashable|Equatable|hash\(into|==/],
    ["value witnesses", /value witness|assignWith|initializeWith|initializeBuffer|destroy value|extra_inhabitant|EnumTagSinglePayload/],
    ["generic specializations", /generic specialization/],
    ["metadata and descriptors", /metadata|descriptor|reflection|witness table/],
  ]
  per_kind = Hash.new(0)
  symbols.each_with_index do |(size, _, _), i|
    kind = kinds.find { |_, pattern| demangled[i] =~ pattern }
    per_kind[kind ? kind[0] : "other code and data"] += size
  end
  table("Bytes per kind of symbol, whole binary:", per_kind, 10)
else
  puts "(swift-demangle unavailable: no per-kind table)"
end
