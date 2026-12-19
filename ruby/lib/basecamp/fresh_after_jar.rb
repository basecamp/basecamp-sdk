# frozen_string_literal: true

module Basecamp
  # The client's read-your-writes tokens (SPEC §13 "Read-Your-Writes Tokens").
  #
  # A write the server committed answers with a +Fresh-After+ token; the SDK
  # keeps it here for 15 seconds and sends the live tokens on every GET the
  # client makes, so a replica that has not applied the write yet is not
  # what answers the read. The token is opaque: stored and sent back, never
  # parsed or compared but for equality.
  #
  # One jar per {Client}, shared by every {AccountClient} it hands out. Safe
  # from concurrent threads. In memory only: a token lives 15 seconds, so
  # there is nothing worth persisting.
  #
  # The handle ({Client#fresh_after}) is for traffic the SDK does not send: a
  # token handed to a WebView, or carried by a CLI across processes.
  #
  # @example Carry a write's token to another process
  #   client.fresh_after.tokens          # => ["v1.abc"]
  #   other_client.fresh_after.absorb("v1.abc")
  class FreshAfterJar
    # Seconds an entry stays live after it arrived (FRESH_AFTER_TTL).
    TTL = 15
    # Entries held, and the most a read carries (FRESH_AFTER_MAX_TOKENS).
    MAX_TOKENS = 4
    # The longest token captured or absorbed (FRESH_AFTER_MAX_TOKEN_LENGTH).
    MAX_TOKEN_LENGTH = 512
    # The longest request Fresh-After sent; the oldest tokens are left off
    # until the rest fit (FRESH_AFTER_MAX_HEADER_BYTES).
    MAX_HEADER_BYTES = 2048
    # A whole response value that is one token. Anything else (a list, a
    # parameter, empty, over-long) is not captured.
    TOKEN = /\A[A-Za-z0-9._-]{1,#{MAX_TOKEN_LENGTH}}\z/

    Entry = Data.define(:token, :received_at)
    private_constant :Entry

    # @param clock [#call] monotonic seconds; injectable for tests
    def initialize(clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @clock = clock
      @entries = []
      @mutex = Mutex.new
    end

    # The live tokens, oldest first.
    # @return [Array<String>]
    def tokens
      @mutex.synchronize { live_entries.map(&:token) }
    end

    # Adds a token received elsewhere, as if it arrived now.
    # @param token [String]
    # @return [void]
    # @raise [UsageError] when the value is not one token
    def absorb(token)
      unless FreshAfterJar.token?(token)
        raise UsageError.new("Fresh-After token must be 1 to #{MAX_TOKEN_LENGTH} characters of [A-Za-z0-9._-]")
      end

      @mutex.synchronize { add(token) }
      nil
    end

    # Drops every entry.
    # @return [void]
    def clear
      @mutex.synchronize { @entries.clear }
      nil
    end

    # Whether a value is exactly one token.
    # @api private
    def self.token?(value)
      value.is_a?(String) && value.match?(TOKEN)
    end

    # What a read sends: the live tokens, oldest first, joined by ", ",
    # leaving off the oldest until the value fits MAX_HEADER_BYTES.
    # @api private
    # @return [Array(String, Array<String>)] the header value and the tokens it
    #   carries, or nil when no entry is live
    def outgoing
      carried = tokens
      carried = carried.drop(1) while carried.any? && carried.join(", ").bytesize > MAX_HEADER_BYTES
      carried.empty? ? nil : [ carried.join(", "), carried ]
    end

    # Captures a response's Fresh-After (SPEC §13 "Capture"). A value that is
    # not one token changes nothing. A newer token never replaces an older
    # one: a token names only the writes its minting primary had made, so
    # after a failover it need not cover a write an older token names.
    # @api private
    # @param value [String, nil] the response header
    # @return [void]
    def capture(value)
      @mutex.synchronize { add(value) } if FreshAfterJar.token?(value)
      nil
    end

    # Drops the entries holding these tokens: a read that carried them was
    # answered Freshness: invalid.
    # @api private
    # @param carried [Array<String>]
    # @return [void]
    def drop(carried)
      @mutex.synchronize { @entries.reject! { |entry| carried.include?(entry.token) } } if carried.any?
      nil
    end

    private

    def add(token)
      @entries.reject! { |entry| entry.token == token }
      @entries << Entry.new(token: token, received_at: @clock.call)
      @entries.shift while @entries.size > MAX_TOKENS
    end

    # Expired entries are dropped as they are found.
    def live_entries
      now = @clock.call
      @entries.reject! { |entry| now - entry.received_at >= TTL }
      @entries
    end
  end
end
