# frozen_string_literal: true

module Basecamp
  module Services
    # +update_entry+ and +edit_entry+ for schedule entries, prepended onto the
    # generated {SchedulesService} (see the +on_load+ hook in +basecamp.rb+).
    #
    # Basecamp keeps every field a schedule entry update leaves out
    # (basecamp/bc3#15113). +update_entry+ is one PUT of the fields the caller
    # set; +edit_entry+ is a GET and a PUT of the fields its block assigned.
    # Both send through the generated private +replace_entry_partial+, so
    # hooks observe the wire operations (+replace_entry+, and +get_entry+
    # before it for +edit_entry+). +replace_entry+ writes the whole writable
    # state instead: it sends an unset summary or description as <tt>""</tt>
    # and an unset +all_day+ as +false+, and leaves participants, the join
    # link and the highlight as they are when unset.
    #
    # A clear is <tt>""</tt>, <tt>[]</tt> or +false+, never JSON null:
    # <tt>participant_ids: []</tt> clears participants, <tt>url: ""</tt> the
    # join link, <tt>highlighted: false</tt> the highlight. +notify+ is a
    # directive, not state, and is sent only when true.
    #
    # The join link is written as +url+ and read back as +join_url+: the
    # response's +url+ is the entry's own Basecamp API URL. +edit_entry+ seeds
    # +url+ from +join_url+.
    #
    # == Recurring entries
    #
    # +ensure_non_recurring_event+ 302-redirects both +show+ and +update+ for a
    # recurring entry to one of its occurrences, so this route serves
    # non-recurring entries only. The SDK follows no redirect of a write (SPEC
    # section 13, "Redirect Handling"), so +replace_entry+ on a recurring
    # entry raises the 302 as an api error. +update_entry+ and +edit_entry+
    # read the entry first and refuse a read carrying a
    # +recurrence_schedule+, or another entry's id (what a transport that
    # follows the GET's redirect returns), with a UsageError before any PUT
    # (and, for +edit_entry+, before the block runs); read one occurrence with
    # +get_entry_occurrence+.
    module SchedulesExtensions
      # A schedule entry's writable fields, yielded to the {#edit_entry} block,
      # seeded from the read (+url+ from +join_url+, +participant_ids+ from
      # +participants+; +notify+ is never seeded). +notify+ rides along only
      # beside a sent stored field; assigned alone, it sends no PUT.
      #
      # Each writer records the assignment, and a field reaches the wire when
      # the block assigned it or changed it in place (compared against a copy
      # of the seeds): assigning the value the read returned still sends it.
      class ScheduleEntryFields
        MEMBERS = %i[summary starts_at ends_at description all_day participant_ids url highlighted notify].freeze

        attr_reader(*MEMBERS)

        def initialize(summary:, starts_at:, ends_at:, description:, all_day:,
                       participant_ids:, url:, highlighted:)
          @summary = summary
          @starts_at = starts_at
          @ends_at = ends_at
          @description = description
          @all_day = all_day
          @participant_ids = participant_ids
          @url = url
          @highlighted = highlighted
          @notify = nil
          @assigned = {}
          @seeds = MEMBERS.to_h { |name| [ name, Edits.seed(public_send(name)) ] }
        end

        MEMBERS.each do |name|
          define_method(:"#{name}=") do |value|
            @assigned[name] = true
            instance_variable_set(:"@#{name}", value)
          end
        end

        # Whether the block assigned +name+.
        def addressed?(name)
          @assigned.key?(name.to_sym)
        end

        # Whether the block assigned +name+ or changed it in place.
        def assigned?(name)
          addressed?(name) || public_send(name) != @seeds[name.to_sym]
        end

        # The fields assigned or changed, and their values, in member order.
        #
        # @return [Hash{Symbol => Object}]
        def assigned
          MEMBERS.select { |name| assigned?(name) }.to_h { |name| [ name, public_send(name) ] }
        end
      end

      # How each writable string or list spells "cleared" on the wire, for a
      # +nil+ the +edit_entry+ block assigns. The booleans +all_day+ and
      # +highlighted+ have none, so a +nil+ assigned to one is refused.
      CLEARED = {
        summary: "",
        starts_at: "",
        ends_at: "",
        description: "",
        participant_ids: [].freeze,
        url: ""
      }.freeze

      # Updates a schedule entry: reads it, then sends one PUT of the fields
      # given. The read is only to refuse a recurring entry (whose PUT
      # Basecamp redirects, an unexplained 302) or a read answering for
      # another entry; nothing from it is written. A +nil+ field isn't sent,
      # and Basecamp keeps it as it is; <tt>""</tt>, <tt>[]</tt> or +false+
      # clears it. Calling it with no field sends an empty body.
      #
      # @param entry_id [Integer] entry id
      # @param summary [String, nil] new summary (nil = keep current)
      # @param starts_at [String, nil] new start, a date or timestamp (nil = keep current)
      # @param ends_at [String, nil] new end, a date or timestamp (nil = keep current)
      # @param description [String, nil] new description (nil = keep current, "" clears)
      # @param all_day [Boolean, nil] new all-day flag (nil = keep current)
      # @param participant_ids [Array<Integer>, nil] replaces participants (nil = keep current, [] clears)
      # @param url [String, nil] new join link (nil = keep current, "" clears)
      # @param highlighted [Boolean, nil] new highlight (nil = keep current, false removes)
      # @param notify [Boolean, nil] notify participants; sent only when true
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the read
      #   (which always revalidates) and the write
      # @return [Hash] the updated schedule entry
      # @raise [UsageError] if the read is of a recurring entry or another entry
      def update_entry(entry_id:, summary: nil, starts_at: nil, ends_at: nil, description: nil,
                       all_day: nil, participant_ids: nil, url: nil, highlighted: nil, notify: nil,
                       request_options: nil)
        entry = get_entry(entry_id: entry_id, request_options: Edits.read_options(request_options))
        refuse_another_entrys_read(entry_id, Edits.read_body(entry), "update_entry")
        replace_entry_partial(
          entry_id: entry_id, summary: summary, starts_at: starts_at, ends_at: ends_at,
          description: description, all_day: all_day, participant_ids: participant_ids, url: url,
          highlighted: highlighted, notify: notify ? true : nil, request_options: request_options
        )
      end

      # Edits a schedule entry with a block: GETs it, yields its writable
      # fields ({ScheduleEntryFields}), and PUTs only the fields the block
      # assigned. A field the block doesn't assign isn't sent, and Basecamp
      # keeps it as it is. A block that assigns nothing sends no PUT, and
      # +edit_entry+ returns the entry it read. If the block raises, nothing
      # is written.
      #
      # A read of a recurring entry, or one that answers for another entry, is
      # refused with a UsageError before the block runs.
      #
      # @example Clear the description
      #   account.schedules.edit_entry(entry_id: 123) do |entry|
      #     entry.summary = "🚨 #{entry.summary}"
      #     entry.description = ""
      #   end
      #
      # @example Clear a join link depending on what it is
      #   account.schedules.edit_entry(entry_id: 123) do |entry|
      #     entry.url = "" if entry.url.to_s.start_with?("https://meet.example.com/")
      #   end
      #
      # @param entry_id [Integer] entry id
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the read
      #   (which always revalidates) and the write
      # @yieldparam fields [ScheduleEntryFields] the entry's writable fields, to assign
      # @return [Hash] the updated schedule entry, or the entry read when nothing was assigned
      # @raise [ArgumentError] if no block is given
      # @raise [UsageError] if the read is of a recurring entry or another entry, or the block
      #   assigns nil to all_day or highlighted
      def edit_entry(entry_id:, request_options: nil)
        raise ArgumentError, "edit_entry requires a block" unless block_given?

        entry = get_entry(entry_id: entry_id, request_options: Edits.read_options(request_options))
        fields = fields_from_entry(Edits.read_body(entry), entry_id)
        yield fields
        assigned = assigned_body(fields)
        if assigned.empty?
          entry
        else
          replace_entry_partial(entry_id: entry_id, **assigned, request_options: request_options)
        end
      end

      private

      # Seeds the fields from the read, so the block sees the current entry.
      def fields_from_entry(body, entry_id)
        refuse_another_entrys_read(entry_id, body, "edit_entry")
        ScheduleEntryFields.new(
          summary: Edits.text(body["summary"]),
          starts_at: Edits.text(body["starts_at"]),
          ends_at: Edits.text(body["ends_at"]),
          description: Edits.text(body["description"]),
          all_day: body["all_day"],
          participant_ids: Edits.person_ids(body["participants"]),
          url: Edits.text(body["join_url"]),
          highlighted: body["highlighted"]
        )
      end

      # Stops +update_entry+ before its PUT, and +edit_entry+ before the block
      # runs, on a read that is not +entry_id+'s own state. A recurring
      # entry's GET, followed to one of its occurrences, carries that
      # occurrence's fields and a +recurrence_schedule+; a read answering for
      # another id was not addressed by this call.
      def refuse_another_entrys_read(entry_id, body, composite)
        # Recurrence first: the occurrence renders its own id, so a recurring
        # entry's read fails both checks and is named for what it is.
        if !body["recurrence_schedule"].nil?
          raise UsageError.new(
            "Schedule entry #{entry_id} recurs; #{composite} serves non-recurring entries only",
            hint: "Read one occurrence with get_entry_occurrence, and change it with replace_entry_occurrence."
          )
        elsif body["id"].to_s != entry_id.to_s
          raise UsageError.new(
            "The read of schedule entry #{entry_id} answered for " \
              "#{body["id"].is_a?(Integer) ? "entry #{body["id"]}" : "no numeric id"}; " \
              "#{composite} writes only the entry it read",
            hint: "Use replace_entry to write the entry without a read."
          )
        end
      end

      # The assigned fields as +replace_entry_partial+ arguments. A +nil+
      # assigned to a string or list is sent as its clear, never as JSON null
      # (SPEC.md §18); +notify+ only when true, and only beside a stored field.
      def assigned_body(fields)
        body = fields.assigned.filter_map do |name, value|
          if name == :notify
            [ name, true ] if value
          elsif value.nil?
            [ name, CLEARED.fetch(name) { raise nil_boolean(name) } ]
          else
            [ name, value ]
          end
        end.to_h
        Edits.with_stored(body, %i[notify])
      end

      def nil_boolean(key)
        UsageError.new(
          "schedule entry #{key} must be true or false, not nil",
          hint: "#{key} is a boolean with no empty value, and a nil can't be sent. " \
            "Assign true or false, or leave the field alone."
        )
      end
    end
  end
end
