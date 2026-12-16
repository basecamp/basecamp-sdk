# frozen_string_literal: true

module Basecamp
  module Services
    # Merge-safe +update+ and read-modify-write +edit+ for todos, prepended
    # onto the generated {TodosService} (see the +on_load+ hook in
    # +basecamp.rb+).
    #
    # Both compose the public +get+ and +replace+ methods, so hooks observe
    # the two wire operations (+get+ then +replace+), not a synthetic
    # composite.
    #
    # Neither is atomic: there is no conditional-update signal on this
    # endpoint, so a concurrent write between the GET and PUT is
    # overwritten — last write wins for the whole representation. The
    # window is one round-trip. Use +replace+ to overwrite deliberately.
    module TodosExtensions
      # A todo's full writable state, yielded to the +edit+ block. The
      # whole struct is PUT back to the server, so clearing a field means
      # setting it empty (+""+ for strings and dates, +[]+ for ID lists) —
      # there is no third state. +notify+ is a send directive, not todo
      # state: never populated from the current todo, sent only when true.
      # +repetition_schedule_attributes+ is write-only in the same way: never
      # populated from the current todo, +nil+ by default, and sent only when
      # the block sets it, so leaving it unset keeps a repeating to-do's
      # current schedule. A schedule whose +frequency+ is +""+ stops the to-do
      # repeating: <tt>{ "schedule" => { "frequency" => "" } }</tt>.
      TodoFields = Struct.new(
        :content, :description, :assignee_ids, :completion_subscriber_ids,
        :due_on, :starts_on, :notify, :repetition_schedule_attributes,
        keyword_init: true
      )

      # The deliberate-overwrite escape hatch named in every malformed-response
      # hint raised out of this composite.
      ESCAPE_HATCH = "replace"

      # Sets the given fields on a todo and preserves everything else:
      # GETs the current todo, overlays the explicitly-passed keyword
      # arguments, and PUTs the full representation back. An omitted
      # (+nil+) field is untouched, guaranteed; an explicitly-passed empty
      # array clears. A repeating to-do keeps its schedule unless
      # +repetition_schedule_attributes+ is passed: the schedule is never sent
      # back, and Basecamp keeps one a PUT doesn't mention.
      #
      # Dates follow what Basecamp stores (SPEC.md §5): clearing +due_on+
      # clears +starts_on+ too, and a +starts_on+ on a to-do with no due date
      # becomes its +due_on+ as well. Clearing both dates stops a repeating
      # to-do.
      #
      # Not atomic — see the module docs for the GET→PUT race. Use
      # {#replace} to overwrite deliberately, or {#edit} to clear fields.
      #
      # @param todo_id [Integer] todo id
      # @param content [String, nil] new content (nil = keep current)
      # @param description [String, nil] new description (nil = keep current)
      # @param assignee_ids [Array, nil] complete assignee list ([] clears)
      # @param completion_subscriber_ids [Array, nil] complete subscriber list ([] clears)
      # @param notify [Boolean, nil] notify assignees about this write
      # @param due_on [String, nil] due date YYYY-MM-DD (nil = keep current)
      # @param starts_on [String, nil] start date YYYY-MM-DD (nil = keep current)
      # @param repetition_schedule_attributes [Hash, Types::TodoRepetitionScheduleAttributes, nil]
      #   how the to-do repeats, sent only when given (nil = keep the current
      #   schedule). A schedule whose +frequency+ is +""+ stops the to-do
      #   repeating: <tt>{ "schedule" => { "frequency" => "" } }</tt>.
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to
      #   each generated call this makes (the read and the write)
      # @return [Hash] the updated todo
      def update(todo_id:, content: nil, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        fields = fields_from_todo(get(todo_id: todo_id, request_options: MergeSafe.merge_read_options(request_options)))
        had_due_on = !fields.due_on.to_s.empty?
        fields.content = content unless content.nil?
        fields.description = description unless description.nil?
        fields.assignee_ids = assignee_ids unless assignee_ids.nil?
        fields.completion_subscriber_ids = completion_subscriber_ids unless completion_subscriber_ids.nil?
        fields.due_on = due_on unless due_on.nil?
        fields.starts_on = starts_on unless starts_on.nil?
        fields.notify = notify unless notify.nil?
        fields.repetition_schedule_attributes = repetition_schedule_attributes unless repetition_schedule_attributes.nil?
        put_fields(todo_id, settle_dates(fields, had_due_on), request_options)
      end

      # Applies a read-modify-write block to a todo: GETs the current todo,
      # yields its full writable state ({TodoFields}), and PUTs the whole
      # thing back. Clearing a field means setting it empty (+""+ / +[]+) —
      # an untouched field keeps its current value. If the block raises,
      # the edit aborts and nothing is written.
      #
      # Dates follow what Basecamp stores (SPEC.md §5): clearing +due_on+
      # clears +starts_on+ too, and a +starts_on+ on a to-do with no due date
      # becomes its +due_on+ as well. A repeating to-do keeps its schedule
      # unless the block sets +repetition_schedule_attributes+; a schedule
      # whose +frequency+ is +""+ stops it repeating.
      #
      # Not atomic — see the module docs for the GET→PUT race.
      #
      # @example
      #   account.todos.edit(todo_id: 123) do |t|
      #     t.content = "🚨 #{t.content}"
      #     t.due_on = "" # clearing = setting empty on a full object
      #   end
      #
      # @param todo_id [Integer] todo id
      # @yieldparam fields [TodoFields] the todo's writable state, to mutate in place
      # @return [Hash] the updated todo
      # @raise [ArgumentError] if no block is given
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to every generated call this makes
      def edit(todo_id:, request_options: nil)
        raise ArgumentError, "edit requires a block" unless block_given?

        fields = fields_from_todo(get(todo_id: todo_id, request_options: MergeSafe.merge_read_options(request_options)))
        had_due_on = !fields.due_on.to_s.empty?
        yield fields
        put_fields(todo_id, settle_dates(fields, had_due_on), request_options)
      end

      private

      # Derives the full writable state from a GET response.
      #
      # Every value here is resent in the full-replace PUT, so every value is
      # validated before it is read. The plain <tt>|| ""</tt> this replaced
      # turned +false+ into <tt>""</tt> — erasing the field on a call that never
      # mentioned it — and passed arrays, hashes, numbers and +true+ straight
      # through to be written verbatim. Ruby has no typed decoder between the
      # GET and this read (+get+ returns a raw Hash), so the check is explicit
      # work here rather than something the layer below already did. See
      # {MergeSafe} and #576.
      def fields_from_todo(todo)
        body = MergeSafe.require_hash(todo, record: "Todo", operation: "GetTodo", escape: ESCAPE_HATCH)
        due_on = MergeSafe.writable_string(body, "due_on", record: "Todo", escape: ESCAPE_HATCH)
        # Validated even when it is then dropped, so a malformed value still refuses the write.
        starts_on = MergeSafe.writable_string(body, "starts_on", record: "Todo", escape: ESCAPE_HATCH)
        TodoFields.new(
          content: MergeSafe.writable_string(body, "content", record: "Todo", escape: ESCAPE_HATCH),
          description: MergeSafe.writable_string(body, "description", record: "Todo", escape: ESCAPE_HATCH),
          assignee_ids: MergeSafe.writable_id_list(body, "assignees", record: "Todo", escape: ESCAPE_HATCH),
          completion_subscriber_ids: MergeSafe.writable_id_list(
            body, "completion_subscribers", record: "Todo", escape: ESCAPE_HATCH
          ),
          due_on: due_on,
          # A start date with no due date is a legacy row Basecamp heals on its
          # next save by dropping the start date (bc3 +Todo+), so it reads as no
          # start date: a write that leaves it untouched clears both dates ("").
          starts_on: due_on.to_s.empty? ? "" : starts_on,
          notify: false
        )
      end

      # The schedule as sent: a nil member is left out, here and in the
      # schedule, since a composite never puts null on the wire (SPEC.md §18).
      # A "" frequency (stop repeating) goes out as is.
      def schedule_attributes(value)
        if value.is_a?(Hash)
          value.compact.to_h do |key, member|
            [ key, key.to_s == "schedule" && member.is_a?(Hash) ? member.compact : member ]
          end
        else
          value
        end
      end

      # Makes the dates the PUT sends the dates Basecamp will store. A to-do
      # with a start date always has a due date: Basecamp's +Todo#starts_on=+
      # fills a blank due date with the start date, and a blank due date
      # clears the start date. So a start date left without a due date means
      # one of two things. When the to-do had a due date, the write cleared
      # it, and the start date goes with it. When it had none, the write set a
      # start date, and the due date becomes that day too. Nothing else is
      # touched: a start after the due date is left for the server's 422.
      def settle_dates(fields, had_due_on)
        if fields.due_on.to_s.empty? && !fields.starts_on.to_s.empty?
          if had_due_on
            fields.starts_on = ""
          else
            fields.due_on = fields.starts_on
          end
        end
        fields
      end

      # PUTs the full writable state via +replace+: content, description,
      # both ID lists and both dates are always sent, a cleared one as its
      # empty value (<tt>""</tt> for the description and the dates, a nil the
      # +edit+ block assigned included), so each clear is stated rather than
      # left to the server's handling of an omitted key, and never sent as
      # JSON null (SPEC.md §18); notify only when true; the repetition schedule
      # only when set (+nil+ is dropped by the generated call, so Basecamp keeps
      # the current schedule). After +settle_dates+ a start date never travels
      # without its due date.
      def put_fields(todo_id, fields, request_options = nil)
        %i[assignee_ids completion_subscriber_ids].each do |key|
          raise UsageError, "#{key} must be an array of person IDs; use [] to clear — a full write has no nil state" if fields[key].nil?
        end
        replace(
          todo_id: todo_id,
          content: fields.content,
          description: fields.description.nil? ? "" : fields.description,
          assignee_ids: fields.assignee_ids,
          completion_subscriber_ids: fields.completion_subscriber_ids,
          due_on: fields.due_on.to_s.empty? ? "" : fields.due_on,
          starts_on: fields.starts_on.to_s.empty? ? "" : fields.starts_on,
          notify: fields.notify ? true : nil,
          repetition_schedule_attributes: schedule_attributes(fields.repetition_schedule_attributes),
          request_options: request_options
        )
      end
    end
  end
end
