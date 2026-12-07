#!/usr/bin/env ruby
# frozen_string_literal: true

# swift-size-verdict.rb BINARY BUDGET_JSON XCODE_MAJOR
#
# The judging half of check-swift-size-budget, kept apart so it can be tested
# without Xcode (scripts/test-swift-size-verdict.rb). Exit 0 within budget, 1
# over it or on any input it cannot trust.

require "json"

binary, budget_json, major = ARGV
# File.size, not stat(1): GNU coreutils' stat, ahead of /usr/bin on some
# developers' PATH, rejects BSD's -f %z.
size = File.size(binary)
abort "ERROR: #{binary} is empty; nothing was measured" unless size.positive?
budgets = JSON.parse(File.read(budget_json)).fetch("oneOperationMaxBytes")
bad = budgets.reject { |_, v| v.is_a?(Integer) && v.positive? }
abort "ERROR: #{budget_json}: oneOperationMaxBytes must map Xcode majors to positive integers; not #{bad.inspect}" unless bad.empty?
budget = budgets[major]
if budget.nil?
  warn "ERROR: swift/SizeBudget/budget.json has no budget for Xcode #{major}."
  warn "  OneOperation measured #{size} bytes here. Add \"#{major}\": <that plus about 10%> to"
  warn "  oneOperationMaxBytes, after checking the build is not carrying more than core plus"
  warn "  BasecampBookmarks."
  exit 1
end
puts "OneOperation: #{size} bytes (budget #{budget} for Xcode #{major})"
if size > budget
  warn "ERROR: the one-operation app is over its size budget by #{size - budget} bytes."
  warn "  Something it links grew: most likely a service's models moved into BasecampSDKCore."
  warn "  Compare the BasecampSDKCore source list in swift/Package.swift's generated table"
  warn "  with main's. If the growth belongs in core, raise oneOperationMaxBytes in"
  warn "  swift/SizeBudget/budget.json and say why in the PR."
  exit 1
end
