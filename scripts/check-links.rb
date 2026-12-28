#!/usr/bin/env ruby
# frozen_string_literal: true

# Holds the invariants of SPEC.md §24 "Server-Provided Links" over openapi.json:
#
#   1. every link kind a schema member carries (x-basecamp-link) has at least
#      one action operation (x-basecamp-link-action), and every action's kind
#      is carried by some member;
#   2. at most one operation per (kind, HTTP method): a kind's methods are a
#      closed set;
#   3. every operation of one kind declares the same pathSuffix, made of
#      non-empty segments, each literal or "*";
#   4. an action operation takes no header parameter and no required query
#      parameter: the link owns its query.
#
# Usage: scripts/check-links.rb [openapi.json]

require "json"

path = ARGV[0] || File.expand_path("../openapi.json", __dir__)
spec = JSON.parse(File.read(path))
errors = []

member_kinds = Hash.new { |h, k| h[k] = [] }
walk = lambda do |node, where|
  case node
  when Hash
    if (link = node["x-basecamp-link"])
      kind = link["kind"]
      if node["type"] != "string" && !Array(node["type"]).include?("string")
        errors << "#{where}: x-basecamp-link on a non-string member"
      end
      member_kinds[kind] << where
    end
    node.each { |k, v| walk.call(v, "#{where}/#{k}") }
  when Array
    node.each_with_index { |v, i| walk.call(v, "#{where}/#{i}") }
  end
end
walk.call(spec.fetch("components", {}).fetch("schemas", {}), "#/components/schemas")

actions = Hash.new { |h, k| h[k] = [] }
spec.fetch("paths").each do |route, item|
  item.each do |method, op|
    next unless op.is_a?(Hash) && (action = op["x-basecamp-link-action"])

    id = op["operationId"]
    kind = action["kind"]
    suffix = action["pathSuffix"].to_s
    actions[kind] << { id: id, method: method.upcase, suffix: suffix }

    segments = suffix.split("/", -1)
    if segments.empty? || segments.any?(&:empty?) || suffix.start_with?("/") || suffix.end_with?("/")
      errors << "#{id}: pathSuffix #{suffix.inspect} must be non-empty segments joined by '/'"
    end
    params = Array(op["parameters"]) + Array(item["parameters"])
    params.each do |param|
      next if param["in"] == "path" || (param["in"] == "query" && !param["required"])

      errors << "#{id}: link action takes #{"required " if param["required"]}#{param["in"]} parameter #{param["name"].inspect}; the link owns its query"
    end
  end
end

actions.each do |kind, ops|
  ops.group_by { |op| op[:method] }.each do |method, same|
    errors << "#{kind}: #{same.map { |op| op[:id] }.join(", ")} all act on #{method}" if same.size > 1
  end
  suffixes = ops.map { |op| op[:suffix] }.uniq
  errors << "#{kind}: operations disagree on pathSuffix (#{suffixes.join(", ")})" if suffixes.size > 1
  errors << "#{kind}: no member carries this kind, so its actions are unreachable" unless member_kinds.key?(kind)
end
member_kinds.each_key do |kind|
  errors << "#{kind}: carried by #{member_kinds[kind].first} but no operation acts on it" unless actions.key?(kind)
end

if errors.empty?
  puts "==> Links: #{member_kinds.size} kinds on #{member_kinds.values.sum(&:size)} members, " \
       "#{actions.values.sum(&:size)} action operations — clean"
else
  warn "==> Link invariants failed (SPEC.md §24):"
  errors.each { |e| warn "  #{e}" }
  exit 1
end
