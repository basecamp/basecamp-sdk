# frozen_string_literal: true

module Basecamp
  module Services
    # A compact projection of one recording, resolved from the pointer an
    # account event feed row or a webhook carries — bucket id, recording id, and
    # the event type or recording type — through the typed read that type names.
    # Prepended onto the generated {RecordingsService} (see the +on_load+ hook in
    # +basecamp.rb+).
    #
    # It exists for consumers that must decide something about a recording
    # without paying for its full payload: an agent connector's admission step,
    # an MCP tool answering "what is this?".
    #
    # The pointer already names the type, so #get, the read for an id whose type
    # is unknown, is not needed here; the type is the routing key:
    # +comment.created+ reads a comment, +card.created+ reads a card, and so on —
    # one typed read per type. Chat lines are the exception, because their read
    # needs the Campfire id and the pointer does not carry it; {#summarize}
    # discovers the Campfire first (see the Campfire discovery section below).
    #
    # This is hand-written composition over the generated services (AGENTS.md;
    # SPEC.md section 18, Appendix F). It makes no wire request of its own, and
    # it mints no operation identity: hooks see the constituent reads under their
    # own names (SPEC.md section 18 rule 3), so a +summarize+ of a comment shows
    # up as +comments.get+ and nothing else.
    module RecordingsExtensions
      # Maps the subject of an account event feed type — everything before its
      # final "." — to a read. This is the feed's catalog (bc3
      # +Event::EventType+) minus +boost+, which names no recording type and is
      # refused explicitly rather than left to fall through as unknown.
      EVENT_SUBJECTS = {
        "comment" => :comment,
        "message" => :message,
        "todo" => :todo,
        "card" => :card,
        "chat.line" => :chat_line
      }.freeze

      # Chat line subtypes (+Chat::Lines::Text+, +::RichText+, +::Code+,
      # +::Upload+, +::Integration+) all read through the same route, so they are
      # matched by prefix rather than listed.
      CHAT_LINE_TYPE_PREFIX = "Chat::Lines::"

      # What a malformed field was being read FOR. Two sites, two hints: a hint
      # that sends the reader to the wrong half of the composite is worse than a
      # shorter one.
      RECORDING_HINT =
        "The recording summary reads this field to decide what the recording is and which " \
        "project it belongs to, so a value of the wrong type cannot be used."

      ROOM_URL_CAMPFIRE = %r{/chats/([0-9]+)(?:\.json)?\z}

      DISCOVERY_HINT =
        "The recording summary reads this field to decide which Campfires a chat line could " \
        "be in, so a value of the wrong type cannot be used."

      # The fields of a nested member the reference types, by the model it
      # decodes into. See #read_member_fields for why these are transcribed from
      # +generated+ rather than from the hand-written wrapper types, and for
      # what deliberately stays out of them.
      #
      # +generated.Person+: every one of these is a +*string+ but +name+, which
      # is a plain +string+ — null is a no-op for both, so they take one rule.
      # +created_at+, +updated_at+ and +tombstoned_at+ are +*time.Time+ there; a non-string fails
      # on both sides and an unparseable string fails only there.
      # +system_label+ is deliberately ABSENT: the generated model has no such
      # field, so the reference ignores it as an unknown key.
      PERSON_STRING_FIELDS = %w[
        attachable_sgid avatar_url bio created_at email_address location
        name personable_type tagline time_zone title tombstoned_at updated_at
      ].freeze

      # +generated.PersonOutOfOffice+: three display strings.
      OUT_OF_OFFICE_STRING_FIELDS = %w[back_on_date end_date start_date].freeze

      # +generated.Person+'s +*bool+ fields.
      PERSON_BOOL_FIELDS = %w[
        admin can_access_hill_charts can_access_timesheet can_manage_people
        can_manage_projects can_ping client employee owner
      ].freeze

      # +generated.RecordingParent+ / +generated.TodoParent+. Their +bucket+ is
      # the difference between the two and is handled separately.
      PARENT_STRING_FIELDS = %w[title type url app_url].freeze

      # +generated.TodoBucket+ / +generated.RecordingBucket+.
      BUCKET_STRING_FIELDS = %w[name type app_url].freeze

      # Maps BC3's recording type strings to a read. It is the routing contract,
      # and it is a DELIBERATE set, not an exhaustive one: the recording types
      # the account event feed's trigger matrix names (comment, message, to-do,
      # card, chat line), plus the content and tool recordings a consumer
      # reasoning about those is likely to hold an id for.
      #
      # A type outside this set is +unknown_recording_type+ by design, whether or
      # not the SDK has an id-only read for it — timesheet entries and gauge
      # needles do, and are not routed; +Client::Reply+ and +Forward::Reply+
      # cannot be, since their reads need a parent id the pointer does not carry.
      # Widening the set is a product decision, not a gap: add the type here, its
      # projection in +read_summary+, a routing row in the native test, and a
      # case in +conformance/tests/recording_summary.json+, the fixture this
      # implements.
      RECORDING_TYPES = {
        "Comment" => :comment,
        "Message" => :message,
        "Todo" => :todo,
        "Kanban::Card" => :card,
        "Document" => :document,
        "Upload" => :upload,
        "Schedule::Entry" => :schedule_entry,
        "Question" => :question,
        "Question::Answer" => :question_answer,
        "Todolist" => :todolist,
        "Vault" => :vault,
        "Inbox::Forward" => :forward,
        "Client::Approval" => :client_approval,
        "Client::Correspondence" => :client_correspondence,
        "GoogleDocument" => :google_document,
        "CloudFile" => :cloud_file,
        "Kanban::Step" => :card_step,
        "Questionnaire" => :questionnaire,
        "Schedule" => :schedule,
        "Todoset" => :todoset,
        "Message::Board" => :message_board,
        "Kanban::Board" => :card_table,
        "Kanban::Column" => :card_column,
        "Inbox" => :inbox,
        "Chat::Transcript" => :campfire
      }.freeze

      # The chat line subtypes that carry rich text — the two that declare
      # +rich_text_attribute :content+ in BC3, and so the only two whose content
      # can hold a mention. A Text line's content is HTML-escaped on the way out
      # (+content_helper.rb+, +format_chat_line_with+), a Code line's is served
      # verbatim — a snippet that happens to contain a bc-attachment tag — and an
      # Upload line has no content.
      RICH_TEXT_CHAT_LINE_TYPES = [ "Chat::Lines::RichText", "Chat::Lines::Integration" ].freeze

      # Bounds how many Campfires one {#summarize} call tries, across both
      # discovery sources and the refresh. A project or a Ping has one
      # Campfire; a bucket past this bound is not a shape BC3 produces, and the
      # call reports {Basecamp::CampfireDiscoveryIncompleteError} rather than
      # calling the rest absent.
      MAX_CAMPFIRE_CANDIDATES = 50

      # Where #project leaves the validated bucket id for the cross-bucket
      # check, removed before the summary is returned. A symbol, so it cannot
      # collide with any string key the projection carries.
      BUCKET_ID_MEMO = :__validated_bucket_id

      # Starts a move once, as +move+ does, and waits for Basecamp to finish it,
      # polling +get_filing+ with backoff (SPEC.md Appendix F, Filing Waits).
      #
      # @param timeout [Numeric, nil] seconds to wait after the start; a minute
      #   when nil
      # @param request_options [Basecamp::RequestOptions, nil] reach the move and
      #   every poll (SPEC.md §18 rule 7)
      # @return [Hash] the completed filing; +destination_recording+ is the
      #   moved recording
      # @raise [Basecamp::FilingError] a subclass saying how far it got
      def move_and_wait(recording_id:, filing_destination_id: nil, destination_project_id: nil, parent_id: nil, timeout: nil, request_options: nil)
        FilingWait.run(
          start: -> { move(recording_id: recording_id, filing_destination_id: filing_destination_id, destination_project_id: destination_project_id, parent_id: parent_id, request_options: request_options) },
          get_filing: ->(id) { get_filing(filing_id: id, request_options: request_options) },
          timeout: timeout
        )
      end

      # Starts a copy once, as +copy+ does, and waits for Basecamp to finish it.
      # Only after a {Basecamp::FilingRefusedError} is copying again safe;
      # anything else may already have made a copy.
      #
      # @return [Hash] the completed filing; +destination_recording+ is the copy
      # @raise [Basecamp::FilingError] a subclass saying how far it got
      def copy_and_wait(recording_id:, filing_destination_id: nil, destination_project_id: nil, parent_id: nil, include_comments: nil, timeout: nil, request_options: nil)
        FilingWait.run(
          start: -> { copy(recording_id: recording_id, filing_destination_id: filing_destination_id, destination_project_id: destination_project_id, parent_id: parent_id, include_comments: include_comments, request_options: request_options) },
          get_filing: ->(id) { get_filing(filing_id: id, request_options: request_options) },
          timeout: timeout
        )
      end

      # Resolves a recording pointer into a compact projection through the typed
      # read its type names.
      #
      # The projection is a Hash with string keys: +id+, +status+, +type+,
      # +title+, +app_url+, +content+, +updated_at+ and +mentioned_person_ids+
      # always; +parent+, +bucket+, +creator+ and +assignees+ when the type has
      # them; +campfire_id+ for a chat line — the Campfire it was found under,
      # which is the reply destination for a chat trigger.
      #
      # @param bucket_id [Integer] the project the recording lives in. Required:
      #   it scopes the Campfire discovery for chat lines, and the read is
      #   checked against it so a pointer from one project can never resolve to a
      #   recording in another.
      # @param recording_id [Integer] the recording's id
      # @param event_type [String, nil] the account event feed type that named
      #   the recording — "comment.created", "card.assignment_changed",
      #   "chat.line.created". The segment before the action names the recording
      #   type. Used when +recording_type+ is empty.
      # @param recording_type [String, nil] the recording's own type as BC3
      #   spells it — "Comment", "Kanban::Card", "Chat::Lines::Text". When set it
      #   takes precedence over +event_type+, being the more exact of the two.
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13),
      #   passed to every generated read this makes: the typed read, and for a
      #   chat line the project, Ping, Campfire listing and line reads
      # @return [Hash] the projection
      # @raise [Basecamp::UsageError] when the pointer is incomplete
      # @raise [Basecamp::RecordingRoutingError] before any request, when the
      #   pointer names no routable type
      # @raise [Basecamp::UnresolvedRecordingError] when every visible Campfire
      #   answered 404 for a chat line
      # @raise [Basecamp::CampfireDiscoveryIncompleteError] when candidates were
      #   left unsearched
      # @raise [Basecamp::BucketMismatchError] when the read returned a recording
      #   from another bucket
      # @raise [Basecamp::ApiError] non-retryable, when a successful response
      #   carries a value the reference's decoder would have refused — a body
      #   that is not an object, a bucket that is not one, an id that is not an
      #   integer. Minted by this composite, not by the read.
      # @raise [Basecamp::Error] the read's own error otherwise — a 404 is a
      #   {Basecamp::NotFoundError}, as from the typed read itself
      def summarize(bucket_id:, recording_id:, event_type: nil, recording_type: nil, request_options: nil)
        bucket_id = Ids.integer(bucket_id, "bucket id")
        recording_id = Ids.integer(recording_id, "recording id")
        unless bucket_id.positive? && recording_id.positive?
          raise UsageError.new("bucket id and recording id are required")
        end

        kind = route_recording(event_type: event_type, recording_type: recording_type)
        summary = read_summary(kind, bucket_id: bucket_id, recording_id: recording_id, request_options: request_options)

        # UNREACHABLE TODAY, and deliberately kept. All 26 arms of #read_summary
        # go through #project exactly once, so the memo is always present and
        # this block never runs — a reviewer confirmed that by mutating it to
        # `{ 0 }` and finding both suites green. It is here because the failure
        # it guards is silent: a future route that builds a summary without
        # #project would otherwise read "no bucket" and skip the comparison
        # rather than fail. Stated as unreachable rather than tested, because a
        # test for it could only be written by reaching around the design.
        read_bucket_id = summary.delete(BUCKET_ID_MEMO) { raise unvalidated_summary }
        # NON-ZERO, not positive. The reference compares whenever its bucket id
        # is not the zero value, so a negative one is a mismatch there and was
        # returned as a match here — this is the one check standing between a
        # pointer and a recording in another project, and it was the only place
        # the earlier sweep of this same defect did not reach.
        if !read_bucket_id.zero? && read_bucket_id != bucket_id
          raise BucketMismatchError.new(
            bucket_id: bucket_id, actual_bucket_id: read_bucket_id, recording_id: recording_id
          )
        end

        summary
      end

      # The recording types {#summarize} routes by +recording_type+, sorted, with
      # the +Chat::Lines+ subtypes represented by their shared prefix. The set is
      # deliberate rather than exhaustive — see {RECORDING_TYPES} — and any other
      # type is +unknown_recording_type+ by design.
      #
      # @return [Array<String>]
      def summarizable_recording_types
        (RECORDING_TYPES.keys + [ "#{CHAT_LINE_TYPE_PREFIX}*" ]).sort
      end

      # The account event feed subjects {#summarize} routes by +event_type+ — an
      # event type is "<subject>.<action>", and any action on a listed subject
      # routes to that subject's read — sorted. "boost" is absent on purpose.
      #
      # @return [Array<String>]
      def summarizable_event_types
        EVENT_SUBJECTS.keys.map { |subject| "#{subject}.*" }.sort
      end

      private

      # The read's body, which has to be an object before a single field is read
      # off it.
      #
      # This is the guard one level up from the field checks, and it is the one
      # that matters most, because a String body does not fail — it PASSES. In
      # Ruby <tt>"scalar"["bucket"]</tt> is a substring search that quietly
      # answers nil, so the bucket reads as absent, the cross-bucket comparison
      # never runs, and a recording from another project is returned. That is
      # the same fail-open this composite has now produced from three
      # directions; the other two were a negative bucket id and a non-object
      # bucket. An Array or a number raises TypeError instead, and nil raises
      # NoMethodError — native exceptions out of a public method, where the
      # reference has a decode failure.
      #
      # NULL IS NOT MALFORMED, and the first version of this guard had that
      # wrong — it said the reference has a decode failure for nil, and the
      # reference has no such thing. Measured: json.Unmarshal of `null` into a
      # struct returns no error and leaves it zero, everywhere and at every
      # depth, so a null body is a zero-valued summary there. An empty object
      # is the same zero: every field reads as absent, and the bucket
      # comparison is skipped exactly as it is for a zero bucket id.
      def read_record(record)
        return record if record.is_a?(Hash)
        return {} if record.nil?

        raise malformed_response("the read returned #{ReadErrors.describe(record)}, not a recording object")
      end

      # The bucket the read came back in, or 0 when it carries none.
      #
      # An absent or null "bucket" is genuinely none: the reference holds a
      # pointer there and reads its zero value. ANYTHING ELSE that is not an
      # object — a number, a string, an array — is a decode failure in the
      # reference, which fails the read rather than reaching the comparison, and
      # so is a malformed response here. Reading it as "none" would skip the
      # comparison, which is how a projection from another project would have
      # been returned.
      def read_bucket_id(record)
        bucket = record["bucket"]
        return 0 if bucket.nil?

        unless bucket.is_a?(Hash)
          raise malformed_response("the recording's \"bucket\" is #{ReadErrors.describe(bucket)}, not an object")
        end

        id = Ids.from_wire(bucket["id"])
        return id unless id.nil?

        raise malformed_response("the recording's bucket id is #{ReadErrors.describe(bucket["id"])}, not an integer")
      end

      # Raised when a summary reaches the cross-bucket check without having
      # been through #project, which is the only place the bucket is validated.
      def unvalidated_summary
        malformed_response("the recording summary was built without validating its bucket")
      end

      # The error for a body this composite cannot read.
      #
      # ApiError and not UsageError, non-retryable, for the reason
      # {Basecamp::Services::ReadErrors} gives: the value arrived in a successful
      # response, nothing the caller passed is at fault, and re-requesting
      # cannot repair it. The reference gets this refusal from its decoder; this
      # tier has no decoder, so it is explicit.
      # The hint names what the field is actually read FOR, so the two sites get
      # two hints. Attaching the recording one to a dock item said the value
      # decided "which project it belongs to" when it decides which Campfire to
      # search — a hint that sends the reader to the wrong half of the composite
      # is worse than a shorter one.
      def malformed_response(message, hint: RECORDING_HINT)
        ReadErrors.malformed(message, hint)
      end

      # Picks the read for a pointer. +recording_type+ wins when set.
      #
      # Matched on BYTES. A Go string carries arbitrary bytes, so the reference
      # routes "comment.\xFF" on its "comment" subject like any other; Ruby's
      # String#strip validates the encoding and raised
      # Encoding::CompatibilityError straight out of the public method for both
      # arguments. The tables are ASCII, and an ASCII-only binary string is
      # eql? to its text twin, so the lookups are unaffected.
      #
      # Trimmed by {Basecamp::Text}, not by String#strip, and the difference is
      # a routing decision rather than a nicety. strip removes a leading or
      # trailing NUL where the reference's TrimSpace does not, so "Comment\0"
      # SELECTED A REAL TYPE here and was unknown_recording_type there — a
      # malformed key reaching a live read, in the accepting direction. strip on
      # a byte string also leaves the nineteen multi-byte spaces the reference
      # trims. Measured: one byte of 256 diverges one way and nineteen
      # characters the other.
      #
      # Only the RECORDING TYPE, because only it is compared whole. An event
      # type is split on its last "." and only the subject is looked up, so a
      # NUL in the action segment is never examined and "comment.created\0"
      # routes on BOTH sides. An earlier version of this paragraph claimed
      # otherwise and the test three files away already said so — the review
      # that found the NUL made the same claim, and measuring it is what
      # separated the half that was true from the half that was not.
      def route_recording(event_type:, recording_type:)
        type = Text.trim_space(recording_type.to_s)
        unless type.empty?
          return :chat_line if type.start_with?(CHAT_LINE_TYPE_PREFIX)

          kind = RECORDING_TYPES[type]
          return kind if kind

          raise RecordingRoutingError.unknown_recording_type(type)
        end

        subject_type = Text.trim_space(event_type.to_s)
        raise RecordingRoutingError.unknown_recording_type(subject_type) if subject_type.empty?

        # A feed type is "<subject>.<action>"; the subject names the recording
        # type. A string with no action is not a feed type and is not routed.
        separator = subject_type.rindex(".")
        if separator.nil? || !separator.positive? || separator == subject_type.length - 1
          raise RecordingRoutingError.unknown_recording_type(subject_type)
        end

        subject = subject_type[0, separator]
        raise RecordingRoutingError.no_recording_type(subject_type) if subject == "boost"

        EVENT_SUBJECTS[subject] || raise(RecordingRoutingError.unknown_recording_type(subject_type))
      end

      # Performs the one typed read a kind names and projects it. Every branch is
      # a single public generated method: no path is built here and no verb is
      # chosen here.
      def read_summary(kind, bucket_id:, recording_id:, request_options: nil)
        id = recording_id

        case kind
        when :comment
          project(@client.comments.get(comment_id: id, request_options: request_options))
        when :message
          record = read_record(@client.messages.get(message_id: id, request_options: request_options))
          project(record, title: first_non_empty(record["title"], record["subject"]))
        when :todo
          # A to-do's content is its plain title; the rich text — where mentions
          # live — is the description.
          record = read_record(@client.todos.get(todo_id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["content"]),
            content: record["description"],
            assignees: record["assignees"],
            # A todo carries a TodoParent, which has no bucket field at all.
            parent_has_bucket: false
          )
        when :card
          record = read_record(@client.cards.get(card_id: id, request_options: request_options))
          project(
            record,
            content: first_non_empty(record["content"], record["description"]),
            assignees: record["assignees"]
          )
        when :chat_line
          summarize_chat_line(bucket_id: bucket_id, line_id: id, request_options: request_options)
        when :document
          project(@client.documents.get(document_id: id, request_options: request_options))
        when :upload
          record = read_record(@client.uploads.get(upload_id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["filename"]),
            content: record["description"]
          )
        when :schedule_entry
          record = read_record(@client.schedules.get_entry(entry_id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["summary"]),
            content: record["description"]
          )
        when :question
          project(@client.checkins.get_question(question_id: id, request_options: request_options), content: "")
        when :question_answer
          project(@client.checkins.get_answer(answer_id: id, request_options: request_options))
        when :todolist
          record = read_record(@client.todolists.get(id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["name"]),
            content: record["description"],
            # A todolist carries a TodoParent too — same shape, same absence.
            parent_has_bucket: false
          )
        when :vault
          project(@client.vaults.get(vault_id: id, request_options: request_options), content: "")
        when :forward
          record = read_record(@client.forwards.get(forward_id: id, request_options: request_options))
          project(record, title: first_non_empty(record["title"], record["subject"]))
        when :client_approval
          record = read_record(@client.client_approvals.get(approval_id: id, request_options: request_options))
          project(record, title: first_non_empty(record["title"], record["subject"]))
        when :client_correspondence
          record = read_record(@client.client_correspondences.get(correspondence_id: id, request_options: request_options))
          project(record, title: first_non_empty(record["title"], record["subject"]))
        when :google_document
          record = read_record(@client.google_documents.get_google_document(google_document_id: id, request_options: request_options))
          project(record, content: record["description"])
        when :cloud_file
          record = read_record(@client.cloud_files.get_cloud_file(cloud_file_id: id, request_options: request_options))
          project(record, content: record["description"])
        when :card_step
          record = read_record(@client.card_steps.get(step_id: id, request_options: request_options))
          project(record, content: "", assignees: record["assignees"])
        when :questionnaire
          record = read_record(@client.checkins.get_questionnaire(questionnaire_id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["name"]),
            content: "",
            parent: nil
          )
        when :schedule
          project(@client.schedules.get(schedule_id: id, request_options: request_options), content: "", parent: nil)
        when :todoset
          record = read_record(@client.todosets.get(todoset_id: id, request_options: request_options))
          project(
            record,
            title: first_non_empty(record["title"], record["name"]),
            content: "",
            parent: nil
          )
        when :message_board
          project(@client.message_boards.get(board_id: id, request_options: request_options), content: "", parent: nil)
        when :card_table
          project(@client.card_tables.get(card_table_id: id, request_options: request_options), content: "", parent: nil)
        when :card_column
          record = read_record(@client.card_columns.get(column_id: id, request_options: request_options))
          project(record, content: record["description"])
        when :inbox
          project(@client.forwards.get_inbox(inbox_id: id, request_options: request_options), content: "", parent: nil)
        when :campfire
          project(@client.campfires.get(campfire_id: id, request_options: request_options), content: "", parent: nil)
        else
          # Unreachable while every value in RECORDING_TYPES and EVENT_SUBJECTS
          # has a branch. It is here so that adding a routing row and forgetting
          # the projection refuses the pointer by name rather than returning nil
          # and failing somewhere else.
          raise RecordingRoutingError.unknown_recording_type(kind)
        end
      end

      # Projects one read recording into the summary shape.
      #
      # Absent members are omitted rather than carried as nil, so a consumer
      # reads the same shape whatever the type: a comment has no assignees, a
      # vault no content. +mentioned_person_ids+ is the exception — always
      # present, so a consumer reads [] rather than a missing key.
      # Builds the projection.
      #
      # WHERE THIS PORT'S TYPE CHECKING STOPS, stated here because the edge is a
      # decision rather than an oversight. The reference decodes the whole body
      # into a struct, so any field of the wrong type fails its read. This tier
      # has no decoder, and reproducing one field by field would be writing a
      # second decoder by hand against a spec that moves.
      #
      # So the rule is: this composite refuses what would make it ACT wrongly,
      # and passes through what it merely REPORTS — but that line moved three
      # times, each time because a fix made this composite read a field it had
      # only been reporting, so it is now drawn where the REFERENCE draws it
      # instead of where this port happened to need it.
      #
      # TYPED, because the reference holds a plain string and a value of another
      # type is a decode failure there: "status", "type", "title", "content",
      # "app_url". Null normalizes to "" at every one of them, which is what its
      # decoder does. Also refused, for reasons of their own: the body envelope,
      # the bucket and its id (they decide whether the recording is in the
      # caller's project), the dock and listing entries with their ids and names
      # (they decide which Campfires get searched), and "assignees" (it decides
      # whether the key appears at all).
      #
      # Also typed: "id", which the reference holds as a plain 64-bit integer.
      # An earlier version of this paragraph listed it as passed through and
      # called it the place where reproducing the decoder begins. That was
      # wrong twice over — ten shapes reached the projection verbatim that the
      # reference refuses, and the check was already written, four times, on the
      # sibling id fields in this same file.
      #
      # ALSO TYPED, as of card 39 — "parent", "bucket" and "creator", the
      # nested objects, FIELD BY FIELD against the model the reference decodes
      # into. #read_member_fields carries the table and the reasoning; the
      # short version is that these used to be passed through whole, and this
      # paragraph used to argue that widening meant writing a decoder. The
      # survey that settled the card showed the argument was scoped wrong:
      # a nested identity is a bounded, enumerable set — Person's 13 strings,
      # 9 bools, a company and its dates away, Parent's 4 strings and its bucket, Bucket's 2 —
      # and it was only the WHOLE-RECORDING decode that was out of reach.
      # Four of the seven SDKs get the nested half for free through a typed
      # decoder, so stopping short of it made this port the minority rather
      # than the careful one.
      #
      # Their ID is decoded rather than merely checked, because this composite
      # reads it to decide whether the member appears at all, and reading a
      # value one way while emitting it another is what made a caller see
      # "007" where the contract gives 7. An ABSENT id is still not
      # synthesised: the reference emits a whole typed struct with every field
      # present, and inventing one of them while passing the rest through would
      # be half a decode. What is also honoured is the reference's emptiness
      # rule — it builds each member only when it has an id or a name, so an
      # empty object leaves the key out rather than appearing as "{}".
      #
      # "bucket" appears in both lists above for a reason worth stating rather
      # than tidying: its OBJECT is reported to the caller, and its ID is read
      # by the cross-bucket check. It is the one member that is both reported
      # and interpreted, which is exactly why it has been the source of four
      # separate defects on this branch.
      #
      # The rule that produced three rounds of findings, stated so the next
      # person does not rediscover it: when a change makes this composite READ
      # a field it used to only report, the field moves into the typed set and
      # this paragraph has to move with it.
      #
      # THE RESIDUE — the one place it is enumerated in this file. The other
      # comments that mention part of it point here rather than repeating it,
      # because three spellings of this list in one file had already drifted
      # into three different lists, under a heading calling one of them whole.
      # * the recording's own fields this projection never reads — "url",
      #   "visible_to_clients", "bookmark_url", "created_at",
      #   "content_attachments". The reference decodes the entire typed model,
      #   so a wrong-typed one of those fails ITS read and not this one.
      #   Closing that is the whole-recording decoder across every routed type,
      #   which is a different change and deliberately not this one. Python and
      #   TypeScript carry the identical residue and their SPEC rows say so.
      # * "updated_at", a deliberate divergence rather than a gap: the
      #   reference parses an instant and every port here keeps the API's own
      #   string, which Appendix F records. The TYPE is checked; the VALUE is
      #   not.
      # * the same for a PERSON's "created_at" / "updated_at" / "tombstoned_at", one level down
      #   (#read_member_fields): <tt>*time.Time</tt> in the model, so a string
      #   that is not RFC 3339 fails only in the reference.
      # * an assignee's null "name", emitted as nil where the reference emits
      #   "" — the label write-back #read_member does for a creator, a parent
      #   and a bucket does not reach #read_assignees. TypeScript matches this
      #   port there rather than moving alone.
      # * a parent's nested "bucket", which is TYPED (a wrong-typed one fails
      #   the read, as the generated decode does) but then passed through
      #   whole, id undecoded, where the reference's conversion builds a
      #   <tt>Parent</tt> without a bucket and emits no such key at all.
      def project(record, title: :default, content: :default, assignees: nil, parent: :default,
                  parent_has_bucket: true)
        record = read_record(record)
        title = record["title"] if title == :default
        content = record["content"] if content == :default
        parent = record["parent"] if parent == :default
        # CONTENT is refused rather than coerced, because it is the one member
        # of the projection this composite INTERPRETS: mentioned_person_ids is
        # derived from it. to_s turned an array or a hash into its Ruby
        # rendering and then scanned that for mentions, which is reading a body
        # the reference would have failed to decode. Title goes through the same
        # check because first_non_empty reaches both.
        content = read_text(content, "content")
        title = read_text(title, "title")

        summary = {
          "id" => read_id(record["id"]),
          "status" => read_text(record["status"], "status"),
          # Typed, not passed through, because the chat-line route READS this to
          # decide whether a line's content can carry a mention. The reference
          # holds a plain string, so an array or an object there is a decode
          # failure — and without this a line whose type was an object came back
          # successfully with its mentions silently cleared.
          "type" => read_text(record["type"], "type"),
          "title" => title.to_s,
          "app_url" => read_text(record["app_url"], "app_url"),
          "parent" => parent,
          "bucket" => record["bucket"],
          "creator" => record["creator"],
          "assignees" => assignees,
          "mentioned_person_ids" => Mentions.mentioned_person_ids(content),
          "content" => content,
          "updated_at" => record["updated_at"]
        }
        # EMPTY, not merely absent. The reference builds each of these only when
        # it has something in it — `if Id != 0 || Name != ""` for a bucket, the
        # same shape for a parent and a creator — so a `{}` in the response
        # leaves the field nil there and `omitempty` drops the key. Ruby emitted
        # the empty object, so a caller testing `summary.key?("bucket")` got a
        # different answer from the contract's.
        # VALIDATED HERE, before any key is dropped, and memoized for the
        # cross-bucket check. Reading it out of the summary afterwards made
        # keep_member? — a predicate whose job is "should this key appear" —
        # the thing guaranteeing that check runs at all, through two clauses
        # written purely for that purpose. It failed open twice, both times
        # because someone editing an output-shape predicate had no reason to
        # suspect they were disabling a safety check. The reference validates
        # the raw member and drops the key on its own emptiness rule, which is
        # what this now does in the same order.
        summary[BUCKET_ID_MEMO] = read_bucket_id(record)

        parent_member = read_member(parent, "title", "parent", kind: :parent, parent_has_bucket: parent_has_bucket)
        parent_member.nil? ? summary.delete("parent") : summary["parent"] = parent_member

        bucket_member = read_member(summary["bucket"], "name", "bucket", kind: :bucket)
        bucket_member.nil? ? summary.delete("bucket") : summary["bucket"] = bucket_member
        # A creator's id is decoded FLEXIBLY, because a creator is a Person and
        # that is the one id in the generated model typed that way. Reading it
        # with the strict decoder made {"id" => "basecamp"} — the sentinel the
        # API serves for system-generated entities — look malformed, so the
        # member was kept where the reference reads 0 and drops it.
        creator_member = read_member(summary["creator"], "name", "creator", kind: :person)
        creator_member.nil? ? summary.delete("creator") : summary["creator"] = creator_member
        # Absent (or null) is nothing to report, so the key goes. A list the
        # server sent stays, empty or not: the reference's +omitzero+ keeps a
        # server-sent [] as [], so a to-do with no assignees reads
        # "assignees" => [] in every SDK. Anything else that is not an array of
        # objects is a decode failure there and fails the read here.
        #
        # This comment used to say a malformed "assignees" was read as absent
        # "for the same reason a malformed bucket is". That reason stopped being
        # true when the bucket started raising, and the sentence survived the
        # change it contradicted — which is the whole hazard of writing an
        # invariant down next to the code instead of into a test.
        if assignees.nil?
          summary.delete("assignees")
        else
          summary["assignees"] = read_assignees(assignees)
        end
        summary
      end

      # The assignees, which the reference decodes as a slice of people.
      #
      # Each member is checked for being an object, its ID is decoded FLEXIBLY
      # and re-emitted, and EVERY OTHER FIELD the reference types is typed here
      # too — the same Person table #read_member_fields applies to the creator,
      # applied one level down and to EVERY element rather than only the first.
      # What this does NOT do — including emitting a null name as nil where the
      # reference emits "" — is enumerated once, on #project.
      #
      # This paragraph used to end "every other field passes through whole" and
      # called that the deliberate edge of this port's rule. Card 39 moved the
      # edge — the reference decodes <tt>[]Person</tt>, so a wrong-typed
      # <tt>avatar_url</tt> on the SECOND assignee fails its read there — and
      # the sentence survived the change that contradicted it. That is twice now
      # for this one comment.
      #
      # Before that it ended "a person id is the one place the two genuinely
      # differ", and by the time it was written that was false three ways: the
      # id is where the two now AGREE, the NAME is where they differ, and the
      # reader it cited is the strict one while this path uses the flexible one.
      # It sat directly above the gap it denied.
      def read_assignees(assignees)
        unless assignees.is_a?(Array)
          raise malformed_response("the recording's \"assignees\" is #{ReadErrors.describe(assignees)}, not an array")
        end

        assignees = assignees.map do |assignee|
          # A null member is the ZERO PERSON there, and the reference emits it
          # as an object — so passing nil through handed a consumer something
          # that crashes on `assignee["id"]` where the contract gives 0.
          # An empty object, which is what this tier passes through for a member
          # carrying nothing.
          #
          # The previous version emitted {"id" => 0, "name" => ""} here, which
          # is what the reference marshals for a null member — and left {},
          # {"id" => 5} and {"name" => "N"} alone, which the reference marshals
          # the SAME way. So it synthesised the zero Person for one of the four
          # inputs that produce it and passed the other three through, under a
          # comment naming as fixed the very input it left. One inconsistency
          # replaced by a smaller one is not a fix.
          #
          # Passing through is the boundary #project states and the one every
          # other nested member follows: the reference emits a whole typed
          # struct and this tier emits the object it was given. An empty hash is
          # still indexable, which was the actual complaint — a nil member
          # crashed on assignee["id"]. Whether to close this uniformly across
          # all four inputs, and across parent, bucket and creator, is still
          # open: card 39 settled how far a nested member is TYPED, not whether
          # this tier synthesises the zero Person the reference emits, and this
          # line should not be read as if it had.
          next {} if assignee.nil?

          unless assignee.is_a?(Hash)
            raise malformed_response("an assignee is #{ReadErrors.describe(assignee)}, not an object")
          end

          # Every assignee is a Person, so its id takes the flexible decoder and
          # is emitted decoded — the same rule as the creator, one level down,
          # and the level the first version of that fix did not reach.
          #
          # Its OTHER FIELDS take the same Person table the creator takes. They
          # used to pass through untyped, which was the stopping point
          # #read_member declared and card 39 closed: the reference decodes
          # <tt>[]Person</tt>, so a wrong-typed <tt>avatar_url</tt> on the
          # SECOND assignee fails its read exactly as it does on the first, and
          # a rule applied to the creator but not to the assignees would have
          # been the same inconsistency one level out.
          read_member_fields(assignee, "assignee", kind: :person)

          id = read_member_id(assignee, person: true)
          if id.nil?
            raise malformed_response("an assignee's id is #{ReadErrors.describe(assignee["id"])}, not a person id")
          end

          assignee.key?("id") ? assignee.merge("id" => id) : assignee
        end

        # Returned explicitly rather than leaning on #each handing back its
        # receiver. The projection assigns from this call, so a later edit that
        # ends the method on anything else — an each_with_index, a guard clause,
        # one more line — would put nil into the summary silently.
        assignees
      end

      # The first of these that is a non-empty string.
      #
      # Each candidate is type-checked rather than coerced, for the reason
      # read_text gives: these feed the title and the content, and a to_s here
      # would have hidden exactly what that check exists to catch.
      # The recording's own id.
      #
      # The reference types this as a plain 64-bit integer, so a string, a
      # float, a boolean, an array or an object is a decode failure there — ten
      # shapes that reached the projection verbatim while the boundary comment
      # claimed this field was where reproducing the decoder would begin. It is
      # not: the check is the same one already applied to four sibling id fields
      # in this file. Absent is 0, as its zero value is.
      def read_id(value)
        id = Ids.from_wire(value)
        return id unless id.nil?

        raise malformed_response("the recording's id is #{ReadErrors.describe(value)}, not an integer")
      end

      # A nested member as the projection should carry it, or nil to drop it.
      #
      # The name and the shape both changed when this stopped being a predicate,
      # and this paragraph described the predicate for two rounds after — down
      # to citing a mutation result that no longer reproduces. What it does now:
      # refuse a member the reference could not decode, decode its id, and
      # return it or nil by the emptiness rule.
      #
      # EMPTINESS IS TWO NAMED FIELDS, and the label differs by member: the
      # reference tests <tt>Id != 0 || Name != ""</tt> for a bucket and a
      # creator and <tt>Id != 0 || Title != ""</tt> for a parent, uniformly
      # across all 17 conversions. A predicate over every value instead kept
      # <tt>{"type" => "Project"}</tt>, which the reference drops.
      #
      # WHAT IS AND IS NOT VALIDATED, stated exactly, because a previous
      # version of this claimed the line was drawn where the reference draws it
      # and that was measurably false. Validated: the member is an object, its
      # ID decodes, its LABEL is a string, and EVERY OTHER FIELD the reference
      # types is typed here too — see #read_member_fields for the table and for
      # why it is transcribed from the generated model rather than the
      # hand-written one. What is NOT validated, or is emitted differently, is
      # enumerated once, on #project, and deliberately not restated here: a
      # partial copy of that list under the words "stated exactly" is what this
      # paragraph was until a review counted it.
      #
      # This used to stop at the three values the composite reads, and said so
      # as a deliberate limit. Card 39 settled it the other way: four of the
      # seven SDKs reproduce the whole nested decode for free through a typed
      # decoder and cannot stop short of it, so the contract is the reference's
      # line rather than this port's, and a port that stopped earlier was the
      # minority rather than the rule.
      def read_member(member, label, member_name, kind:, parent_has_bucket: true)
        return nil if member.nil?

        unless member.is_a?(Hash)
          raise malformed_response("the recording's #{member_name} is " \
                                   "#{ReadErrors.describe(member)}, not an object")
        end

        person = kind == :person
        read_member_fields(member, member_name, kind: kind, parent_has_bucket: parent_has_bucket)

        # REFUSED, not kept. The reference holds a plain string for a name or a
        # title and a typed integer for an id, so a value of another type is a
        # whole-body decode failure there — and both earlier versions of this
        # code kept the member instead, on a comment claiming that the reader
        # which reports a malformed body had to see it. Only the BUCKET has such
        # a reader; for a parent and a creator nothing else ever looked, so
        # "kept for the reader" was under-refusal with a justification that did
        # not apply at two of its three call sites.
        # Normalized to "" for a null, like every other string field — the
        # boundary paragraph on #project already claims that for the top-level
        # ones and the nested labels were silently exempt, so a null title came
        # back as nil where the contract gives "" and `creator["name"].empty?`
        # raised for a caller.
        name = read_text(member[label], "#{member_name}'s #{label}")

        id = read_member_id(member, person: person)
        if id.nil?
          raise malformed_response("the #{member_name}'s id is #{ReadErrors.describe(member["id"])}, not an id")
        end

        # The DECODED id is what travels, not the raw wire value. The reference
        # decodes a person id flexibly and re-emits the integer — "007" comes
        # back as 7 and the "basecamp" sentinel as 0 — so reading it only to
        # decide whether to keep the member, while emitting the string, applied
        # half of the rule and left a caller reading a different type from the
        # contract's.
        # The normalized LABEL is written back too. It used to be computed into a
        # local, used for the emptiness test, and discarded — so a null title
        # still reached the caller as nil while the comment above claimed it
        # came back as "". A reviewer proved it a pure no-op: reverting the
        # whole change altered not one assertion in the suite.
        decoded = member.key?("id") ? member.merge("id" => id) : member
        decoded = decoded.merge(label => name) if member.key?(label)

        # Present only when it carries something, which is the emptiness rule
        # the reference builds these under: `Id != 0 || Name != ""` for a bucket
        # and a creator, `Id != 0 || Title != ""` for a parent.
        (!id.zero? || !name.to_s.empty?) ? decoded : nil
      end

      # Every field of a nested member that the reference types, typed here too.
      #
      # THE TABLE IS TRANSCRIBED FROM <tt>generated</tt>, NOT FROM
      # <tt>pkg/basecamp</tt>, and the distinction is not academic. The service
      # wrapper the composite calls hands the body to the GENERATED client and
      # converts the result afterwards (<tt>commentFromGenerated</tt>), so the
      # decode — the thing that fails a read — happens against the generated
      # model. The two disagree in exactly the places that would have bitten:
      # <tt>system_label</tt> is a field of the hand-written Person and NOT of
      # the generated one, so it is an unknown key the reference IGNORES and
      # refusing it here would reject a body the reference accepts; and a
      # person's id is <tt>FlexibleInt64</tt> there against a plain
      # <tt>int64</tt> here, which is why #read_member_id keeps two readers.
      #
      # NULL IS NOT A WRONG TYPE. Every field below is a pointer or a plain
      # string in the model, and <tt>json.Unmarshal</tt> of <tt>null</tt> is a
      # no-op at any depth, so only a PRESENT value of the wrong type fails.
      # The same asymmetry #read_record applies to the body applies to each
      # field of each member.
      #
      # NOT VALIDATED here: the VALUE of a person's <tt>created_at</tt> /
      # <tt>updated_at</tt>, which the reference holds as a
      # <tt>*time.Time</tt> and therefore parses. A non-string fails on both
      # sides; a string that is not RFC 3339 fails only there. That and the
      # rest of what this port declares rather than closes are enumerated once,
      # on #project.
      def read_member_fields(member, member_name, kind:, parent_has_bucket: true)
        case kind
        when :person
          PERSON_STRING_FIELDS.each { |field| read_member_string(member, field, member_name) }
          PERSON_BOOL_FIELDS.each { |field| read_member_bool(member, field, member_name) }
          %w[company boss].each { |field| read_person_named_member(member, field, member_name) }
          read_person_out_of_office(member, member_name)
        when :parent
          PARENT_STRING_FIELDS.each { |field| read_member_string(member, field, member_name) }
          # A parent's bucket is a typed <tt>*RecordingBucket</tt> under
          # <tt>RecordingParent</tt> and does not exist at all under
          # <tt>TodoParent</tt>, which is what a todo and a todolist carry. So
          # the same key is a typed struct under one containing type and an
          # ignored unknown under another, and only the reference says which —
          # hence the flag, threaded from the routing arm rather than guessed
          # from the payload. Applying one shape to both would refuse
          # <tt>{"parent" => {"bucket" => 7}}</tt> on a todo, which the
          # reference accepts.
          read_nested_bucket(member["bucket"], "#{member_name}'s bucket") if parent_has_bucket
        when :bucket
          BUCKET_STRING_FIELDS.each { |field| read_member_string(member, field, member_name) }
        end
      end

      # A nested bucket — the parent's, whose shape is the top-level one's.
      def read_nested_bucket(value, member_name)
        return if value.nil?

        unless value.is_a?(Hash)
          raise malformed_response("the recording's #{member_name} is " \
                                   "#{ReadErrors.describe(value)}, not an object")
        end

        id = Ids.from_wire(value["id"])
        if id.nil?
          raise malformed_response("the #{member_name} id is #{ReadErrors.describe(value["id"])}, not an integer")
        end
        BUCKET_STRING_FIELDS.each { |field| read_member_string(value, field, member_name) }
      end

      # A person's company or boss: an object, with a plain integer id and a string name.
      def read_person_named_member(member, field, member_name)
        value = member[field]
        return if value.nil?

        unless value.is_a?(Hash)
          raise malformed_response("the #{member_name}'s #{field} is " \
                                   "#{ReadErrors.describe(value)}, not an object")
        end

        # Plain <tt>int64</tt> on <tt>PersonCompany</tt> and <tt>PersonBoss</tt>,
        # NOT the flexible reader the person's own id takes — a company id of
        # "1" fails the read there where the person's resolves.
        id = Ids.from_wire(value["id"])
        if id.nil?
          raise malformed_response("the #{member_name}'s #{field} id is " \
                                   "#{ReadErrors.describe(value["id"])}, not an integer")
        end
        read_member_string(value, "name", "#{member_name}'s #{field}")
      end

      # A person's dates away: an object of display strings.
      def read_person_out_of_office(member, member_name)
        away = member["out_of_office"]
        return if away.nil?

        unless away.is_a?(Hash)
          raise malformed_response("the #{member_name}'s out_of_office is " \
                                   "#{ReadErrors.describe(away)}, not an object")
        end

        OUT_OF_OFFICE_STRING_FIELDS.each { |field| read_member_string(away, field, "#{member_name}'s out_of_office") }
      end

      def read_member_string(member, field, member_name)
        value = member[field]
        return if value.nil? || value.is_a?(String)

        raise malformed_response("the #{member_name}'s #{field} is " \
                                 "#{ReadErrors.describe(value)}, not a string")
      end

      def read_member_bool(member, field, member_name)
        value = member[field]
        return if value.nil? || value == true || value == false

        raise malformed_response("the #{member_name}'s #{field} is " \
                                 "#{ReadErrors.describe(value)}, not a boolean")
      end

      # A nested member's id, by the decoder the reference types that field with.
      def read_member_id(member, person: false)
        return Ids.from_wire(member["id"]) unless person
        # Absent is the zero value; a present null is a decode failure, which is
        # the one place these two readers differ on nil.
        return 0 unless member.key?("id")

        Ids.person_from_wire(member["id"])
      end

      def first_non_empty(*values)
        # EVERY candidate is type-checked, not just the ones reached before the
        # first non-empty one. Returning early left a malformed SECOND candidate
        # unread — a card with a good "content" and a numeric "description"
        # succeeded here and was a decode failure there, because the reference
        # decodes the whole struct before choosing between its fields.
        texts = values.map { |value| read_text(value, "title or content") }
        texts.find { |text| !text.empty? } || ""
      end

      # A text member of a read, or "" when it carries none.
      #
      # Absent or null is genuinely empty. A String passes through. Anything
      # else is a decode failure in the reference, which holds a plain string
      # for every one of these.
      def read_text(value, name)
        return "" if value.nil?
        return value if value.is_a?(String)

        raise malformed_response("the recording's \"#{name}\" is #{ReadErrors.describe(value)}, not a string")
      end

      # Resolves the line, then projects it with the Campfire it was found under.
      def summarize_chat_line(bucket_id:, line_id:, request_options: nil)
        line, campfire_id = resolve_chat_line(bucket_id: bucket_id, line_id: line_id, request_options: request_options)
        summary = project(line)
        # Read off the PROJECTION, not off the original. project normalizes a
        # null body to a zero-valued summary — the reference decodes `null` as
        # the zero value with no error — and this line went on indexing the raw
        # response, so a chat line that came back null raised NoMethodError out
        # of a public method while every other summary route handled it. The
        # null rule was applied where it was found and not at the one site that
        # reads around it.
        unless RICH_TEXT_CHAT_LINE_TYPES.include?(summary["type"])
          # A plain-text or code line's content is text BC3 never read as markup,
          # so a literal "<bc-attachment>" in it mentions nobody.
          summary["mentioned_person_ids"] = []
        end
        # Omitted when zero, as the reference's `omitempty` omits it. A listed
        # Campfire with a zero id is a real candidate on both sides — neither
        # filters ids there — so this is reachable rather than theoretical.
        summary["campfire_id"] = campfire_id unless campfire_id.zero?
        summary
      end

      # Campfire discovery for chat lines.
      #
      # The loop tries the line under each candidate until one answers, within
      # one total budget of {MAX_CAMPFIRE_CANDIDATES} per call.
      #
      # Two failure shapes are kept apart on purpose. A candidate that answers
      # anything but 404 — 401, 403, 5xx, a network error — stops the loop and is
      # raised as that error: the read failed, and trying the next Campfire would
      # only hide it. A 404 means "not here", so the loop moves on. Only when
      # every candidate said "not here" is the line unresolved
      # ({Basecamp::UnresolvedRecordingError}) — and before concluding that, the
      # cached sources are refreshed (subject to the floor) so a Campfire created
      # after the cache filled is tried too. Discovery that could not be
      # completed — a listing cut off at its cap, a bucket with more candidates
      # than the budget — is {Basecamp::CampfireDiscoveryIncompleteError}, never
      # "unresolved": nothing unsearched is ever reported absent.
      #
      # What HTTP cannot tell apart: BC3 answers 404 both for a line that is not
      # in a Campfire and for a Campfire the caller may no longer see. See
      # {Basecamp::UnresolvedRecordingError} for what that means for a consumer.
      def resolve_chat_line(bucket_id:, line_id:, request_options: nil)
        # The shared index holds what the client's own credential sees. Under an app executor, which
        # authenticates each request itself and may pick the identity from state the SDK never sees,
        # and for a call whose options could change whose view it reads or how fresh (a value, a
        # configure, a cache policy, a caller Cache-Control), discovery runs through an index of its
        # own, so it neither reads another caller's Campfires nor leaves its own behind (SPEC
        # Appendix F).
        shared = !@client.app_executor? && RequestOptions.shares_client_caches?(request_options)
        index = shared ? @client.campfire_index : CampfireIndex.new
        account_id = @client.account_id
        search = ChatLineSearch.new(campfires: @client.campfires, line_id: line_id, request_options: request_options)

        # Pass 1: what the sources already hold — the bucket's own Campfire
        # (read if it must be), then the listing only if it is cached. A listing
        # fetch is the expensive, slow request, and it is not made until the
        # bucket's own source — including its refresh — has had its say, so a
        # listing that is down, over its cap, or stalled never stands between a
        # project's line and the one project read that finds it.
        dock = index.dock_campfires(account_id: account_id, bucket_id: bucket_id) do
          bucket_campfire_ids(bucket_id, request_options)
        end
        found = search.try(dock.ids)
        return found if found

        listed = index.cached_listed_campfires(account_id: account_id, bucket_id: bucket_id)
        list_cached = !listed.nil?
        if list_cached
          found = search.try(listed.ids)
          return found if found
        end

        # Pass 2: re-read the bucket's own source if it was served from cache (the floor may
        # decline), then fetch or refresh the listing. Whatever comes back is the
        # current snapshot of that source, whoever loaded it — another caller may
        # have populated or refreshed it in the meantime — so it always replaces
        # the pass-1 one; "refreshed" is whether a source the conclusion had
        # consulted is now newer than when it was consulted.
        #
        # What a spent budget does here has three cases, and they are three
        # different answers rather than one:
        #
        # 1. A source ALREADY CONSULTED is not re-read. It could hand this call
        #    no candidate it may try, so the request cannot help — and a failure
        #    on it would replace a settled verdict with a transient error a
        #    consumer retries forever.
        # 2. A source NEVER CONSULTED is incomplete, and says which one. There
        #    may be candidates there, unsearched, and nothing unsearched is ever
        #    reported absent.
        # 3. A spent budget with BOTH sources consulted is unresolved, not
        #    incomplete. Everything was searched; "look again" would be wrong.
        refreshed = false

        if search.budget_left? && dock.cached?
          again = index.dock_campfires(account_id: account_id, bucket_id: bucket_id, refresh: true) do
            bucket_campfire_ids(bucket_id, request_options)
          end
          refreshed = true if again.fetched > dock.fetched || !again.cached?
          dock = again
          found = search.try(dock.ids)
          return found if found
        end

        if !search.budget_left?
          unless list_cached
            raise CampfireDiscoveryIncompleteError.new(
              bucket_id: bucket_id, recording_id: line_id,
              reason: "the candidate budget of #{MAX_CAMPFIRE_CANDIDATES} was spent before " \
                      "the account listing was consulted"
            )
          end
        else
          begin
            again = index.listed_campfires(
              account_id: account_id, bucket_id: bucket_id, refresh: list_cached
            ) { listed_campfire_ids_by_bucket(request_options) }
          rescue CampfireIndex::ListingOverflow => e
            raise CampfireDiscoveryIncompleteError.new(
              bucket_id: bucket_id, recording_id: line_id, reason: e.message
            )
          end
          refreshed = true if list_cached && (again.fetched > listed.fetched || !again.cached?)
          listed = again
          found = search.try(listed.ids)
          return found if found
        end

        raise budget_exhausted(bucket_id, line_id) if search.skipped?

        stale = if refreshed
          search.tried.reject { |id| dock.ids.include?(id) || listed.ids.include?(id) }
        else
          []
        end
        raise UnresolvedRecordingError.new(
          bucket_id: bucket_id,
          recording_id: line_id,
          campfire_ids: search.tried,
          refreshed: refreshed,
          stale_campfire_ids: stale
        )
      end

      # The bucket's own Campfire ids: a project's dock "chat" tools or, when
      # the project read 404s, its Ping's Campfire. A bucket that is neither
      # has none; any other failure of either read is raised, so a 403 "Pings
      # have been disabled" is a failed read and never an unresolved line.
      def bucket_campfire_ids(bucket_id, request_options = nil)
        project = begin
          @client.projects.get(project_id: bucket_id, request_options: request_options)
        rescue NotFoundError
          return ping_campfire_ids(bucket_id, request_options)
        end

        dock_campfire_ids(read_record(project))
      end

      # The one Campfire a Ping holds, named by its +room_url+. A Ping whose
      # room_url names no Campfire has none.
      def ping_campfire_ids(bucket_id, request_options = nil)
        ping = begin
          @client.pings.get(ping_id: bucket_id, request_options: request_options)
        rescue NotFoundError
          return []
        end

        room_url = read_record(ping)["room_url"]
        return [] if room_url.nil?

        unless room_url.is_a?(String)
          raise malformed_response("the Ping's \"room_url\" is #{ReadErrors.describe(room_url)}, not a string",
            hint: DISCOVERY_HINT)
        end

        id = campfire_id_from_room_url(room_url)
        id ? [ id ] : []
      end

      # Strict: the path must end in +/chats/{digits}+, optionally +.json+, so a
      # Campfire's lines, a to-do or a garbled URL name no Campfire.
      def campfire_id_from_room_url(room_url)
        match = ROOM_URL_CAMPFIRE.match(room_url.split(/[?#]/, 2).first)
        return nil if match.nil?

        id = Ids.bounded_decimal(match[1], signed: false)
        id.is_a?(Integer) && id.positive? ? id : nil
      end

      def dock_campfire_ids(project)
        dock = project["dock"]
        # An absent dock is genuinely none — a project need not have one, and the
        # reference reads its zero value. Anything else that is not an array is a
        # decode failure there, and reading it as "no Campfires" would report a
        # line absent from a project whose dock was never legible.
        return [] if dock.nil?

        unless dock.is_a?(Array)
          raise malformed_response("the project's \"dock\" is #{ReadErrors.describe(dock)}, not an array",
            hint: DISCOVERY_HINT)
        end

        dock.filter_map do |item|
          # A null element decodes to a ZERO item there, not to an error, and a
          # zero item's name is "" — so it is skipped for the same reason any
          # non-chat item is, rather than failing the read.
          next if item.nil?

          unless item.is_a?(Hash)
            raise malformed_response("a dock item is #{ReadErrors.describe(item)}, not an object",
              hint: DISCOVERY_HINT)
          end
          # Read BEFORE the name filter, because the reference's dock item holds
          # a plain int64 id and a plain string name for EVERY item, whatever it
          # docks — so a malformed id on the schedule fails the read there while
          # a check placed after the filter would never see it. A rule that only
          # runs on the entries that survive an earlier filter is a rule about
          # this port's control flow rather than about the response.
          name = item["name"]
          unless name.nil? || name.is_a?(String)
            raise malformed_response("a dock item's name is #{ReadErrors.describe(name)}, not a string",
              hint: DISCOVERY_HINT)
          end

          # Any NON-ZERO id, as the reference keeps, rather than any positive
          # one — a negative id is a candidate there and dropping it here would
          # search one Campfire fewer. An id of the wrong type is a decode
          # failure there, so it fails this read rather than skipping an entry.
          id = Ids.from_wire(item["id"])
          if id.nil?
            raise malformed_response("a dock item's id is #{ReadErrors.describe(item["id"])}, not an integer",
              hint: DISCOVERY_HINT)
          end

          next unless name == "chat"

          id.zero? ? nil : id
        end
      end

      # The account-wide Campfire listing, grouped by bucket. BC3 has no
      # per-bucket listing, so the whole account is read and filtered. A listing
      # that overflows the cap is not cached and is reported as incomplete.
      def listed_campfire_ids_by_bucket(request_options = nil)
        campfires = @client.campfires.list(max_items: CampfireIndex::MAX_LISTING, request_options: request_options)
        listed = campfires.to_a
        if campfires.meta.truncated?
          # The reason states what was OBSERVED and not why. meta.truncated? is
          # set both by the max_items cap this call passes and by the client's
          # max_pages limit leaving a next page unfetched, and the reference
          # conflates the two in exactly the same way (client.go sets hasMore
          # for the page cap). Naming one cause reported a small two-page
          # listing under max_pages: 1 as "exceeds 1000".
          #
          # The VERDICT is the same either way, which is why this stays one
          # error: candidates were left unsearched, so the call is incomplete
          # rather than absent, and re-requesting repairs neither bound.
          raise CampfireIndex::ListingOverflow,
            "the account campfire listing was truncated before it was complete — either past the " \
            "#{CampfireIndex::MAX_LISTING}-item cap or past the client's max_pages limit"
        end

        listed.each_with_object({}) do |campfire, by_bucket|
          campfire = read_record(campfire)

          # The id is read BEFORE the bucket filter, for the reason the dock's is
          # read before its name filter: the reference decodes every listed
          # Campfire, so an id it cannot decode fails the listing whether or not
          # this call would have gone on to want that entry.
          #
          # No id FILTER at all, which is what the reference applies here — its
          # only guard on a listed Campfire is the BUCKET id below, so an id of
          # zero is a candidate too.
          campfire_id = Ids.from_wire(campfire["id"])
          if campfire_id.nil?
            raise malformed_response("a campfire's id is #{ReadErrors.describe(campfire["id"])}, not an integer",
              hint: DISCOVERY_HINT)
          end

          bucket = campfire["bucket"]
          # An absent bucket is genuinely none and cannot be grouped; anything
          # else that is not an object is a decode failure there, and skipping it
          # would drop a candidate rather than report the body.
          next if bucket.nil?

          unless bucket.is_a?(Hash)
            raise malformed_response("a campfire's \"bucket\" is #{ReadErrors.describe(bucket)}, not an object",
              hint: DISCOVERY_HINT)
          end

          bucket_id = Ids.from_wire(bucket["id"])
          if bucket_id.nil?
            raise malformed_response("a campfire's bucket id is #{ReadErrors.describe(bucket["id"])}, not an integer",
              hint: DISCOVERY_HINT)
          end
          next if bucket_id.zero?

          (by_bucket[bucket_id] ||= []) << campfire_id
        end
      end

      def budget_exhausted(bucket_id, line_id)
        CampfireDiscoveryIncompleteError.new(
          bucket_id: bucket_id,
          recording_id: line_id,
          reason: "more than #{MAX_CAMPFIRE_CANDIDATES} visible campfires in the bucket"
        )
      end

      # One {#summarize} call's discovery state: the candidates already tried,
      # what is left of the budget, and whether a candidate was left untried for
      # want of it.
      class ChatLineSearch
        # @return [Array<Integer>] candidates that answered 404, in order
        attr_reader :tried

        def initialize(campfires:, line_id:, budget: MAX_CAMPFIRE_CANDIDATES, request_options: nil)
          @campfires = campfires
          @line_id = line_id
          @budget = budget
          @request_options = request_options
          @tried = []
          @skipped = false
        end

        # Reads the line under each candidate not yet tried.
        #
        # @param candidates [Array<Integer>]
        # @return [Array(Hash, Integer), nil] the line and its Campfire on a hit;
        #   nil on a miss, with the candidates recorded in {#tried}
        # @raise [Basecamp::Error] any answer but 404, as that read's own error
        def try(candidates)
          Array(candidates).each do |campfire_id|
            next if @tried.include?(campfire_id)

            if @budget <= 0
              @skipped = true
              return nil
            end

            @budget -= 1
            begin
              line = @campfires.get_line(campfire_id: campfire_id, line_id: @line_id, request_options: @request_options)
              return [ line, campfire_id ]
            rescue NotFoundError
              @tried << campfire_id
            end
          end
          nil
        end

        # @return [Boolean] whether a candidate was left untried for want of budget
        def skipped?
          @skipped
        end

        # @return [Boolean] whether this call may still try another candidate
        def budget_left?
          @budget.positive?
        end
      end
    end
  end
end
