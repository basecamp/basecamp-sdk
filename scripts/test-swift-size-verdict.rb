#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/swift-size-verdict.rb, the judging half of
# check-swift-size-budget: each way the gate could pass when it should not.

require "fileutils"
require "json"
require "open3"
require "tmpdir"

VERDICT = File.expand_path("swift-size-verdict.rb", __dir__)
failures = []

def run(dir, size:, budgets:, major: "27", env: {})
  binary = File.join(dir, "OneOperation")
  File.binwrite(binary, "x" * size)
  budget = File.join(dir, "budget.json")
  File.write(budget, JSON.generate("oneOperationMaxBytes" => budgets))
  _out, status = Open3.capture2e(env, "ruby", VERDICT, binary, budget, major)
  status.exitstatus
end

Dir.mktmpdir("swift-size-verdict") do |dir|
  cases = {
    "within budget passes" => [0, { size: 100, budgets: { "27" => 200 } }],
    "over budget fails" => [1, { size: 300, budgets: { "27" => 200 } }],
    "a float budget fails rather than skipping the comparison" => [1, { size: 300, budgets: { "27" => 1.68e6 } }],
    "a string budget fails" => [1, { size: 100, budgets: { "27" => "200" } }],
    "an Xcode major with no budget fails" => [1, { size: 100, budgets: { "16" => 200 } }],
    "an empty binary fails: nothing was measured" => [1, { size: 0, budgets: { "27" => 200 } }],
    # GNU coreutils ahead of /usr/bin on PATH rejects BSD stat's -f %z; the
    # size must not depend on which stat a developer has.
    "the size does not depend on stat" => [0, { size: 100, budgets: { "27" => 200 }, env: { "PATH" => "#{dir}/gnubin:#{ENV.fetch("PATH")}" } }],
  }
  FileUtils.mkdir_p(File.join(dir, "gnubin"))
  File.write(File.join(dir, "gnubin", "stat"), "#!/bin/sh\necho 'stat: cannot read file system information for %z' >&2\nexit 1\n")
  File.chmod(0o755, File.join(dir, "gnubin", "stat"))
  cases.each do |name, (want, args)|
    got = run(dir, **args)
    failures << "#{name}: exit #{got.inspect}, want #{want}" unless got == want
  end
end

if failures.empty?
  puts "swift-size-verdict self-test: all cases passed."
else
  failures.each { |f| warn "FAIL: #{f}" }
  exit 1
end
