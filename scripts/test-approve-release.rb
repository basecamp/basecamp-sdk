#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/approve-release. Drives ApproveRelease.main against a
# fake GitHub (no network, no gh) and asserts what it approves, what it refuses,
# and what it waits for. Stdlib only.

require "json"
require "stringio"
require "tmpdir"
load File.join(__dir__, "approve-release")

REPO = "basecamp/basecamp-sdk"
TAG = "v1.2.3"
SHA = "c0ffee"

class FakeGitHub
  attr_reader :approvals
  attr_accessor :snapshots

  def initialize(files:, on_main: "ahead", tag_object: { "type" => "commit", "sha" => SHA }, snapshots:, branch: false)
    @files = files
    @branch = branch
    @on_main = on_main
    @tag_object = tag_object
    @snapshots = snapshots # one { runs:, pending:, reviews: } per poll; the last repeats
    @polls = 0
    @approvals = []
  end

  def get(path)
    case path
    when "repos/#{REPO}/git/ref/tags/#{TAG}" then { "ref" => "refs/tags/#{TAG}", "object" => @tag_object }
    when "repos/#{REPO}/git/tags/annotated" then { "object" => { "type" => "commit", "sha" => SHA } }
    when "repos/#{REPO}/compare/#{SHA}...main" then { "status" => @on_main.is_a?(Array) ? @on_main.shift || "behind" : @on_main }
    when "repos/#{REPO}/contents/.github/workflows?ref=#{SHA}"
      (@files.keys + ["test.yml"]).map { |name| { "name" => name } }
    when %r{\Arepos/#{REPO}/contents/\.github/workflows/([^?]+)\?ref=#{SHA}\z}
      { "content" => [@files.fetch($1)].pack("m") }
    when %r{\Arepos/#{REPO}/actions/runs/(\d+)/pending_deployments\z}
      @current[:pending].fetch($1.to_i, [])
    when %r{\Arepos/#{REPO}/actions/runs/(\d+)/approvals\z}
      @current[:reviews].fetch($1.to_i, [])
    else raise "unexpected GET #{path}"
    end
  end

  def list(path, key)
    raise "unexpected list #{path}" unless path == "repos/#{REPO}/actions/runs?head_sha=#{SHA}&event=push&per_page=100" && key == "workflow_runs"

    @current = @snapshots[[@polls, @snapshots.size - 1].min]
    @polls += 1
    @current[:runs]
  end

  def origin_repo
    REPO
  end

  def exists?(path)
    raise "unexpected exists? #{path}" unless path == "repos/#{REPO}/branches/#{TAG}"

    @branch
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
  { "id" => id, "run_attempt" => 1, "path" => ".github/workflows/#{workflow}", "head_branch" => branch, "status" => status,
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
status, out, = main(gh, [TAG, "--list"])
check "--list approves nothing", status == 0 && gh.approvals.empty? && out.include?("pending")

# Waits until the late environment is pending, then approves both in one go.
early = { runs: RUNS.first(1), pending: { 10 => [pending("release-pypi", 501)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [early, early, BOTH_PENDING])
status, out, slept = main(gh, [TAG])
check "waits for every environment before approving", status == 0 && slept == [60, 60] && gh.approvals.size == 2, out

# Gives up at the deadline without approving the ones that were ready.
gh = FakeGitHub.new(files: FILES, snapshots: [early])
status, out, = main(gh, [TAG, "--wait", "120"])
check "times out without a partial approval", status == 1 && gh.approvals.empty? && out.include?("not every environment"), out

# Only the expected environment in a run is approved, never an extra one pending there.
extra = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 501), pending("surprise", 999)], 20 => [pending("release-go", 502)] })
gh = FakeGitHub.new(files: FILES, snapshots: [extra])
main(gh, [TAG])
check "never approves an environment the workflows do not name", gh.approvals.flat_map { |a| a[2] }.sort == [501, 502]

# An environment already approved (say by hand in the UI) counts as settled.
half = { runs: RUNS, pending: { 10 => [pending("release-pypi", 501)] },
         reviews: { 20 => [{ "state" => "approved", "environments" => [{ "name" => "release-go" }] }] } }
gh = FakeGitHub.new(files: FILES, snapshots: [half])
status, = main(gh, [TAG])
check "approves the rest when one was approved already", status == 0 && gh.approvals.map { |a| a[1] } == [10]

# A rejected environment stops it: no approval for the others.
rejected = half.merge(reviews: { 20 => [{ "state" => "rejected", "environments" => [{ "name" => "release-go" }] }] })
gh = FakeGitHub.new(files: FILES, snapshots: [rejected])
status, out, slept = main(gh, [TAG])
check "a rejection stops every approval, at once", status == 1 && gh.approvals.empty? && slept.empty? && out.include?("rejected or failed"), out

# A run that failed before its environment (a red test) stops it too.
failed = { runs: [RUNS[0], run(20, "release-go.yml", status: "completed", conclusion: "failure")],
           pending: { 10 => [pending("release-pypi", 501)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [failed])
status, out, slept = main(gh, [TAG])
check "a failed run stops every approval, at once", status == 1 && gh.approvals.empty? && slept.empty? && out.include?("rejected or failed"), out

# Refuses when the person is not a reviewer of one of them.
cannot = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 501)], 20 => [pending("release-go", 502, can: false)] })
gh = FakeGitHub.new(files: FILES, snapshots: [cannot])
status, out, = main(gh, [TAG])
check "refuses where the person cannot approve", status == 1 && gh.approvals.empty? && out.include?("release-go"), out

# A tag pushed twice at this commit leaves runs of two pushes: refuse rather than pick.
repushed = { runs: [run(5, "release-python.yml", status: "completed", conclusion: "failure"), run(11, "release-python.yml"), RUNS[1]],
             pending: { 11 => [pending("release-pypi", 601)], 20 => [pending("release-go", 502)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [repushed])
status, message, = main(gh, [TAG])
check "refuses runs from more than one push of the tag", status == :error && message.include?("more than once") && gh.approvals.empty?, message

# A run of the same workflow on a branch named otherwise is not the tag's.
branchy = BOTH_PENDING.merge(runs: [run(10, "release-python.yml", branch: "main"), RUNS[1]])
gh = FakeGitHub.new(files: FILES, snapshots: [branchy])
status, = main(gh, [TAG, "--wait", "0"])
check "ignores runs that are not the tag push's", status == 1 && gh.approvals.empty?

# Refuses a tag that is not on main, before reading any run.
gh = FakeGitHub.new(files: FILES, on_main: "diverged", snapshots: [BOTH_PENDING])
status, message, = main(gh, [TAG])
check "refuses a tag that is not on main", status == :error && message.include?("not on main") && gh.approvals.empty?, message

# Peels an annotated tag to its commit.
gh = FakeGitHub.new(files: FILES, tag_object: { "type" => "tag", "sha" => "annotated" }, snapshots: [BOTH_PENDING])
status, = main(gh, [TAG])
check "peels an annotated tag", status == 0 && gh.approvals.size == 2

# An environment it cannot read is an error, not a silently smaller set.
gh = FakeGitHub.new(files: FILES.merge("release-ruby.yml" => "jobs:\n  publish:\n    environment:\n      url: https://x\n"),
                    snapshots: [BOTH_PENDING])
status, message, = main(gh, [TAG])
check "refuses an environment mapping without a name", status == :error && message.include?("release-ruby.yml"), message

# The mapping form and a quoted key are read; a run script mentioning environment: is not.
odd = FILES.merge(
  "release-go.yml" => "jobs:\n  tag:\n    'environment':\n      name: release-go\n",
  "release-python.yml" => "jobs:\n  publish:\n    environment: release-pypi\n    steps:\n      - run: |\n          environment: bogus\n"
)
gh = FakeGitHub.new(files: odd, snapshots: [BOTH_PENDING])
status, out, = main(gh, [TAG])
check "reads mapping and quoted-key environments, not run text", status == 0 && gh.approvals.map { |a| a[2] }.flatten.sort == [501, 502], out

gh = FakeGitHub.new(files: FILES.merge("release-ruby.yml" => "jobs:\n  publish:\n    environment: {{ inputs.env }}\n"),
                    snapshots: [BOTH_PENDING])
status, = main(gh, [TAG])
check "refuses an expression environment", status == :error

# A failed approval is reported and fails the run; the other still goes through.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
gh.fail_on(20)
status, out, = main(gh, [TAG])
check "stops at the first failed approval and says so", status == 1 && gh.approvals.empty? && out.include?("FAILED") && out.include?("none"), out

# Rejects anything but a v tag.
status, = main(FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING]), ["main"])
check "rejects a non-v argument", status == :error

# A run seen building, then pending, under the same id: each poll reads it fresh.
building = { runs: RUNS, pending: { 10 => [pending("release-pypi", 501)] }, reviews: {} }
gh = FakeGitHub.new(files: FILES, snapshots: [building, BOTH_PENDING])
status, out, slept = main(gh, [TAG])
check "sees a run's environment become pending between polls", status == 0 && slept == [60] && gh.approvals.size == 2, out

# A run whose environment was approved and which then failed is a failure, not settled.
approved_then_failed = { runs: [RUNS[0], run(20, "release-go.yml", status: "completed", conclusion: "failure")],
                         pending: { 10 => [pending("release-pypi", 501)] },
                         reviews: { 20 => [{ "state" => "approved", "environments" => [{ "name" => "release-go" }] }] } }
gh = FakeGitHub.new(files: FILES, snapshots: [approved_then_failed])
status, = main(gh, [TAG])
check "an approved run that failed stops every approval", status == 1 && gh.approvals.empty?

# A branch named like the tag is refused before anything is read.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING], branch: true)
status, message, = main(gh, [TAG])
check "refuses when a branch is named like the tag", status == :error && message.include?("branch") && gh.approvals.empty?, message

# --list wins wherever it sits, POSIXLY_CORRECT or not.
begin
  ENV["POSIXLY_CORRECT"] = "1"
  gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING])
  status, = main(gh, ["--wait", "0", TAG, "--list"])
  check "--list after the tag still approves nothing", status == 0 && gh.approvals.empty?
ensure
  ENV.delete("POSIXLY_CORRECT")
end

# The deadline holds: no sleep past it; the poll at the deadline is the last one.
gh = FakeGitHub.new(files: FILES, snapshots: [early, early, BOTH_PENDING])
status, _, slept = main(gh, [TAG, "--wait", "1"])
check "never sleeps past --wait", slept == [1] && status == 1 && gh.approvals.empty?, slept.inspect

# What is approved is what was shown: a change after the table stops it.
moved = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 777)], 20 => [pending("release-go", 502)] })
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING, moved])
status, out, = main(gh, [TAG])
check "refuses when the runs changed after the prompt", status == 1 && gh.approvals.empty? && out.include?("changed"), out

# Refuses a tag argument that is not a plain version.
status, = main(FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING]), ["v1.2.3#x"])
check "rejects a tag with extra characters", status == :error

# The real adapter sends what GitHub's API documents.
Dir.mktmpdir do |dir|
  log = File.join(dir, "argv")
  File.write(File.join(dir, "gh"), "#!/bin/sh\nprintf '%s\\n' \"$@\" > #{log}\necho '{}'\n")
  File.chmod(0o755, File.join(dir, "gh"))
  path = ENV["PATH"]
  ENV["PATH"] = "#{dir}:#{path}"
  ENV["GH_HOST"] = "ghe.example.test"
  begin
    ApproveRelease::GitHub.new.approve(REPO, 42, [501, 502], "ok")
  ensure
    ENV["PATH"] = path
    ENV.delete("GH_HOST")
  end
  argv = File.read(log).split("\n")
  check "the adapter POSTs integer environment ids and string fields", argv == \
    ["api", "--hostname", "github.com", "--method", "POST", "repos/#{REPO}/actions/runs/42/pending_deployments",
     "-F", "environment_ids[]=501", "-F", "environment_ids[]=502", "-f", "state=approved", "-f", "comment=ok"], argv.inspect
end

# A failed release run with no environment (Swift, which the GitHub Release waits on) stops it too.
swift_failed = BOTH_PENDING.merge(runs: [RUNS[0], RUNS[1], run(30, "release-swift.yml", status: "completed", conclusion: "failure")])
gh = FakeGitHub.new(files: FILES, snapshots: [swift_failed])
status, out, = main(gh, [TAG])
check "a failed Swift run stops every approval", status == 1 && gh.approvals.empty? && out.include?("release-swift.yml"), out

# On a re-run, review history may be the last attempt's: it doesn't make the run settled.
rerun = { runs: [RUNS[0], run(20, "release-go.yml").merge("run_attempt" => 2)],
          pending: { 10 => [pending("release-pypi", 501)] },
          reviews: { 20 => [{ "state" => "approved", "environments" => [{ "name" => "release-go" }] }] } }
gh = FakeGitHub.new(files: FILES, snapshots: [rerun])
status, = main(gh, [TAG, "--wait", "0"])
check "an earlier attempt's approval does not settle a re-run", status == 1 && gh.approvals.empty?

# Checked again after the prompt: the tag still on main, the person still able to approve.
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING], on_main: ["ahead", "behind"])
status, = main(gh, [TAG])
check "refuses when main moved off the tag during the prompt", status == 1 && gh.approvals.empty?
lost = BOTH_PENDING.merge(pending: { 10 => [pending("release-pypi", 501, can: false)], 20 => [pending("release-go", 502)] })
gh = FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING, lost])
status, = main(gh, [TAG])
check "refuses when approval rights went during the prompt", status == 1 && gh.approvals.empty?

# Recovery: an SDK run failed, was re-run (attempt 2) and waits on its environment, and the
# GitHub Release, which waits on every run, failed meanwhile. That failure doesn't block it.
recovery = { runs: [run(10, "release-python.yml").merge("run_attempt" => 2),
                    run(20, "release-go.yml", status: "completed", conclusion: "success"),
                    run(30, "release-swift.yml", status: "completed", conclusion: "success"),
                    run(40, "release-github.yml", status: "completed", conclusion: "failure")],
             pending: { 10 => [pending("release-pypi", 501)] },
             reviews: { 20 => [{ "state" => "approved", "environments" => [{ "name" => "release-go" }] }] } }
gh = FakeGitHub.new(files: FILES, snapshots: [recovery])
status, out, = main(gh)
check "approves a re-run SDK publish though the GitHub Release failed waiting", \
  status == 0 && gh.approvals.map { |a| a[1..2] } == [[10, [501]]], out

# There is no flag that skips the prompt.
skipped = begin
  main(FakeGitHub.new(files: FILES, snapshots: [BOTH_PENDING]), [TAG, "--yes"])
rescue OptionParser::ParseError
  :refused
end
check "refuses --yes", skipped == :refused, skipped.inspect

# The default repository is origin's, the remote make release pushes the tag to.
Dir.mktmpdir do |dir|
  origin = lambda do |url, push: nil|
    system("git", "init", "-q", dir) && system("git", "-C", dir, "remote", "remove", "origin", err: File::NULL)
    system("git", "-C", dir, "remote", "add", "origin", url)
    system("git", "-C", dir, "remote", "set-url", "--push", "origin", push) if push
    Dir.chdir(dir) { ApproveRelease::GitHub.new.origin_repo }
  rescue ApproveRelease::Error => e
    e
  end
  names = [origin.call("git@github.com:basecamp/basecamp-sdk.git"), origin.call("https://github.com/basecamp/basecamp-sdk"),
           origin.call("https://github.com/someone/fork.git", push: "git@github.com:basecamp/basecamp-sdk.git")]
  check "reads the repository origin pushes to", names == ["basecamp/basecamp-sdk"] * 3, names.inspect
  odd = [origin.call("https://mirror-github.com/basecamp/basecamp-sdk"), origin.call("https://github.com.evil.test/basecamp/basecamp-sdk")]
  check "refuses a remote that is not github.com", odd.all? { |r| r.is_a?(ApproveRelease::Error) && !r.message.include?("basecamp-sdk") }, odd.inspect
end

exit($failures.zero? ? 0 : 1)
