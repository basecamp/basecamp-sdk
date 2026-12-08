#!/usr/bin/env ruby
# frozen_string_literal: true

# Drive scripts/check-resource-routes.rb from outside. The live run only sees the
# valid inputs, so nothing else proves the gate rejects anything. Each case breaks
# one invariant on a copy of openapi.json (or the allowlist), regenerates the
# table from that copy so freshness holds, and asserts the gate fails naming it.

require 'json'
require 'open3'
require 'tmpdir'
require 'yaml'

ROOT = File.expand_path('..', __dir__)
CHECK = File.join(ROOT, 'scripts', 'check-resource-routes.rb')
GENERATE = File.join(ROOT, 'scripts', 'generate-resource-routes')

def route_of(openapi, operation_id)
  openapi['paths'].each_value do |item|
    item.each_value do |op|
      return op['x-basecamp-resource-route'] if op.is_a?(Hash) && op['operationId'] == operation_id
    end
  end
  abort "no operation #{operation_id}"
end

def run_case(name, expect, allowlist: nil)
  Dir.mktmpdir do |dir|
    openapi = JSON.parse(File.read(File.join(ROOT, 'openapi.json')))
    yield openapi if block_given?
    openapi_path = File.join(dir, 'openapi.json')
    table_path = File.join(dir, 'resource-routes.json')
    File.write(openapi_path, JSON.generate(openapi))
    _o, e, s = Open3.capture3('ruby', GENERATE, openapi_path, table_path, File.join(dir, 'gen.go'))
    abort "#{name}: generator failed: #{e}" unless s.success?
    env = {}
    if allowlist
      path = File.join(dir, 'allowlist.yml')
      File.write(path, allowlist.to_yaml)
      env['RESOURCE_ROUTE_ALLOWLIST'] = path
    end
    out, status = Open3.capture2e(env, 'ruby', CHECK, openapi_path, table_path)
    if status.success? || !out.include?(expect)
      warn "FAIL #{name}: wanted a failure naming #{expect.inspect}, got:\n#{out}"
      false
    else
      true
    end
  end
end

allow = YAML.safe_load(File.read(File.join(ROOT, 'spec', 'resource-route-allowlist.yml')))
results = []
results << run_case('two paths match one URL', 'can match the same URL path') do |o|
  route_of(o, 'GetMessage')['paths'] << 'buckets/{bucketId}/todos/{messageId}'
end
results << run_case('a path lacks a label', "lacks the operation's labels") do |o|
  route_of(o, 'GetCampfireLine')['paths'] << 'buckets/{bucketId}/lines/{lineId}'
end
results << run_case('a path swaps two ids', 'in another order') do |o|
  route_of(o, 'GetCampfireLine')['paths'] = ['buckets/{bucketId}/chats/{lineId}/lines/{campfireId}']
end
results << run_case('a path swaps the bucket and an id', 'in another order') do |o|
  route_of(o, 'GetTodo')['paths'] = ['buckets/{todoId}/todos/{bucketId}']
end
results << run_case('a path has a foreign label', 'has labels the operation does not take') do |o|
  route_of(o, 'GetTodo')['paths'] << 'buckets/{bucketId}/todos/{todoId}/x/{otherId}'
end
results << run_case('a kind declared twice', 'is declared more than once') do |o|
  route_of(o, 'GetMessage')['kind'] = 'Todo'
end
results << run_case('an undocumented path', 'is not a GET route bc3 documents') do |o|
  route_of(o, 'GetTodo')['paths'] << 'buckets/{bucketId}/to_dos/{todoId}'
end
results << run_case('a stale allowlist entry', 'remove it', allowlist: allow.merge('paths' => allow['paths'].merge('buckets/{bucketId}/nope/{id}' => { 'draw' => 'x', 'why' => 'y' })))
results << run_case('an allowlist read at another revision', 're-read each draw', allowlist: allow.merge('revision' => '0' * 40))
results << run_case('a path with .json', 'no .json') do |o|
  route_of(o, 'GetTodo')['paths'] << 'buckets/{bucketId}/todos/{todoId}.json'
end

if results.all?
  puts "check-resource-routes self-test: #{results.size} cases rejected as expected"
else
  exit 1
end
