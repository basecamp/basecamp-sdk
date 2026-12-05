#!/usr/bin/env ruby
# frozen_string_literal: true

# Every reader of an `enum` key sees open enums in the form it expects
# (SPEC.md §10, Open Enums). See openapi-consumers/open-enum-readers.json.
#
# What this can see: source files whose text reads an `enum` key in one of the
# spellings READ below. A read spelled another way (a computed key, a helper in
# a file that never names `enum`) is outside it; the behavioral guarantee is
# each SDK's drift check, which regenerates from the anyOf form and must match
# the committed output, plus the collapse contract tests.
#
# Usage: scripts/check-open-enum-readers.rb [--root DIR]

require "json"
require "open3"

root = File.expand_path("..", __dir__)
root = File.expand_path(ARGV[ARGV.index("--root") + 1]) if ARGV.include?("--root")

READ = '\[\s*["\x27]enum["\x27]\s*\]|\.enum\b|get\(\s*["\x27]enum["\x27]|["\x27]enum["\x27]\s+in\b|' \
       'contains_?[kK]ey\(\s*"enum"\s*\)|rename\s*=\s*"enum"|has\(\s*"enum"\s*\)|has_key\?\(\s*["\x27]enum["\x27]|fetch\(\s*["\x27]enum["\x27]|' \
       'dig\([^)]*["\x27]enum["\x27]|key\?\(\s*["\x27]enum["\x27]|getValue\(\s*"enum"|json:"enum[",]'
# This checker and its test name the spellings themselves, and read no schema.
EXCLUDE = %w[:!:**/generated/** :!:**/Generated/** :!:**/*.md :!:**/*.json
             :!:scripts/check-open-enum-readers.rb :!:scripts/test-check-open-enum-readers.rb].freeze
KINDS = %w[collapse downstream wire-form collapsed-test unrelated].freeze

config = JSON.parse(File.read(File.join(root, "openapi-consumers/open-enum-readers.json")))
listed = config.fetch("readers")
entry_points = config.fetch("entryPoints")

# Tracked and untracked files git does not ignore: what a commit could carry.
args = ["git", "grep", "--untracked", "-l", "-P", READ, "--", "."] + EXCLUDE
out, err, status = Open3.capture3(*args, chdir: root)
abort "check-open-enum-readers: git grep failed: #{err}" unless [0, 1].include?(status.exitstatus)
found = out.lines.map(&:strip).reject(&:empty?).sort

failures = []
(found - listed.keys).each do |f|
  failures << "#{f} reads an `enum` key and is not in openapi-consumers/open-enum-readers.json: " \
              "say how it sees open enums (#{KINDS.join(", ")})"
end
(listed.keys - found).each do |f|
  failures << "#{f} is listed in open-enum-readers.json but no longer reads an `enum` key: drop it"
end
listed.each do |f, kind|
  failures << "#{f}: unknown kind #{kind.inspect} (#{KINDS.join(", ")})" unless KINDS.include?(kind)
end
entry_points.each do |f, needle|
  path = File.join(root, f)
  if !File.exist?(path)
    failures << "entry point #{f} does not exist"
  elsif !File.read(path, encoding: "UTF-8").include?(needle)
    failures << "entry point #{f} no longer names #{needle}: it would read open enums as anyOf, not as one enum"
  end
end

if failures.empty?
  puts "open-enum readers: #{found.length} files classified, #{entry_points.length} entry points collapse"
else
  failures.each { |m| warn "ERROR: #{m}" }
  exit 1
end
