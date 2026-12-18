# frozen_string_literal: true

module Basecamp
  module Services
    # +update+ and +edit+ for todolists (and todolist groups), prepended onto
    # the generated {TodolistsService} (see the +on_load+ hook in
    # +basecamp.rb+).
    #
    # Basecamp keeps every field a todolist update leaves out
    # (basecamp/bc3#15113). +update+ is one PUT of the fields the caller set;
    # +edit+ is a GET and a PUT of the fields its block assigned. Both send
    # through the generated private +replace_partial+, so hooks observe the
    # wire operations (+replace+, and +get+ before it for +edit+). +replace+
    # writes the whole writable state instead: it sends an unset description
    # as cleared. A group is a todolist on this route, and takes the same path.
    module TodolistsExtensions
      # A todolist's writable fields, yielded to the +edit+ block, seeded from
      # the read. Only the fields the block assigns are sent; assigning the
      # value already held still sends it. Clear the description by assigning
      # <tt>""</tt> (or +nil+).
      #
      # +track_todolist+ is an instruction rather than state, and write-only:
      # never seeded, because no response says whether a list is tracked. Set
      # +true+ to plot the list on the project's hill chart or +false+ to take
      # it off; left nil, it isn't sent and nothing changes. A string changed
      # in place (<tt>list.name << "!"</tt>) is sent, like one assigned.
      TodolistFields = Edits.fields(:name, :description, :track_todolist)

      # Updates a todolist in one PUT of the fields given. A +nil+ field isn't
      # sent, and Basecamp keeps it as it is; <tt>""</tt> clears the
      # description. Calling it with no field sends an empty body.
      #
      # @param id [Integer] todolist id
      # @param name [String, nil] new name (nil = keep current); Basecamp refuses a blank one with 422
      # @param description [String, nil] new description (nil = keep current, "" clears)
      # @param track_todolist [Boolean, nil] true plots the list on the project's hill chart,
      #   false takes it off, nil leaves it as it is
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the write
      # @return [Hash] the updated todolist
      def update(id:, name: nil, description: nil, track_todolist: nil, request_options: nil)
        replace_partial(
          id: id, name: name, description: description, track_todolist: track_todolist,
          request_options: request_options
        )
      end

      # Edits a todolist with a block: GETs it, yields its writable fields
      # ({TodolistFields}), and PUTs only the fields the block assigned. A field
      # the block doesn't assign isn't sent, and Basecamp keeps it as it is. A
      # block that assigns nothing sends no PUT, and +edit+ returns the
      # todolist it read. If the block raises, nothing is written.
      #
      # @example
      #   account.todolists.edit(id: 123) do |list|
      #     list.name = "🚨 #{list.name}"
      #     list.description = "" # clears the description
      #   end
      #
      # @param id [Integer] todolist id
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the read
      #   (which always revalidates) and the write
      # @yieldparam fields [TodolistFields] the todolist's writable fields, to assign
      # @return [Hash] the updated todolist, or the todolist read when nothing was assigned
      # @raise [ArgumentError] if no block is given
      def edit(id:, request_options: nil)
        raise ArgumentError, "edit requires a block" unless block_given?

        todolist = get(id: id, request_options: Edits.read_options(request_options))
        body = Edits.read_body(todolist)
        fields = TodolistFields.new(name: Edits.text(body["name"]), description: Edits.text(body["description"]))
        yield fields
        assigned = assigned_body(fields, body["name"])
        if assigned.empty?
          todolist
        else
          replace_partial(id: id, **assigned, request_options: request_options)
        end
      end

      private

      # The assigned fields as +replace_partial+ arguments. A +nil+ assigned to
      # the name or description is sent as <tt>""</tt>, never as JSON null
      # (SPEC.md §18); a +nil+ +track_todolist+ isn't sent.
      def assigned_body(fields, read_name)
        body = fields.assigned.filter_map do |name, value|
          if name == :track_todolist
            [ name, value ] unless value.nil?
          else
            [ name, value.nil? ? "" : value ]
          end
        end.to_h
        # The one place edit sends a field the block didn't assign: a
        # track_todolist assigned alone must still toggle tracking, and
        # Basecamp refuses a body of track_todolist alone (400), so the name
        # as read goes beside it.
        if body.keys == %i[track_todolist]
          { name: read_name, track_todolist: body[:track_todolist] }
        else
          body
        end
      end
    end
  end
end
