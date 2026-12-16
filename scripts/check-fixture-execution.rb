#!/usr/bin/env ruby
# frozen_string_literal: true

# check-fixture-execution — is any conformance fixture case executed by NOTHING?
#
# This is #602. Each runner's own case census (#742) answers a narrower
# question: "did THIS runner account for every case it should have". A case that
# every runner deliberately excludes leaves all seven censuses green, because each
# one counted its own skip. Only a comparison ACROSS runners can see it, and
# that is what this gate does.
#
# It reads the execution manifests the runners write (conformance/manifests/
# <runner>.json, one per runner, holding the cases that runner did not execute
# and why) and fails when a case appears in every one of them.
#
# ## Why manifests rather than parsed output
#
# Five runners print `SKIP: <name>`; TypeScript does not, because a skip there
# is `it.skip` and vitest reports it in its own format. A gate scraping stdout
# would be blind to exactly one runner, in the silent direction: TypeScript
# would contribute an empty exclusion set and no case could ever reach all-seven.
# The manifests are written from the counters each run loop increments.
#
# ## The absence rule, which is the whole design problem
#
# A gate over seven inputs is only as good as its behaviour when an input is
# missing, and "missing" is the normal state here: `conformance-swift` is
# macOS-only, so a Linux run produces six manifests and never a seventh.
#
# The rule is therefore split, and neither half can go vacuous:
#
#   FULL mode (default) requires ALL SEVEN manifests and fails if any is absent.
#   A missing manifest is never "assume that runner ran everything" — that
#   assumption is exactly what makes an all-seven case invisible. This is the mode
#   CI runs, after collecting the Linux five and the macOS one.
#
#   PARTIAL mode (--partial) is for a run that cannot produce all seven. It
#   reports a case excluded by every VISIBLE runner as a WARNING and exits 0.
#   That is deliberately not a failure: six-of-seven is not the all-seven claim,
#   and Swift may well execute the case. A warning cannot produce a false
#   failure, which is the only reason it is allowed to run on partial input.
#
# Both modes fail on ZERO manifests. An empty directory means the runners did
# not run, and a gate that reports success over no input certifies nothing —
# the vacuous pass this whole family of checks exists to refuse.
#
# ## Green on arrival, which is why the self-test matters
#
# Maximum overlap today is 2 of 6 (#596 narrowed it), so this gate passes on the
# current tree and a live run only ever proves it can say yes.
# scripts/test-check-fixture-execution.rb crafts the all-seven state and asserts
# it says no.
#
# Exit non-zero on any violation.

require "json"
require "optparse"
require "set"

require_relative "zero_skip_roster"

# Overridable so the self-test can point the whole gate at a synthetic manifest
# set and prove each rejection fires. Same mechanism as DOC_CONSTANTS_ROOT: this
# check is green on the real tree by construction (maximum overlap is 2 of 6),
# so a live run only ever proves it can say yes.
ROOT = File.expand_path(ENV.fetch("FIXTURE_EXECUTION_ROOT", File.expand_path("..", __dir__)))

# The seven runners that must report. Hardcoded ON PURPOSE: deriving this from
# whatever files happen to be present is precisely the absence bug — a runner
# that stopped writing its manifest would silently shrink the expected set and
# the gate would go on reporting success over five, then four.
EXPECTED_RUNNERS = %w[go kotlin python ruby rust swift typescript].freeze

MANIFEST_DIR = File.join(ROOT, "conformance", "manifests")

Manifest = Struct.new(:runner, :total, :executed, :excluded, keyword_init: true)

class Failure < StandardError; end

def load_manifest(path)
  # Encoding PINNED, for the reason every gate in this repo pins it: CI runs
  # under LC_ALL=C, where an unpinned read hands JSON a US-ASCII string and any
  # non-ASCII byte in a case name dies as Encoding::InvalidByteSequenceError
  # with a Ruby backtrace rather than a verdict. Every case name in the tracked
  # fixtures is ASCII today, which is the only reason this has never fired.
  #
  # It was the file's one unpinned read while the roster reader beside it was
  # pinned; deleting that reader would have left this as the only read and no
  # example of the convention. Found by a self-test case that put a separator in
  # a case name and got a stack trace instead of the refusal it asserted.
  raw = JSON.parse(File.read(path, encoding: "UTF-8"))
  # Shape-check before reaching for keys. A manifest that is a JSON string or
  # array still parses, and `fetch` on it raises NoMethodError — which exits
  # non-zero, so the gate is fail-closed either way, but reports a Ruby
  # backtrace instead of naming the file. Found by the self-test.
  unless raw.is_a?(Hash)
    raise Failure, "#{File.basename(path)}: manifest is not a JSON object (got #{raw.class})"
  end

  runner = raw.fetch("runner")
  entries = raw.fetch("excluded")
  unless entries.is_a?(Array)
    raise Failure, "#{File.basename(path)}: `excluded` is not an array (got #{entries.class})"
  end

  # Keyed on [file, name], NOT name alone. Case names are not unique across
  # fixtures — "replace-omission-clears: sparse replace sends every unset
  # clearable field as cleared, with no GET" appears in three files and the non-idempotent POST
  # retry name in two — while names ARE unique within a file. Keyed on name
  # alone, a runner excluding one of those collapses two entries into one: its
  # own `executed + excluded` integrity check then fails spuriously, and two
  # genuinely different cases become indistinguishable in the intersection
  # below, where a name excluded by three runners in one file and three in
  # another would read as excluded by all seven.
  excluded = entries.map do |entry|
    unless entry.is_a?(Hash)
      raise Failure, "#{File.basename(path)}: an `excluded` entry is not an object"
    end

    [[entry.fetch("file"), entry.fetch("name")], entry["reason"].to_s]
  end

  duplicated = excluded.map(&:first).tally.select { |_, n| n > 1 }.keys
  unless duplicated.empty?
    raise Failure, "#{File.basename(path)}: #{duplicated.first.join(' / ')} is excluded twice; " \
                   "one case, one exclusion"
  end

  excluded = excluded.to_h

  manifest = Manifest.new(
    runner: runner,
    total: raw.fetch("total_non_live"),
    executed: raw.fetch("executed"),
    excluded: excluded
  )

  # The same invariant each runner asserts before writing, re-checked here
  # because this gate is downstream of a file anyone could hand-edit — and
  # because "absent from the exclusion set" and "ran fine" are indistinguishable
  # to the comparison below. If they can drift, a dropped case reads as covered.
  actual = manifest.executed + manifest.excluded.length
  if actual != manifest.total
    raise Failure, "#{File.basename(path)}: #{manifest.executed} executed + " \
                   "#{manifest.excluded.length} excluded = #{actual}, but the runner reports " \
                   "#{manifest.total} non-live case(s). A case went unrecorded as either."
  end

  manifest
rescue JSON::ParserError => e
  raise Failure, "#{File.basename(path)}: not valid JSON (#{e.message})"
rescue KeyError => e
  raise Failure, "#{File.basename(path)}: missing required key (#{e.message})"
end

def load_all
  unless Dir.exist?(MANIFEST_DIR)
    raise Failure, "no manifest directory at conformance/manifests — run `make conformance` first"
  end

  paths = Dir.glob(File.join(MANIFEST_DIR, "*.json")).sort
  raise Failure, "conformance/manifests holds no manifests — the runners did not report" if paths.empty?

  manifests = paths.map { |p| load_manifest(p) }

  by_runner = manifests.group_by(&:runner)
  by_runner.select { |_, v| v.length > 1 }.each_key do |runner|
    raise Failure, "two manifests both claim to be `#{runner}`"
  end

  unknown = by_runner.keys - EXPECTED_RUNNERS
  unless unknown.empty?
    raise Failure, "manifest(s) from unknown runner(s): #{unknown.sort.join(', ')}. " \
                   "Add them to EXPECTED_RUNNERS or the comparison silently ignores them."
  end

  # Every runner censuses the same fixture tree, so a disagreement means one of
  # them read a different tree — which makes the exclusion sets incomparable
  # long before it makes them wrong.
  totals = manifests.map(&:total).uniq
  if totals.length > 1
    detail = manifests.map { |m| "#{m.runner}=#{m.total}" }.sort.join(", ")
    raise Failure, "runners disagree on how many non-live cases exist (#{detail}); " \
                   "their exclusion sets are not comparable"
  end

  manifests
end

# --- SPEC section 19 Zero-Skip roster (#736) ---------------------------------
#
# The roster claims, in its own text, to enumerate "every skip a default
# (mock-mode) conformance run reports, one line per runner x test, verbatim
# from the runners' skip mechanisms". Nothing checked that, and it was already
# untrue when this was written: Kotlin and Swift each exclude the `link-header`
# case wholesale via their tag branch, and the roster described that in prose
# instead of enumerating it -- two of seven runners wrong, in a roster nobody
# re-derives by hand.
#
# The manifests make the ENUMERATION derivable, so it is checked here for set
# equality. The classification and reasoning stay judgement, and nothing asserts
# them; that half is why the section keeps its `[manual]` tag.
#
# WHERE THE ROSTER LIVES, and why it moved. It used to live in SPEC.md's prose
# and be parsed back out of it, on the argument that every misreading surfaces
# as a set mismatch and never as a passing comparison. That was breached five
# times, each fix a new selector (see scripts/zero_skip_roster.rb for the list).
# It now lives in spec/zero-skip-roster.yml and SPEC's block is RENDERED from
# it, so this gate reads structured data and nothing reads the prose.
#
# The delimiters used to be deliberately NOT `@`-markers, because
# sync-doc-constants owns those and runs in spec-gates where no conformance run
# has happened -- it had no manifests to compare against, so registering a kind
# there would have split one check across two gates. The YAML removed that
# objection: it is present in every checkout, so the half that needs no
# conformance run (does SPEC's block match the roster?) is now an
# @zero-skip-roster block kind over there, and the half that does need one (does
# the roster match what the runners reported?) is this file. Two gates, two
# claims, neither able to make the other's.

# Compares the roster's enumeration against what the runners reported.
def check_roster(manifests, roster)
  errors = []

  manifests.each do |m|
    actual = m.excluded.keys.map(&:last)

    # The roster identifies a case by NAME alone, so it cannot express two
    # same-named cases from different fixtures. No runner excludes such a pair
    # today; if one ever does, the roster needs file qualifiers and this says so
    # rather than silently comparing an ambiguous set.
    #
    # This projection is UNCHANGED by the move to YAML, deliberately. A `file:`
    # key would be a schema the manifests could be compared against more
    # precisely — and no runner needs it yet, so adding it now would be a field
    # nobody fills in correctly and nothing exercises.
    dupes = actual.tally.select { |_, n| n > 1 }.keys
    unless dupes.empty?
      errors << "#{m.runner} excludes #{dupes.first.inspect} in more than one fixture; " \
                "#{ZeroSkipRoster::RELATIVE_PATH} identifies cases by name alone and cannot " \
                "express that. Add the fixture to those entries and teach this check to read it."
      next
    end

    stated = roster.fetch(m.runner)
    (actual - stated).each do |name|
      errors << "#{m.runner} excludes #{name.inspect} and #{ZeroSkipRoster::RELATIVE_PATH} does " \
                "not list it"
    end
    (stated - actual).each do |name|
      errors << "#{ZeroSkipRoster::RELATIVE_PATH} lists #{name.inspect} for #{m.runner}, which no " \
                "longer excludes it"
    end
  end

  errors
end

def load_roster
  ZeroSkipRoster.case_names(ZeroSkipRoster.load(ROOT))
rescue ZeroSkipRoster::Malformed => e
  # A roster that cannot be read is not a roster that lists nothing. Loading it
  # is the first thing `run` does, before any comparison, so there is no path
  # where an unreadable file is quietly compared against as an empty set.
  raise Failure, e.message
end

def run(partial:, swift_skipped: false)
  # Two hardcoded runner lists, one for manifests and one for the roster, and
  # nothing but this line stops them diverging. The mechanism is an ordinary
  # mistake, not an adversary: a seventh runner added to one and not the other
  # leaves that runner's roster section unchecked (or its manifest compared
  # against a section that does not exist, which is a KeyError below).
  unless EXPECTED_RUNNERS.sort == ZeroSkipRoster::RUNNERS.sort
    raise Failure, "the runners this gate expects (#{EXPECTED_RUNNERS.sort.join(', ')}) and the " \
                   "ones #{ZeroSkipRoster::RELATIVE_PATH} is defined over " \
                   "(#{ZeroSkipRoster::RUNNERS.sort.join(', ')}) disagree; one of the two lists " \
                   "gained a runner the other never heard of"
  end

  roster = load_roster
  manifests = load_all
  present = manifests.map(&:runner).sort
  missing = EXPECTED_RUNNERS - present

  # --swift-skipped is the CI fan-in's mode for a pull request whose changes
  # cannot reach anything Swift Tests reads, so the macOS job was skipped by its
  # path filter and no Swift manifest exists. It is NOT --partial: the verdict
  # below stays a failure, over the six runners that did report. A case all six
  # exclude fails whether or not Swift would have run it, which is a superset of
  # the all-seven claim, so the reduced input can over-report but cannot miss.
  # Swift's own exclusions are unchanged by such a PR (the filter runs Swift for
  # any change to swift/, conformance/, the roster or this script), and main's
  # push run checks all seven.
  if swift_skipped
    if partial
      raise Failure, "--swift-skipped and --partial are two different claims; pass one"
    end
    unless missing == ["swift"]
      raise Failure, "--swift-skipped expects every runner but Swift to report and Swift not to; " \
                     "missing: #{missing.empty? ? 'none' : missing.join(', ')}. A Swift manifest " \
                     "means Swift ran, so the fan-in must use the full check."
    end
  end

  if !missing.empty? && !partial && !swift_skipped
    raise Failure, "missing manifest(s) for: #{missing.join(', ')}. Every runner must report " \
                   "before an all-seven claim can be made; a missing manifest is not a runner that " \
                   "executed everything. (Swift is macOS-only — use --partial for a run that " \
                   "cannot produce all seven.)"
  end

  # BEFORE the partial branch, deliberately. Roster drift is checkable against
  # whatever manifests exist: "does the roster's line for Ruby match what Ruby
  # reported" needs Ruby's manifest and nothing else. Placing it after the
  # partial return meant the normal Linux `make check` path — which always
  # passes --partial, because Swift's manifest is macOS-only — never checked the
  # roster at all, so a stale Go or Ruby line passed locally and only the CI
  # fan-in could catch it. Both bots found that.
  #
  # Partial input relaxes exactly one thing, the all-seven overlap verdict below,
  # because that is the only claim needing every runner. A runner that did not
  # report simply is not compared; its roster section is neither confirmed nor
  # contradicted.
  roster_errors = check_roster(manifests, roster)
  unless roster_errors.empty?
    roster_errors.each { |e| warn "FAIL: #{e}" }
    warn "      SPEC section 19's Zero-Skip roster claims to enumerate every skip verbatim from " \
         "the runners' skip mechanisms (#736). Nothing derives it from the runners, so it drifts " \
         "the moment a skip is added or closed without editing #{ZeroSkipRoster::RELATIVE_PATH}."
    return 1
  end

  # name => the runners that did NOT execute it
  by_case = Hash.new { |h, k| h[k] = [] }
  manifests.each do |m|
    m.excluded.each_key { |id| by_case[id] << m.runner }
  end

  everywhere = by_case.select { |_, runners| runners.sort == present }

  # `--partial` is a statement about the INPUT, not a licence to soften the
  # verdict. When every expected runner reported anyway — a macOS developer
  # passing the flag out of habit, or a CI step that keeps it for safety —
  # "excluded by all present runners" IS the all-seven claim, and downgrading it
  # to a warning would let the one state this gate exists to reject exit 0.
  # Partial handling applies only when a manifest is genuinely absent.
  partial &&= !missing.empty?

  if partial
    puts "==> Fixture execution (partial: #{present.length} of #{EXPECTED_RUNNERS.length} runners — " \
         "#{missing.join(', ')} did not report)"
    everywhere.each do |id, runners|
      warn "WARN: #{id.join(' / ').inspect} is excluded by all #{runners.length} reporting runner(s) " \
           "(#{runners.join(', ')}); #{missing.join(', ')} unknown. Not a failure — " \
           "#{missing.length == 1 ? 'that runner' : 'those runners'} may execute it. Re-run on a " \
           "host that can produce every manifest to settle it."
    end
    puts "    #{manifests.first.total} non-live case(s); #{everywhere.length} excluded by every " \
         "reporting runner"
    return 0
  end

  unless everywhere.empty?
    everywhere.each do |id, runners|
      warn(if swift_skipped
             "FAIL: #{id.join(' / ').inspect} is excluded by all #{runners.length} reporting runners, " \
             "and Swift was skipped by its path filter, so nothing shows it executes. Run Swift " \
             "Tests on this pull request (touch the filter's inputs) to settle it."
           else
             "FAIL: #{id.join(' / ').inspect} is excluded by ALL #{runners.length} runners — it is a " \
             "fixture case executed by nothing, which no single runner's census can see."
           end)
      manifests.each do |m|
        reason = m.excluded[id]
        warn "        #{m.runner}: #{reason.empty? ? '(no reason recorded)' : reason}"
      end
    end
    return 1
  end

  overlap = by_case.values.map(&:length).max || 0
  puts "==> Fixture execution: #{manifests.first.total} non-live case(s) across " \
       "#{present.length} runners; none excluded everywhere (maximum overlap #{overlap} of " \
       "#{EXPECTED_RUNNERS.length})#{swift_skipped ? '; Swift skipped by its path filter' : ''}"
  0
end

if __FILE__ == $PROGRAM_NAME
  partial = false
  swift_skipped = false
  OptionParser.new do |o|
    o.banner = "Usage: check-fixture-execution.rb [--partial | --swift-skipped]"
    o.on("--partial", "Accept fewer than seven manifests; report all-visible overlap as a warning") do
      partial = true
    end
    o.on("--swift-skipped", "Swift Tests was path-filtered out: require the other six and fail " \
                            "on any case all six exclude") do
      swift_skipped = true
    end
  end.parse!

  begin
    exit run(partial: partial, swift_skipped: swift_skipped)
  rescue Failure => e
    warn "FAIL: #{e.message}"
    exit 1
  end
end
