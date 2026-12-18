# frozen_string_literal: true

module Basecamp
  module Services
    # What the +edit+ composites share (SPEC.md section 18): the options for
    # the read an edit makes, the fields struct that records what its block
    # assigned, and reading person ids off that read.
    #
    # An edit GETs the record, yields its writable fields, and PUTs only the
    # fields the block assigned or changed in place. Basecamp keeps every
    # field an update leaves out (basecamp/bc3#15113), so a field the block
    # left alone stays as it is on the server, whatever another client wrote
    # to it meanwhile.
    module Edits
      module_function

      # The options for the read an edit makes before its write (SPEC §18
      # rule 7): the caller's values, headers and configure, with Cache-Control
      # replaced by no-cache, so any cache beneath the SDK (an app executor's
      # included) revalidates and the block sees the current record. The write
      # keeps the caller's options as given.
      #
      # @param options [RequestOptions, nil]
      # @return [RequestOptions]
      def read_options(options)
        base = RequestOptions.check!(options) || RequestOptions::EMPTY
        headers = base.headers.reject { |name, _| name.casecmp?("Cache-Control") }.merge("Cache-Control" => "no-cache")
        RequestOptions.new(values: base.values, headers: headers, configure: base.configure, freshness: base.freshness)
      end

      # A keyword-initialized Struct of +members+ that records each member
      # assigned, through its setter or <tt>[]=</tt>, and keeps a copy of the
      # values it was seeded with by +new+ (seeding is not an assignment).
      # {Assignments#assigned} is every member assigned or changed since:
      # assigning the value already held still counts, since the read can lag
      # what Basecamp holds, and so does an in-place change
      # (<tt>t.assignee_ids << 5</tt>, <tt>t.content << "!"</tt>).
      #
      # @return [Class] the Struct class
      def fields(*members)
        Struct.new(*members, keyword_init: true).tap do |struct|
          struct.prepend(Assignments)
          struct.prepend(Module.new do
            members.each { |member| define_method(:"#{member}=") { |value| self[member] = value } }
          end)
        end
      end

      # The person ids of a list of people as read, for seeding an edit's
      # fields. A null person, or one with no
      # +id+, is the zero person 0, as SPEC §10 ("Person Ids Off the Wire")
      # maps both, so a block that reassigns the list writes back the list it
      # read. Anything else that isn't a person with a readable id is left out.
      #
      # @param people [Array<Hash>, nil]
      # @return [Array<Integer>]
      def person_ids(people)
        if people.is_a?(Array)
          people.filter_map { |person| person_id(person) }
        else
          []
        end
      end

      # One read person's id for {Edits.person_ids}.
      def person_id(person)
        if person.nil? || (person.is_a?(Hash) && !person.key?("id"))
          0
        elsif person.is_a?(Hash)
          Ids.person_from_wire(person["id"])
        end
      end

      # A text or date field as seeded: a null read seeds <tt>""</tt>, so the
      # block sees a string (<tt>t.starts_on.empty?</tt>) whatever the
      # read held. Seeding is not an assignment, so nothing is sent for it.
      def text(value)
        seed(value.nil? ? "" : value)
      end

      # A value as seeded into an edit's fields: strings and arrays copied,
      # so an in-place change in the block never reaches the read it returns.
      def seed(value)
        case value
        when String then value.dup
        when Array then value.map { |member| seed(member) }
        else value
        end
      end

      # The body an edit sends, or none when it holds only directives: a
      # directive (+notify+) rides along with a stored field and never on its
      # own decides that an edit writes.
      #
      # @param body [Hash{Symbol => Object}]
      # @param directives [Array<Symbol>]
      # @return [Hash{Symbol => Object}]
      def with_stored(body, directives)
        (body.keys - directives).empty? ? {} : body
      end

      # The body of a read made before a write, refused when it isn't an
      # object (the schedule entry update reads one too): seeding the
      # fields from nothing would show the block empty values, and a block
      # that builds on one (<tt>t.title = "x #{t.title}"</tt>) would write
      # the loss back.
      #
      # @raise [ApiError] when the read isn't an object
      def read_body(read)
        if read.is_a?(Hash)
          read
        else
          raise ReadErrors.malformed("The read before a write is not an object: #{ReadErrors.describe(read)}",
            "Nothing was written.")
        end
      end

      # Assignment and change recording for {Edits.fields} structs.
      module Assignments
        def initialize(...)
          super
          @seeds = to_h.transform_values { |value| Edits.seed(value) }
        end

        def []=(key, value)
          result = super
          assigned_members << (key.is_a?(Integer) ? members.fetch(key) : key.to_sym)
          result
        end

        # Whether the block assigned +member+.
        def assigned?(member)
          assigned_members.include?(member.to_sym)
        end

        # The members assigned or changed since seeding, and their values, in
        # member order.
        #
        # @return [Hash{Symbol => Object}]
        def assigned
          to_h.select { |member, value| assigned_members.include?(member) || value != @seeds[member] }
        end

        def initialize_copy(source)
          super
          @assigned_members = assigned_members.dup
        end

        private

        def assigned_members
          @assigned_members ||= Set.new
        end
      end
    end
  end
end
