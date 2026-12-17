# frozen_string_literal: true

module Basecamp
  module Services
    # +update+ and +edit+ for todos, prepended onto the generated
    # {TodosService} (see the +on_load+ hook in +basecamp.rb+).
    #
    # Basecamp keeps every field a to-do update leaves out
    # (basecamp/bc3#15113). +update+ is one PUT of the fields the caller set;
    # +edit+ is a GET and a PUT of the fields its block assigned. Both send
    # through the generated private +replace_partial+, so hooks observe the
    # wire operations (+replace+, and +get+ before it for +edit+). +replace+
    # writes the whole writable state instead: it sends every clearable field
    # the caller leaves unset as cleared.
    #
    # Basecamp settles the dates itself: a start date fills an empty due date,
    # and clearing the due date clears the start date.
    module TodosExtensions
      # A todo's writable fields, yielded to the +edit+ block, seeded from the
      # read. Only the fields the block assigns are sent; assigning the value
      # already held still sends it. Clear a field by assigning it empty
      # (+""+ for strings and dates, +[]+ for ID lists); +nil+ assigned to a
      # string or date clears it too. Seeded strings and lists are frozen:
      # change one by assigning, not in place. +notify+ is a send directive,
      # not todo state: never seeded, and sent only when true and beside an
      # assigned stored field; assigned alone, it sends no PUT.
      # +repetition_schedule_attributes+ is write-only: never seeded, and sent
      # only when the block sets it. A schedule whose +frequency+ is +""+ stops
      # the to-do repeating: <tt>{ "schedule" => { "frequency" => "" } }</tt>.
      TodoFields = Edits.fields(
        :content, :description, :assignee_ids, :completion_subscriber_ids,
        :due_on, :starts_on, :notify, :repetition_schedule_attributes
      )

      # Updates a todo in one PUT of the fields given. A +nil+ field isn't
      # sent, and Basecamp keeps it as it is; <tt>""</tt> clears a string or
      # date and <tt>[]</tt> an ID list. A repeating to-do keeps its schedule
      # unless +repetition_schedule_attributes+ is given. Calling it with no
      # field sends an empty body.
      #
      # @param todo_id [Integer] todo id
      # @param content [String, nil] new content (nil = keep current)
      # @param description [String, nil] new description (nil = keep current, "" clears)
      # @param assignee_ids [Array, nil] complete assignee list (nil = keep current, [] clears)
      # @param completion_subscriber_ids [Array, nil] complete subscriber list (nil = keep current, [] clears)
      # @param notify [Boolean, nil] notify assignees about this write; sent only when true
      # @param due_on [String, nil] due date YYYY-MM-DD (nil = keep current, "" clears both dates)
      # @param starts_on [String, nil] start date YYYY-MM-DD (nil = keep current, "" clears)
      # @param repetition_schedule_attributes [Hash, Types::TodoRepetitionScheduleAttributes, nil]
      #   how the to-do repeats (nil = keep the current schedule). A schedule
      #   whose +frequency+ is +""+ stops the to-do repeating:
      #   <tt>{ "schedule" => { "frequency" => "" } }</tt>.
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the write
      # @return [Hash] the updated todo
      def update(todo_id:, content: nil, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        replace_partial(
          todo_id: todo_id,
          content: content,
          description: description,
          assignee_ids: assignee_ids,
          completion_subscriber_ids: completion_subscriber_ids,
          notify: notify ? true : nil,
          due_on: due_on,
          starts_on: starts_on,
          repetition_schedule_attributes: schedule_attributes(repetition_schedule_attributes),
          request_options: request_options
        )
      end

      # Edits a todo with a block: GETs it, yields its writable fields
      # ({TodoFields}), and PUTs only the fields the block assigned. A field the
      # block doesn't assign isn't sent, and Basecamp keeps it as it is. A
      # block that assigns nothing sends no PUT, and +edit+ returns the todo it
      # read. If the block raises, nothing is written.
      #
      # @example
      #   account.todos.edit(todo_id: 123) do |t|
      #     t.content = "🚨 #{t.content}"
      #     t.due_on = "" # clears the due date, and with it the start date
      #   end
      #
      # @param todo_id [Integer] todo id
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the read
      #   (which always revalidates) and the write
      # @yieldparam fields [TodoFields] the todo's writable fields, to assign
      # @return [Hash] the updated todo, or the todo read when nothing was assigned
      # @raise [ArgumentError] if no block is given
      # @raise [UsageError] if the block assigns nil to an ID list
      def edit(todo_id:, request_options: nil)
        raise ArgumentError, "edit requires a block" unless block_given?

        todo = get(todo_id: todo_id, request_options: Edits.read_options(request_options))
        fields = fields_from_todo(todo)
        yield fields
        body = assigned_body(fields)
        if body.empty?
          todo
        else
          replace_partial(todo_id: todo_id, **body, request_options: request_options)
        end
      end

      private

      # Seeds the fields from the read, so the block sees the current todo.
      def fields_from_todo(todo)
        body = Edits.read_body(todo)
        TodoFields.new(
          content: Edits.text(body["content"]),
          description: Edits.text(body["description"]),
          assignee_ids: Edits.person_ids(body["assignees"]),
          completion_subscriber_ids: Edits.person_ids(body["completion_subscribers"]),
          due_on: Edits.text(body["due_on"]),
          starts_on: Edits.text(body["starts_on"])
        )
      end

      # The assigned fields as +replace_partial+ arguments. A +nil+ assigned
      # to a string or date is sent as <tt>""</tt>, never as JSON null (SPEC.md
      # §18); +notify+ only when true, and only beside a stored field; the
      # schedule only when set.
      def assigned_body(fields)
        body = fields.assigned.filter_map do |name, value|
          case name
          when :assignee_ids, :completion_subscriber_ids
            raise UsageError, "#{name} must be an array of person IDs; use [] to clear" if value.nil?

            [ name, value ]
          when :notify
            [ name, true ] if value
          when :repetition_schedule_attributes
            [ name, schedule_attributes(value) ] unless value.nil?
          else
            [ name, value.nil? ? "" : value ]
          end
        end.to_h
        Edits.with_stored(body, %i[notify])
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
    end
  end
end
