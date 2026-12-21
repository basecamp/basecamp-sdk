# frozen_string_literal: true

module Basecamp
  module Services
    # +update+ and +edit+ for documents, prepended onto the generated
    # {DocumentsService} (see the +on_load+ hook in +basecamp.rb+).
    #
    # Basecamp keeps every field a document update leaves out
    # (basecamp/bc3#15113). +update+ is one PUT of the fields the caller set;
    # +edit+ is a GET and a PUT of the fields its block assigned. Both send
    # through the generated private +replace_partial+, so hooks observe the
    # wire operations (+replace+, and +get+ before it for +edit+). +replace+
    # writes the whole writable state instead: it sends an unset title or
    # content as cleared. A cleared title reads back as <tt>"Untitled"</tt>.
    module DocumentsExtensions
      # A document's writable fields, yielded to the +edit+ block, seeded from
      # the read: +title+ and +content+. Only the fields the block assigns are
      # sent; assigning the value already held still sends it. Clear a field
      # by assigning <tt>""</tt> (or +nil+).
      DocumentFields = Edits.fields(:title, :content)

      # Updates a document in one PUT of the fields given. A +nil+ field isn't
      # sent, and Basecamp keeps it as it is; <tt>""</tt> clears it. Calling it
      # with no field sends an empty body.
      #
      # It reads nothing, so without +content_version+ it overwrites an edit
      # someone saved after your read. Pass the <tt>"content_version"</tt> of
      # that read to have the update refused instead. Never pass one fetched just
      # to send: a fresh version always matches.
      #
      # @param document_id [Integer] document id
      # @param title [String, nil] new title (nil = keep current, "" clears)
      # @param content [String, nil] new content (nil = keep current, "" clears)
      # @param content_version [String, nil] the version of the read this update is based on (nil = unchecked)
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the write
      # @return [Hash] the updated document
      # @raise [ContentVersionConflictError] if the document was edited after that read; nothing is saved
      def update(document_id:, title: nil, content: nil, content_version: nil, request_options: nil)
        replace_partial(document_id: document_id, title: title, content: content, content_version: content_version,
          request_options: request_options)
      end

      # Edits a document with a block: GETs it, yields its writable fields
      # ({DocumentFields}), and PUTs only the fields the block assigned. A field
      # the block doesn't assign isn't sent, and Basecamp keeps it as it is. A
      # block that assigns nothing sends no PUT, and +edit+ returns the
      # document it read. If the block raises, nothing is written.
      #
      # The PUT carries the +content_version+ the GET read. If anyone edits the
      # title or content between the two, +edit+ raises
      # {ContentVersionConflictError} and saves nothing, whichever field the
      # block assigned. Call +edit+ again to run the block on the document as it
      # is now; +edit+ never does so by itself.
      #
      # @example
      #   account.documents.edit(document_id: 123) do |doc|
      #     doc.title = "🚨 #{doc.title}"
      #     doc.content = "" # clears the content
      #   end
      #
      # @param document_id [Integer] document id
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the read
      #   (which always revalidates) and the write
      # @yieldparam fields [DocumentFields] the document's writable fields, to assign
      # @return [Hash] the updated document, or the document read when nothing was assigned
      # @raise [ArgumentError] if no block is given
      # @raise [ContentVersionConflictError] if the document was edited between the read and the write
      def edit(document_id:, request_options: nil)
        raise ArgumentError, "edit requires a block" unless block_given?

        document = get(document_id: document_id, request_options: Edits.read_options(request_options))
        body = Edits.read_body(document)
        fields = DocumentFields.new(title: Edits.text(body["title"]), content: Edits.text(body["content"]))
        yield fields
        # A nil assigned is sent as "", never as JSON null (SPEC.md §18).
        assigned = fields.assigned.transform_values { |value| value.nil? ? "" : value }
        if assigned.empty?
          document
        else
          replace_partial(document_id: document_id, **assigned, content_version: body["content_version"],
            request_options: request_options)
        end
      end
    end
  end
end
