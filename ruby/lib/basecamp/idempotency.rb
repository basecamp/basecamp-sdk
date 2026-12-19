# frozen_string_literal: true

require "net/http"
require "securerandom"

module Basecamp
  # SPEC §13 "Idempotency Keys".
  #
  # Every call of a generated POST operation that is not idempotent carries an
  # Idempotency-Key: the caller's, sent as given, or a UUIDv7 minted at the
  # call's first send. The client learns from its API origin's responses
  # whether that origin honours keys, and while it does, such a create retries
  # under its declared retry block (SPEC §7 Gate 2), every attempt carrying
  # the call's one key. While the client does not know yet, a create that
  # fails ambiguously sends one GetMyProfile to find out.
  # @api private
  module Idempotency
    # Refusal codes a server that honours keys answers with (SPEC §13
    # "Refusals"), read from the error body's top-level "code".
    IN_PROGRESS = "idempotency_in_progress"
    OUTCOME_UNKNOWN = "idempotency_outcome_unknown"
    UNREPLAYABLE = "idempotency_unreplayable"
    KEY_EXPIRED = "idempotency_key_expired"
    UNSUPPORTED = "idempotency_unsupported"

    # What a transport error wraps when the request never left: the
    # connection was refused, the host unreachable, its name unresolved, or
    # the connect timed out. Anything else may have been sent.
    UNSENT = [
      Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, Errno::EADDRNOTAVAIL, SocketError,
      Net::OpenTimeout
    ].freeze

    # Fiber-local marker for the probe's own request (see {.probing}).
    PROBE = :__basecamp_idempotency_probe

    module_function

    # A lowercase version 7 UUID (RFC 9562) as a structured-field string, the
    # UUID between double quotes: the first 48 bits are +now+ in Unix
    # milliseconds, then the version, 12 random bits, the variant and 62 more
    # random bits.
    # @param now [Time] when the key is minted
    # @param random [#bytes] the source of the random bits
    # @return [String]
    def mint(now: Time.now, random: SecureRandom)
      ms = (now.to_r * 1000).floor
      bytes = [ ms >> 16, ms & 0xFFFF ].pack("Nn").bytes + random.bytes(10).bytes
      bytes[6] = (bytes[6] & 0x0F) | 0x70
      bytes[8] = (bytes[8] & 0x3F) | 0x80
      hex = bytes.pack("C*").unpack1("H*")
      %("#{hex[0, 8]}-#{hex[8, 4]}-#{hex[12, 4]}-#{hex[16, 4]}-#{hex[20, 12]}")
    end

    # The top-level "code" string of an error body (SPEC §6), or nil when
    # there is none. Bounded as the message and hint are.
    # @param body [String, nil]
    # @return [String, nil]
    def error_code(body)
      if body.is_a?(String) && !body.empty?
        Security.check_body_size!(body, Security::MAX_ERROR_BODY_BYTES, "Error")
        data = JSON.parse(body)
        code = data.is_a?(Hash) ? data["code"] : nil
        code.is_a?(String) ? code : nil
      end
    rescue JSON::ParserError, ApiError
      nil
    end

    # Whether response headers carry Idempotency-Key-Honored: ?1, the
    # structured-field true, once.
    # @param headers [Faraday::Utils::Headers]
    # @return [Boolean]
    def advertised?(headers)
      headers["Idempotency-Key-Honored"].to_s.strip == "?1"
    end

    # Whether a Faraday transport error says the request never left.
    # @param exception [Faraday::Error]
    # @return [Boolean]
    def unsent?(exception)
      wrapped = exception.respond_to?(:wrapped_exception) ? exception.wrapped_exception : nil
      exception.is_a?(Faraday::ConnectionFailed) && UNSENT.any? { |klass| wrapped.is_a?(klass) }
    end

    # Runs the block as the probe: {Http#begin_call} reads the marker and
    # builds a call that attaches nothing, captures no token, observes only
    # support, and goes once.
    def probing
      previous = Thread.current[PROBE]
      Thread.current[PROBE] = true
      yield
    ensure
      Thread.current[PROBE] = previous
    end

    # @return [Boolean] whether the current fiber is sending the probe
    def probing?
      Thread.current[PROBE] == true
    end

    # What a client knows about its API origin's handling of
    # Idempotency-Key: unknown until a response says, for the client's
    # lifetime, shared by its account clients, never persisted.
    # @api private
    class Support
      def initialize
        @state = :unknown
      end

      # @return [Symbol] :unknown, :honoured or :not_honoured
      attr_reader :state

      def unknown?
        @state == :unknown
      end

      def honoured?
        @state == :honoured
      end

      # Reads one API-origin response: Idempotency-Key-Honored: ?1, at any
      # status, makes the origin honoured; a 2xx without it makes it not
      # honoured. Nothing else changes it. A 2xx an app executor's cache made
      # of a 304 (+revalidated+) is read as the 304 it was.
      # @param status [Integer, nil]
      # @param headers [Faraday::Utils::Headers]
      # @param revalidated [Boolean]
      def observe(status, headers, revalidated: false)
        if Idempotency.advertised?(headers)
          @state = :honoured
        elsif status.is_a?(Integer) && status.between?(200, 299) && !revalidated
          @state = :not_honoured
        end
      end
    end
  end
end
