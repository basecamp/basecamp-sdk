#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/check-internal-visibility: the real inputs pass, and each
# way an internal operation could leak onto a public surface fails by name.
# Every case mutates a COPY of the committed openapi.json or go/pkg/basecamp, so
# the gate is exercised against the shapes it actually reads.

require 'fileutils'
require 'json'
require 'open3'
require 'tmpdir'

ROOT = File.expand_path('..', __dir__)
GATE = File.join(ROOT, 'scripts/check-internal-visibility')
SPEC = JSON.parse(File.read(File.join(ROOT, 'openapi.json'), encoding: 'UTF-8'))
GO_DIR = File.join(ROOT, 'go/pkg/basecamp')
FAILURES = []

def find_op(spec, id)
  spec['paths'].each_value do |item|
    item.each_value { |op| return op if op.is_a?(Hash) && op['operationId'] == id }
  end
  raise "no operation #{id} in openapi.json"
end

def run_gate(spec: nil, go: nil)
  Dir.mktmpdir('internal-visibility') do |dir|
    spec_path = File.join(dir, 'openapi.json')
    File.write(spec_path, JSON.generate(spec || SPEC))
    go_dir = File.join(dir, 'go')
    FileUtils.mkdir_p(go_dir)
    Dir.glob(File.join(GO_DIR, '*.go')).reject { |f| f.end_with?('_test.go') }.each do |f|
      FileUtils.cp(f, go_dir)
    end
    go&.call(go_dir)
    out, status = Open3.capture2e({ 'OPENAPI_JSON' => spec_path, 'GO_SERVICE_DIR' => go_dir }, 'ruby', GATE)
    [status.exitstatus, out]
  end
end

def expect(name, want_ok, *phrases)
  status, out = yield
  ok = want_ok ? status.zero? : (status != 0 && phrases.all? { |p| out.include?(p) })
  puts "  #{ok ? 'PASS' : 'FAIL'}  #{name}"
  FAILURES << "#{name}: exit #{status}\n#{out}" unless ok
end

def mutate
  spec = JSON.parse(JSON.generate(SPEC))
  yield spec
  spec
end

def edit_go(file, from, to)
  lambda do |dir|
    path = File.join(dir, file)
    text = File.read(path, encoding: 'UTF-8')
    raise "anchor not found in #{file}: #{from}" unless text.include?(from)

    File.write(path, text.sub(from, to))
  end
end

puts '==> check-internal-visibility self-test'

expect('positive control: the committed spec and Go wrappers pass', true) { run_gate }

expect('a public operation marked internal but tagged elsewhere', false, 'GetProject', 'is marked internal') do
  run_gate(spec: mutate { |s| find_op(s, 'GetProject')['x-basecamp-visibility'] = 'internal' })
end

expect('an internal operation that lost its mark', false, 'GetNavigationPings', 'not marked') do
  run_gate(spec: mutate { |s| find_op(s, 'GetNavigationPings').delete('x-basecamp-visibility') })
end

expect('a visibility value other than "internal"', false, 'GetNavigationPings', 'must be "internal"') do
  run_gate(spec: mutate { |s| find_op(s, 'GetNavigationPings')['x-basecamp-visibility'] = 'Internal' })
end

expect('an internal operation carrying a second tag', false, 'GetNavigationPings', 'tagged') do
  run_gate(spec: mutate { |s| find_op(s, 'GetNavigationPings')['tags'] = %w[Internal Pings] })
end

expect('a public Go service calling an internal operation', false, 'GetNavigationPings', 'pings.go') do
  run_gate(go: edit_go('pings.go', 'gen.ListPingsWithResponse(', 'gen.GetNavigationPingsWithResponse('))
end

expect('a public Go service calling an internal operation without WithResponse', false, 'GetNavigationPings', 'pings.go') do
  run_gate(go: edit_go('pings.go', 'gen.ListPingsWithResponse(', 'gen.GetNavigationPings('))
end

expect('a public Go service building an internal request', false, 'GetNavigationPings', 'pings.go') do
  run_gate(go: edit_go('pings.go', 'gen.ListPingsWithResponse(', 'generated.NewGetNavigationPingsRequest('))
end

expect('internal.go calling a public operation', false, 'ListPings', 'not an internal operation') do
  run_gate(go: edit_go('internal.go', 'gen.GetNavigationAssignmentsWithResponse(', 'gen.ListPingsWithResponse('))
end

expect('an internal operation with no wrapper in internal.go', false, 'GetNavigationAssignments', 'no Go wrapper') do
  run_gate(go: edit_go('internal.go', 'gen.GetNavigationAssignmentsWithResponse(', 'gen.GetNavigationPingsWithResponse('))
end

expect('an internal operation wrapped on a public receiver in internal.go', false, 'ProjectsService) NavigationAssignments', 'outside an InternalService method') do
  run_gate(go: edit_go('internal.go', 'func (s *InternalService) NavigationAssignments(', 'func (s *ProjectsService) NavigationAssignments('))
end

expect('an InternalService method without the notice', false, 'NavigationPings', 'notice') do
  run_gate(go: edit_go('internal.go', "// Internal: first-party clients only (Basecamp's own apps and CLI); personal\n" \
                                      "// access tokens and other OAuth clients are refused (404). Unstable: may\n" \
                                      "// change or disappear without a major version.\nfunc (s *InternalService) NavigationPings(",
                       'func (s *InternalService) NavigationPings('))
end

expect('an InternalService method without the notice under another receiver name', false, 'NavigationPings', 'notice') do
  run_gate(go: edit_go('internal.go', "// Internal: first-party clients only (Basecamp's own apps and CLI); personal\n" \
                                      "// access tokens and other OAuth clients are refused (404). Unstable: may\n" \
                                      "// change or disappear without a major version.\nfunc (s *InternalService) NavigationPings(",
                       'func (svc *InternalService) NavigationPings('))
end

expect('no AccountClient.Internal() accessor', false, 'Internal() accessor') do
  run_gate(go: edit_go('client.go', 'func (ac *AccountClient) Internal() *InternalService', 'func (ac *AccountClient) internalService() *InternalService'))
end

if FAILURES.empty?
  puts '==> check-internal-visibility self-test passed'
  exit 0
end
FAILURES.each { |f| warn "  - #{f}" }
exit 1
