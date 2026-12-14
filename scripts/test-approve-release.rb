#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/approve-release. Drives ApproveRelease.main against a
# fake GitHub (no network, no gh) and asserts what it approves, what it refuses,
# and what it waits for. Stdlib only.

require "json"
require "stringio"
load File.join(__dir__, "approve-release")

REPO = "basecamp/basecamp-sdk"
TAG = "v1.2.3"
SHA = "c0ffee"

class FakeGitHub
  attr_reader :approvals
  attr_accessor :snapshots

  def initialize(files:, on_main: "ahead", tag_object: { "type" => "commit", "sha" => SHA }, snapshots:)
    @files = files
    @on_main = on_main
    @tag_object = tag_object
    @snapshots = snapshots # one { runs:, pending:, reviews: } per poll; the last repeats
    @polls = 0
    @approvals = []
  end

  def get(path)
    case path
    when "repos/{owner}/{repo}" then { "full_name" => REPO }
    when "repos/#{REPO}/git/ref/tags/#{TAG}" then { "object" => @tag_object }
    when "repos/#{REPO}/git/tags/annotated" then { "object" => { "type" => "commit", "sha" => SHA } }
    when "repos/#{REPO}/compare/#{SHA}...main" then { "status" => @on_main }
    when "repos/#{REPO}/contents/.github/workflows?ref=#{SHA}"
      (@files.keys + ["test.yml"]).map { |name| { "name" => name } }
    when %r{\Arepos/#{REPO}/contents/\.github/workflows/([^?]+)\?ref=#{SHA}\z}
      { "content" => [@files.fetch($1)].pack("m") }
    when "repos/#{REPO}/actions/runs?head_sha=#{SHA}&event=push&per_page=100"
      @current = @snapshots[[@polls, @snapshots.size - 1].min]
      @polls += 1
      { "workflow_runs" => @current[:runs] }
    when %r{\Arepos/#{REPO}/actions/runs/(\d+)/pending_deployments\z}
      @current[:pending].fetch($1.to_i, [])
    when %r{\Arepos/#{REPO}/actions/runs/(\d+)/approvals\z}
      @current[:reviews].fetch($1.to_i, [])
    else raise "unexpected GET #{path}"
    end
  end

  def approve(repo, run_id, ids, comment)
    raise ApproveRelease::Error, "boom" if @fail_run == run_id
    @approvals << [repo, run_id, ids.sort, comment]
    {}
  end

  def fail_on(run_id)
    @fail_run = run_id
  end
end

FILES = {
  "release-python.yml" => <<~YAML,
    jobs:
      # \`environment:\`, a comment, is not a key
      build:
        runs-on: ubuntu-latest
      publish:
        environment: release-pypi
  YAML
  "release-go.yml" => "jobs:\n  tag:\n    environment: 'release-go' # quoted, with a comment\n",
  "release-swift.yml" => "jobs:\n  test:\n    runs-on: macos-15\n",
  "release-github.yml" => "jobs:\n  release:\n    runs-on: ubuntu-latest\n",
}.freeze

def run(id, workflow, status: "in_progress", conclusion: nil, branch: TAG)
  { "id" => id, "path" => ".github/workflows/#{workflow}", "head_branch" => branch, "status" => status,
    "conclusion" => conclusion, "html_url" => "https://example.test/runs/#{id}" }
end

def pending(env, id, can: true)
  { "environment" => { "id" => id, "name" => env }, "current_user_can_approve" => can }
end

RUNS = [run(10, "release-python.yml"), run(20, "release-go.yml"), run(30, "release-swift.yml")].freeze
BOTH_PENDING = { runs: RUNS, pending: { 10 => [pending("release-pypi", 501)], 20 => [pending("release-go", 502)] }, reviews: {} }.freeze

def main(gh, argv = [TAG], input: "y\n")
  out = StringIO.new
  slept = []
  clock = 0
  status = ApproveRelease.main argv, gh: gh, out: out, input: StringIO.new(input), \
    sleeper: ->(s) { slept << s; clock += s }, clock: -> { clock }
  [status, out.string, slept]
rescue ApproveRelease::Error => e
  [:error, e.message, slept]
end

$failures = 0
def check(name, ok, detail = nil)
  puts "#{ok ? "ok  " : "FAIL"} #{name}#{ok ? "" : "\n     #{detail}"}"
  $failures += 1 unless ok
end

# Approves every expected environment, one review per run, after one prompt.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
status, out, = main(gh)
check "approves both environments once confirmed", status == 0 && gh.approvals.map { |a| a[1..2] }.sort == [[10, [501]], [20, [502]]], out
check "comment names tag and commit", gh.approvals.all? { |a| a[3].include?(TAG) && a[3].include?(SHA) }
check "table names every run", out.include?("release-pypi") && out.include?("https://example.test/runs/20")

# Declining the prompt approves nothing.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
status, = main(gh, input: "n\n")
check "a declined prompt approves nothing", status == 1 && gh.approvals.empty?

# --list never approves, even when everything is pending.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
status, out, = main(gh, [TAG, "--list", "--yes"])
check "--list approves nothing", status == 0 && gh.approvals.empty? && out.include?("pending")

# Waits until the late environment is pending, then approves both in one go.
early = { runs: RUNS.first(1), pending: { 10 => [pending("release-pypi", 501)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [early, early, BOTH_PENDING])
status, out, slept = main(gh, [TAG, "--yes"])
check "waits for every environment before approving", status == 0 && slept == [60, 60] && gh.approvals.size == 2, out

# Gives up at the deadline without approving the ones that were ready.
gh = FakeGitHub.new(files: FILES, snapshots: [early])
status, out, = main(gh, [TAG, "--yes", "--wait", "120"])
check "times out without a partial approval", status == 1 && gh.approvals.empty? && out.include?("not every environment"), out

# Only the expected environment in a run is approved, never an extra one pending there.
extra = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 501), pending("surprise", 999)], 20 => [pending("release-go", 502)] })
gh = FakeGitHub.new(files: FILES, snapshots: [extra])
main(gh, [TAG, "--yes"])
check "never approves an environment the workflows do not name", gh.approvals.flat_map { |a| a[2] }.sort == [501, 502]

# An environment already approved (say by hand in the UI) counts as settled.
half = { runs: RUNS, pending: { 10 => [pending("release-pypi", 501)] },
         reviews: { 20 => [{ "state" => "approved", "environments" => [{ "name" => "release-go" }] }] } }
gh = FakeGitHub.new(files: FILES, snapshots: [half])
status, = main(gh, [TAG, "--yes"])
check "approves the rest when one was approved already", status == 0 && gh.approvals.map { |a| a[1] } == [10]

# A rejected environment stops it: no approval for the others.
rejected = half.merge(reviews: { 20 => [{ "state" => "rejected", "environments" => [{ "name" => "release-go" }] }] })
gh = FakeGitHub.new(files: FILES, snapshots: [rejected])
status, out, slept = main(gh, [TAG, "--yes"])
check "a rejection stops every approval, at once", status == 1 && gh.approvals.empty? && slept.empty? && out.include?("rejected or failed"), out

# A run that failed before its environment (a red test) stops it too.
failed = { runs: [RUNS[0], run(20, "release-go.yml", status: "completed", conclusion: "failure")],
           pending: { 10 => [pending("release-pypi", 501)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [failed])
status, out, slept = main(gh, [TAG, "--yes"])
check "a failed run stops every approval, at once", status == 1 && gh.approvals.empty? && slept.empty? && out.include?("rejected or failed"), out

# Refuses when the person is not a reviewer of one of them.
cannot = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 501)], 20 => [pending("release-go", 502, can: false)] })
gh = FakeGitHub.new(files: FILES, snapshots: [cannot])
status, out, = main(gh, [TAG, "--yes"])
check "refuses where the person cannot approve", status == 1 && gh.approvals.empty? && out.include?("release-go"), out

# A re-pushed tag at the same commit: the newest run of each workflow counts.
repushed = { runs: [run(5, "release-python.yml", status: "completed", conclusion: "failure"), run(11, "release-python.yml"), RUNS[1]],
             pending: { 11 => [pending("release-pypi", 601)], 20 => [pending("release-go", 502)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [repushed])
status, = main(gh, [TAG, "--yes"])
check "reads the newest run of each workflow", status == 0 && gh.approvals.map { |a| a[1..2] }.sort == [[11, [601]], [20, [502]]]

# A run of the same workflow on a branch named otherwise is not the tag's.
branchy = BOTH_PENDING.merge(runs: [run(10, "release-python.yml", branch: "main"), RUNS[1]])
gh = FakeGitHub.new(files: FILES, snapshots: [branchy])
status, = main(gh, [TAG, "--yes", "--wait", "0"])
check "ignores runs that are not the tag push's", status == 1 && gh.approvals.empty?

# Refuses a tag that is not on main, before reading any run.
gh = FakeGitHub.new(files: FILES, on_main: "diverged", snapshots: [BOTH_PENDING])
status, message, = main(gh, [TAG, "--yes"])
check "refuses a tag that is not on main", status == :error && message.include?("not on main") && gh.approvals.empty?, message

# Peels an annotated tag to its commit.
gh = FakeGitHub.new(files: FILES, tag_object: { "type" => "tag", "sha" => "annotated" }, snapshots: [BOTH_PENDING])
status, = main(gh, [TAG, "--yes"])
check "peels an annotated tag", status == 0 && gh.approvals.size == 2

# An environment it cannot read is an error, not a silently smaller set.
gh = FakeGitHub.new(files: FILES.merge("release-ruby.yml" => "jobs:\n  publish:\n    environment:\n      name: release-rubygems\n"),
                    snapshots: [BOTH_PENDING])
status, message, = main(gh, [TAG, "--yes"])
check "refuses a block-form environment", status == :error && message.include?("release-ruby.yml"), message

gh = FakeGitHub.new(files: FILES.merge("release-ruby.yml" => "jobs:\n  publish:\n    environment: {{ inputs.env }}\n"),
                    snapshots: [BOTH_PENDING])
status, = main(gh, [TAG, "--yes"])
check "refuses an expression environment", status == :error

# A failed approval is reported and fails the run; the other still goes through.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
gh.fail_on(10)
status, out, = main(gh, [TAG, "--yes"])
check "reports a partial failure", status == 1 && gh.approvals.map { |a| a[1] } == [20] && out.include?("FAILED"), out

# Rejects anything but a v tag.
status, = main(FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING]), ["main"])
check "rejects a non-v argument", status == :error

exit($failures.zero? ? 0 : 1)
