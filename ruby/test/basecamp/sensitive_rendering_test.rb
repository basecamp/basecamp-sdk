# frozen_string_literal: true

# SPEC.md section 9 "Bearer Members Render Redacted".
#
# Operations answer Hashes, and a Hash's inspect shows every value: Ruby has no
# way to redact one member of a plain Hash without changing what the operation
# returns. What the SDK itself renders is held here: the Basecamp::Types
# classes' inspect, and what its hooks and LoggerHooks are handed, which never
# carries a bearer value.

require "test_helper"
require "logger"
require "pp"
require "stringio"

class SensitiveRenderingTest < Minitest::Test
  include TestHelper

  OPENAPI = JSON.parse(File.read(File.expand_path("../../../openapi.json", __dir__), encoding: "UTF-8"))

  # schema name => the JSON names of its members whose x-basecamp-sensitive
  # says bearer, the predicate every SDK's rendering keys on.
  def redacted_members
    OPENAPI.dig("components", "schemas").filter_map do |name, schema|
      members = (schema["properties"] || {}).select { |_, ps| ps.dig("x-basecamp-sensitive", "bearer") == true }.keys
      [ name, members ] unless members.empty?
    end.to_h
  end

  def test_every_types_class_with_a_redacted_member_inspects_it_redacted
    checked = 0
    redacted_members.each do |name, members|
      next unless Basecamp::Types.const_defined?(name, false)

      data = members.to_h { |m| [ m, "canary-#{name}-#{m}-7f3a" ] }
      value = Basecamp::Types.const_get(name).new(data)
      [ value.inspect, value.pretty_inspect, [ value ].inspect, { "k" => value }.inspect ].each do |text|
        members.each { |m| assert_not_includes text, data[m], "#{name}##{m} renders in #{text}" }
        assert_includes text, "[REDACTED]"
      end
      members.each { |m| assert_equal data[m], value.to_h[m], "#{name}##{m} lost its value" }
      checked += 1
    end
    assert_operator checked, :>=, 1
  end

  def test_a_device_inspects_its_token_redacted_and_the_rest_as_is
    device = Basecamp::Types::Device.new("id" => 1, "name" => "phone", "token" => "apns-7f3a", "uuid" => "u-1")

    assert_match(/token=\[REDACTED\]/, device.inspect)
    assert_includes device.inspect, 'name="phone"'
    assert_includes device.to_json, "apns-7f3a"
  end

  def test_a_nil_or_empty_redacted_member_inspects_as_itself
    assert_includes Basecamp::Types::Device.new("token" => nil).inspect, "token=nil"
    assert_includes Basecamp::Types::Device.new("token" => "").inspect, 'token=""'
  end

  # Only bearer members redact; a person's name and email are not (SPEC.md
  # section 9), so a nested person inspects as it did.
  def test_person_data_is_not_bearer_and_inspects_as_is
    notification = Basecamp::Types::Notification.new(
      "id" => 1, "creator" => { "id" => 2, "name" => "Annie Example", "email_address" => "annie@example.com" }
    )

    assert_includes notification.inspect, "Annie Example"
    assert_not_includes notification.inspect, "[REDACTED]"
  end

  # Every argument the SDK hands a hook, as a hook that logs it would render it.
  class RecordingHooks
    include Basecamp::Hooks

    attr_reader :lines

    def initialize = @lines = []
    def on_operation_start(info) = @lines << info.inspect
    def on_operation_end(info, result) = @lines << "#{info.inspect} #{result.inspect} #{chain(result.error)}"
    def on_request_start(info) = @lines << info.inspect
    def on_request_end(info, result) = @lines << "#{info.inspect} #{result.inspect} #{chain(result.error)}"
    def on_retry(info, attempt, error, delay) = @lines << "#{info.inspect} #{attempt} #{chain(error)} #{delay}"

    private

    def chain(error)
      return "" unless error

      [ error.inspect, error.message, chain(error.cause) ].join(" ")
    end
  end

  def test_hooks_and_logger_hooks_never_carry_a_bearer_value
    log = StringIO.new
    recording = RecordingHooks.new
    hooks = Basecamp::ChainHooks.new(recording, Basecamp::LoggerHooks.new(Logger.new(log)))
    account = create_account_client(account_id: "12345", hooks: hooks)
    device = { "id" => 1, "user_id" => 2, "name" => "phone", "token" => "apns-7f3a-secret", "platform" => "ios",
               "uuid" => "u-1", "created_at" => "2026-12-11T00:00:00Z", "updated_at" => "2026-12-11T00:00:00Z" }
    stub_request(:post, "#{BASE_URL}/12345/internal/devices.json")
      .to_return(status: 200, body: device.to_json, headers: { "Content-Type" => "application/json" })
    stub_request(:put, "#{BASE_URL}/12345/internal/devices/1.json")
      .to_return(status: 422, body: { error: "Validation failed", device: { token: "apns-7f3a-secret" } }.to_json,
                 headers: { "Content-Type" => "application/json" })
    stub_request(:post, "#{BASE_URL}/12345/events/stream_ticket.json")
      .to_return(status: 200, body: { ticket: "tkt-7f3a-secret", expires_in: 120,
                                      url: "wss://example.com/cable?ticket=tkt-7f3a-secret" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    # Success: the token goes out in the request body and comes back in the response.
    account.internal.create_device(name: "phone", token: "apns-7f3a-secret", platform: "ios", uuid: "u-1")
    # Failure: a 422 whose body carries the token.
    rejected = assert_raises(Basecamp::Error) { account.internal.update_device(device_id: 1, token: "apns-7f3a-secret") }
    assert_equal 422, rejected.http_status
    # A stream ticket mint: the ticket and its URL come back in the response.
    account.event_feed.create_stream_ticket

    assert_not_empty log.string
    assert_operator recording.lines.size, :>=, 6
    [ log.string, *recording.lines ].each do |text|
      assert_not_includes text, "apns-7f3a-secret"
      assert_not_includes text, "tkt-7f3a-secret"
    end
  end
end
