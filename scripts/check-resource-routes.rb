#!/usr/bin/env ruby
# frozen_string_literal: true

# Check the URL resolver's route table (SPEC.md §25 "Model"):
#
#   1. spec/resource-routes.json and every SDK's copy of it match regeneration
#      from openapi.json: each file generate-resource-routes writes (the table
#      and its COPIES) is byte for byte the file at the same path under the
#      root checked, and Swift's copy, which the Swift generator emits, carries
#      the table's FNV-1a 64 fingerprint in its header (this gate runs with no
#      Swift toolchain; swift-check-drift holds the rest of that file to the
#      Swift generator);
#   2. every kind sits on a GET whose required inputs are its path labels alone,
#      kinds and operations are unique, every path's labels are exactly the
#      operation's labels plus an optional {bucketId}, each at most once and in
#      the operation's order, and every label is an integer or a date; a read
#      that takes a page query carries query_filters, since that query alone
#      changes what it returns (§25 "Unapplied queries");
#   3. no two paths can match one URL path under §25's matching rules;
#   4. every path, an operation's own included, is a GET route bc3 documents
#      (spec/bc3-routes.json) or is in spec/resource-route-allowlist.yml, and
#      every allowlist entry is a path in the table that bc3 does not document,
#      read at the bc3 revision spec/api-provenance.json pins;
#   5. the origin families are origins only (https, a host, no path).
#
# Usage: scripts/check-resource-routes.rb [openapi.json [root]]
#
# root (default: the repository) holds spec/resource-routes.json and every SDK
# copy at their repository paths. The self-test passes a scratch root to hand
# the gate a stale copy without touching a real one. An argument, not an
# environment variable, so nothing inherited can point
# `make resource-routes-check` away from the checkout.

require 'json'
require 'yaml'
require 'tmpdir'
require 'open3'
require 'find'

ROOT = File.expand_path('..', __dir__)
abort 'usage: scripts/check-resource-routes.rb [openapi.json [root]]' if ARGV.size > 2
openapi_path = ARGV[0] || File.join(ROOT, 'openapi.json')
copies_root = ARGV[1] || ROOT
table_path = File.join(copies_root, 'spec', 'resource-routes.json')
swift_copy_path = File.join(copies_root, 'swift', 'Sources', 'Basecamp', 'Generated', 'ResourceRoutes.swift')
bc3_routes_path = File.join(ROOT, 'spec', 'bc3-routes.json')
allowlist_path = ENV['RESOURCE_ROUTE_ALLOWLIST'] || File.join(ROOT, 'spec', 'resource-route-allowlist.yml')
provenance_path = File.join(ROOT, 'spec', 'api-provenance.json')

errors = []

# 1. Freshness.
Dir.mktmpdir do |dir|
  _out, err, status = Open3.capture3('ruby', File.join(ROOT, 'scripts', 'generate-resource-routes'),
                                     '--out-dir', dir, '--openapi', openapi_path)
  if !status.success?
    errors << "generate-resource-routes failed: #{err.strip}"
  else
    fresh = []
    Find.find(dir) { |p| fresh << p if File.file?(p) }
    fresh.sort.each do |path|
      rel = path.delete_prefix("#{dir}/")
      committed = File.join(copies_root, rel)
      if !File.exist?(committed) || File.binread(path) != File.binread(committed)
        errors << "#{rel} is out of date: run make resource-routes"
      end
    end
  end
end

# FNV-1a 64 over the table's bytes, as the Swift generator writes it.
def fnv1a64(bytes)
  bytes.each_byte.reduce(0xcbf29ce484222325) { |h, b| ((h ^ b) * 0x100000001b3) & 0xffffffffffffffff }
end

if File.exist?(table_path)
  fingerprint = format('%016x', fnv1a64(File.binread(table_path)))
  # The emitter's second line, exactly.
  swift_header = File.exist?(swift_copy_path) && File.foreach(swift_copy_path).first(2)[1]
  if swift_header != "// resource-routes.json fingerprint (FNV-1a 64): #{fingerprint}\n"
    errors << "swift/Sources/Basecamp/Generated/ResourceRoutes.swift was not emitted from the current " \
              'spec/resource-routes.json: run make swift-generate'
  end
end

abort "ERROR: resource routes:\n  #{errors.join("\n  ")}" unless File.exist?(table_path)

openapi = JSON.parse(File.read(openapi_path))
table = JSON.parse(File.read(table_path))

# 2. Operations and labels.
ops = {}
openapi.fetch('paths').each do |raw_path, item|
  item.each do |method, op|
    next unless op.is_a?(Hash) && op['operationId']

    ops[op['operationId']] = { method: method, path: raw_path, op: op, item: item }
  end
end

kinds = table.fetch('kinds')
dupe = ->(list) { list.group_by(&:itself).select { |_, v| v.size > 1 }.keys }
dupe.call(kinds.map { |k| k['kind'] }).each { |k| errors << "kind #{k} is declared more than once" }
dupe.call(kinds.map { |k| k['operation'] }).each { |o| errors << "operation #{o} carries more than one kind" }

kinds.each do |kind|
  name = kind['kind']
  entry = ops[kind['operation']]
  if entry.nil?
    errors << "#{name}: operation #{kind['operation']} is not in openapi.json"
    next
  end
  errors << "#{name}: #{kind['operation']} is #{entry[:method].upcase}, not GET" unless entry[:method] == 'get'
  errors << "#{name}: #{kind['operation']} takes a request body" if entry[:op]['requestBody']
  params = (entry[:item]['parameters'] || []) + (entry[:op]['parameters'] || [])
  params.select { |p| p['required'] && p['in'] != 'path' }.each do |p|
    errors << "#{name}: #{kind['operation']} requires #{p['in']} input #{p['name']}, which no URL path carries"
  end
  errors << "#{name}: kind must be an UpperCamelCase identifier" unless name.match?(/\A[A-Z][A-Za-z0-9]*\z/)
  unless [true, false].include?(kind['query_filters'])
    errors << "#{name}: query_filters must be true or false"
  end
  if params.any? { |p| p['in'] == 'query' && p['name'] == 'page' } && kind['query_filters'] != true
    errors << "#{name}: #{kind['operation']} takes a page query, so a query on its URL changes what it returns; " \
              'set queryFilters: true on its @basecampResourceRoute (SPEC.md §25 "Unapplied queries")'
  end

  labels = kind['labels'].map { |l| l['name'] }
  kind['labels'].each do |l|
    errors << "#{name}: label #{l['name']} has type #{l['type']}" unless %w[integer date].include?(l['type'])
  end
  kind['paths'].each do |path|
    if path.start_with?('/') || path.end_with?('/') || path.include?('//') || path.end_with?('.json')
      errors << "#{name}: path #{path} must be relative to the account segment, with no leading or trailing slash and no .json"
    end
    used = path.scan(/\{(\w+)\}/).flatten
    dupe.call(used).each { |l| errors << "#{name}: path #{path} uses {#{l}} more than once" }
    extra = used - labels - ['bucketId']
    missing = labels - used
    errors << "#{name}: path #{path} has labels the operation does not take: #{extra.join(', ')}" unless extra.empty?
    errors << "#{name}: path #{path} lacks the operation's labels: #{missing.join(', ')}" unless missing.empty?
    # Labels are bound by name, and bc3's routes name none (every one reads
    # :id), so a path that swapped two ids would match the documented route
    # and bind each to the other. Every path keeps the operation's own order.
    # A {bucketId} the operation does not take is the project scope, and comes
    # first, as buckets/:bucket_id does.
    expected = used.include?('bucketId') && !labels.include?('bucketId') ? ['bucketId'] + labels : labels
    if used != expected && extra.empty? && missing.empty?
      errors << "#{name}: path #{path} binds the labels in another order than #{kind['operation']} takes them"
    end
    path.split('/').each do |seg|
      next if seg.match?(/\A[a-z_]+\z/) || seg.match?(/\A\{\w+\}\z/) || seg.match?(/\A\{\w+\}@\{\w+\}\z/)

      errors << "#{name}: path #{path} has segment #{seg.inspect}; a segment is a lowercase literal, {label} or {a}@{b}"
    end
  end
end

# 3. Ambiguity. A segment pattern is a literal, a label (integer or date, both
# digit strings, so any two labels overlap), or a composite {a}@{b}. Literals are
# lowercase letters and underscores, so a literal never matches a label.
def seg_kind(seg)
  if seg.include?('@') then :composite
  elsif seg.start_with?('{') then :label
  else :literal
  end
end

def overlap?(a, b)
  sa = a.split('/')
  sb = b.split('/')
  return false unless sa.size == sb.size

  sa.zip(sb).all? do |x, y|
    kx = seg_kind(x)
    ky = seg_kind(y)
    kx == ky && (kx != :literal || x == y)
  end
end

all_paths = kinds.flat_map { |k| k['paths'].map { |p| [k['kind'], p] } }
all_paths.combination(2).each do |(ka, pa), (kb, pb)|
  errors << "#{ka} #{pa} and #{kb} #{pb} can match the same URL path" if overlap?(pa, pb)
end

# 4. bc3 evidence for declared paths.
documented = JSON.parse(File.read(bc3_routes_path)).fetch('routes')
                 .select { |r| r['method'] == 'GET' }.map { |r| r['path'] }.to_set
allowlist = YAML.safe_load(File.read(allowlist_path))
allow = allowlist.fetch('paths')
pin = JSON.parse(File.read(provenance_path)).dig('bc3', 'revision')
if allowlist['revision'] != pin
  errors << "#{allowlist_path} was read at bc3 #{allowlist['revision']}, not the provenance pin #{pin}: " \
            're-read each draw at the pin and update revision'
end
# An operation's own path is held to the same rule: bc3-route-parity tolerates
# waived and known-defect routes, which the resolver must not address.
declared = kinds.flat_map { |k| k['paths'] }
undocumented = declared.reject { |p| documented.include?("/#{p.gsub(/\{\w+\}/, ':id')}") }
(undocumented - allow.keys).each do |p|
  errors << "path #{p} is not a GET route bc3 documents; add it to #{allowlist_path} with the routes.rb draw that serves it"
end
(allow.keys - undocumented).each do |p|
  errors << "#{allowlist_path} lists #{p}, which is #{declared.include?(p) ? 'documented by bc3' : 'not a path in the table'}; remove it"
end
allow.each do |p, v|
  errors << "#{allowlist_path}: #{p} needs a draw and a why" unless v.is_a?(Hash) && v['draw'].to_s != '' && v['why'].to_s != ''
end

# 5. Origin families.
table.fetch('origin_families').each do |family|
  family.fetch('origins').each do |origin|
    unless origin.match?(%r{\Ahttps://[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+\z})
      errors << "origin family #{family['name']}: #{origin} is not a lowercase https origin with no port or path"
    end
  end
end
dupe.call(table['origin_families'].flat_map { |f| f['origins'] }).each do |o|
  errors << "origin #{o} is in more than one family"
end

if errors.empty?
  puts "resource routes: #{kinds.size} kinds, #{all_paths.size} paths, #{undocumented.size} allowlisted, unambiguous"
else
  warn "ERROR: resource routes:"
  errors.each { |e| warn "  #{e}" }
  exit 1
end
