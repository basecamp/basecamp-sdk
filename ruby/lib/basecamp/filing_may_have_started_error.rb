# frozen_string_literal: true

module Basecamp
  # The start of a move or copy failed without Basecamp refusing it, such as a
  # 5xx, a dropped connection, or a 409 or 410 about its Idempotency-Key (an
  # earlier request under that key may have filed). It may have been filed, and
  # each new copy makes another, so look before trying again.
  class FilingMayHaveStartedError < FilingError
    KIND = "filing_may_have_started"
  end
end
