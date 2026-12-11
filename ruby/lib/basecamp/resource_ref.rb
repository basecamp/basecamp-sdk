# frozen_string_literal: true

module Basecamp
  # A modeled read a URL addresses, and the ids it takes (SPEC.md §25
  # "Result"). It is the address the URL spells, not a promise that the record
  # exists: the read finds out.
  #
  # +params+ are keyed by the keyword the generated read method takes, so they
  # splat straight into it:
  #
  #   ref.kind       # => :todo
  #   ref.operation  # => "GetTodo"
  #   ref.params     # => { todo_id: 1069 }
  #   account.todos.get(**ref.params)
  #
  # @!attribute [r] kind
  #   @return [Symbol] one of {ResourceRoutes::KINDS}, e.g. +:campfire_line+
  # @!attribute [r] operation
  #   @return [String] the generated operation's id, e.g. "GetCampfireLine"
  # @!attribute [r] bucket_id
  #   @return [Integer, nil] the project the URL is scoped by
  #     (+buckets/{bucketId}/...+), nil when it names none. A Project's own id
  #     is its +project_id+ param.
  # @!attribute [r] params
  #   @return [Hash{Symbol => Integer, String}] the operation's path labels
  #     other than the account, in the operation's order (frozen). Ids are
  #     Integers from 1 to 2**53 - 1; the one date label (+date+, of
  #     GetScheduleEntryOccurrence) is a "YYYY-MM-DD" String.
  # @!attribute [r] anchor
  #   @return [Integer, nil] the recording the page was opened scrolled to
  #     (+#__recording_<id>+): an unverified focus id of unknown kind, which
  #     +account.recordings.get(recording_id: ref.anchor)+ reads
  # @!attribute [r] has_unapplied_query
  #   @return [Boolean] true when the URL carried a non-empty query and the read
  #     is one a query may filter or page (an account page or a listing): the
  #     reference names the read unfiltered, so a caller that cannot apply the
  #     query itself should open the URL instead (SPEC.md §25 "Unapplied
  #     queries"). The query itself is not carried.
  ResourceRef = Data.define(:kind, :operation, :bucket_id, :params, :anchor, :has_unapplied_query) do
    def initialize(kind:, operation:, params:, bucket_id: nil, anchor: nil, has_unapplied_query: false)
      super(
        kind: kind, operation: operation.dup.freeze, bucket_id: bucket_id, params: params.dup.freeze, anchor: anchor,
        has_unapplied_query: has_unapplied_query
      )
    end

    alias_method :has_unapplied_query?, :has_unapplied_query

    # The five members an array pattern matched before has_unapplied_query
    # was added, so +in ResourceRef[:todo, _, _, _, _]+ keeps matching; read
    # the flag by name (+in { has_unapplied_query: true }+).
    def deconstruct
      [ kind, operation, bucket_id, params, anchor ]
    end

    # @param key [Symbol] a param's keyword, e.g. +:todo_id+
    # @return [Integer, String, nil]
    def [](key)
      params[key]
    end
  end
end
