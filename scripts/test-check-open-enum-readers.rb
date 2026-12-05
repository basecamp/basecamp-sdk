#!/usr/bin/env ruby
# frozen_string_literal: true

# scripts/check-open-enum-readers.rb refuses each failure it exists for.

require "fileutils"
require "json"
require "open3"
require "tmpdir"

CHECK = File.expand_path("check-open-enum-readers.rb", __dir__)
failures = []

def tree(dir, readers:, entry_points:, files:)
  FileUtils.mkdir_p(File.join(dir, "openapi-consumers"))
  File.write(File.join(dir, "openapi-consumers/open-enum-readers.json"),
             JSON.generate("readers" => readers, "entryPoints" => entry_points))
  files.each do |path, body|
    FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
    File.write(File.join(dir, path), body)
  end
  system("git", "init", "-q", dir, exception: true) # the checker reads through git grep
end

def run(dir)
  Open3.capture3("ruby", CHECK, "--root", dir)
end

cases = {
  "a clean tree passes" => [{ "gen.py" => "collapse" }, { "main.py" => "collapse_open_enums" },
                            { "gen.py" => "values = schema[\"enum\"]\n", "main.py" => "collapse_open_enums(x)\n" }, nil],
  "an unlisted reader fails" => [{}, {}, { "new.rb" => "schema['enum']\n" }, "new.rb reads an `enum` key and is not in"],
  "a key? reader fails" => [{}, {}, { "gen.rb" => "schema.key?('enum')\n" }, "gen.rb reads an `enum` key and is not in"],
  "a Kotlin getValue reader fails" => [{}, {}, { "Gen.kt" => "s.getValue(\"enum\")\n" }, "Gen.kt reads an `enum` key"],
  "generated Swift is not a reader" => [{}, {}, { "swift/Sources/Basecamp/Generated/X.swift" => "x.enum\n" }, nil],
  "a stale entry fails" => [{ "gone.py" => "downstream" }, {}, { "gone.py" => "print(1)\n" }, "no longer reads"],
  "an unknown kind fails" => [{ "gen.py" => "trusted" }, {}, { "gen.py" => "s.enum\n" }, "unknown kind"],
  "an entry point without its collapse fails" => [{}, { "main.kt" => "collapseOpenEnums" }, { "main.kt" => "parse(x)\n" },
                                                  "no longer names collapseOpenEnums"],
}

cases.each do |name, (readers, entry_points, files, expected)|
  Dir.mktmpdir do |dir|
    tree(dir, readers: readers, entry_points: entry_points, files: files)
    _out, err, status = run(dir)
    if expected.nil?
      failures << "#{name}: expected pass, got #{err}" unless status.success?
    elsif status.success? || !err.include?(expected)
      failures << "#{name}: expected failure mentioning #{expected.inspect}, got #{status.exitstatus}: #{err}"
    end
  end
end

if failures.empty?
  puts "check-open-enum-readers: #{cases.length} cases pass"
else
  failures.each { |f| warn "FAIL: #{f}" }
  exit 1
end
