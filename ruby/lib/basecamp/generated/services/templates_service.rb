# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Templates operations
    #
    # @generated from OpenAPI spec
    class TemplatesService < BaseService

      # Templatify a to-do list or card table
      # @param bucket_id [Integer] bucket id ID
      # @param recording_id [Integer] The to-do list or card table to templatify. Anything else is a 403.
      # @param template_name [String, nil] What to call the template. Defaults to the source recording's own title.
      # @param copy_comments [Boolean, nil] Carry the comments across.
      # @param copy_assignments [Boolean, nil] Carry assignees and the people involved across, adding them to the library
      #   if they are not already there.
      # @param move_cards_to_triage [Boolean, nil] Gather the cards into Triage. Card tables only, and ignored otherwise.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_templatification(bucket_id:, recording_id:, template_name: nil, copy_comments: nil, copy_assignments: nil, move_cards_to_triage: nil, request_options: nil)
        with_operation(service: "templates", operation: "create_templatification", is_mutation: true, project_id: bucket_id, resource_id: recording_id) do
          http_post("/buckets/#{bucket_id}/recordings/#{recording_id}/templatifications.json", body: compact_params(template_name: template_name, copy_comments: copy_comments, copy_assignments: copy_assignments, move_cards_to_triage: move_cards_to_triage), operation: "CreateTemplatification", request_options: request_options).json(operation: "CreateTemplatification")
        end
      end

      # Get a templatification
      # @param bucket_id [Integer] bucket id ID
      # @param recording_id [Integer] recording id ID
      # @param templatification_id [Integer] templatification id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_templatification(bucket_id:, recording_id:, templatification_id:, request_options: nil)
        with_operation(service: "templates", operation: "get_templatification", is_mutation: false, project_id: bucket_id, resource_id: templatification_id) do
          http_get("/buckets/#{bucket_id}/recordings/#{recording_id}/templatifications/#{templatification_id}.json", operation: "GetTemplatification", request_options: request_options).json(operation: "GetTemplatification")
        end
      end

      # Get the account's card table templates
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_library_card_tables(request_options: nil)
        with_operation(service: "templates", operation: "get_library_card_tables", is_mutation: false) do
          http_get("/template_library/card_tables.json", operation: "GetTemplateLibraryCardTables", request_options: request_options).json(operation: "GetTemplateLibraryCardTables")
        end
      end

      # Create a card table template with the default columns
      # @param name [String] The template's name. Write-only: the response carries it as `title`.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_library_card_table(name:, request_options: nil)
        with_operation(service: "templates", operation: "create_library_card_table", is_mutation: true) do
          http_post("/template_library/card_tables.json", body: compact_params(name: name), operation: "CreateTemplateLibraryCardTable", request_options: request_options).json(operation: "CreateTemplateLibraryCardTable")
        end
      end

      # Start copying a to-do list or card table template into a project
      # @param template_recording_id [Integer] The to-do list or card table in the library to copy.
      # @param destination_project_id [Integer, nil] The destination project. Basecamp resolves the container from the
      #   template's kind, so a caller naming a project needs to know nothing about
      #   docks or to-do sets. Supply this or destination_parent_id; if both are
      #   sent, destination_parent_id wins.
      # @param destination_parent_id [Integer, nil] The container to copy into, for a caller that already holds one: the
      #   project's to-do set for a to-do list template, or its dock for a card
      #   table. A caller who may not edit it gets 404, not 403.
      # @param adding_people_confirmed [Boolean, nil] Confirm granting destination-project access to people referenced by the template.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_library_copy(template_recording_id:, destination_project_id: nil, destination_parent_id: nil, adding_people_confirmed: nil, request_options: nil)
        with_operation(service: "templates", operation: "create_library_copy", is_mutation: true) do
          http_post("/template_library/copies.json", body: compact_params(template_recording_id: template_recording_id, destination_project_id: destination_project_id, destination_parent_id: destination_parent_id, adding_people_confirmed: adding_people_confirmed), operation: "CreateTemplateLibraryCopy", request_options: request_options).json(operation: "CreateTemplateLibraryCopy")
        end
      end

      # Get the current status of a to-do list template copy
      # @param copy_id [Integer] copy id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_library_copy(copy_id:, request_options: nil)
        with_operation(service: "templates", operation: "get_library_copy", is_mutation: false, resource_id: copy_id) do
          http_get("/template_library/copies/#{copy_id}.json", operation: "GetTemplateLibraryCopy", request_options: request_options).json(operation: "GetTemplateLibraryCopy")
        end
      end

      # Get the account's to-do list templates
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_library_todolists(request_options: nil)
        with_operation(service: "templates", operation: "get_library_todolists", is_mutation: false) do
          http_get("/template_library/todolists.json", operation: "GetTemplateLibraryTodolists", request_options: request_options).json(operation: "GetTemplateLibraryTodolists")
        end
      end

      # Create an empty to-do list template
      # @param name [String] What to call the template.
      # @param description [String, nil] Rich text describing the template.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_library_todolist(name:, description: nil, request_options: nil)
        with_operation(service: "templates", operation: "create_library_todolist", is_mutation: true) do
          http_post("/template_library/todolists.json", body: compact_params(name: name, description: description), operation: "CreateTemplateLibraryTodolist", request_options: request_options).json(operation: "CreateTemplateLibraryTodolist")
        end
      end

      # List all templates visible to the current user
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(status: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "templates", operation: "list", is_mutation: false) do
          params = compact_query_params(status: status, page: page)
          paginate("/templates.json", params: params, operation: "ListTemplates", max_items: max_items, request_options: request_options)
        end
      end

      # List all templates visible to the current user
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(status: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "templates", operation: "list", is_mutation: false) do
          params = compact_query_params(status: status, page: page)
          read_page("/templates.json", params: params, operation: "ListTemplates", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new template
      # @param name [String] name
      # @param description [String, nil] description
      # @param anchor_kind [String, nil] What the template's dates count from: start (the default) counts weeks
      #   from the template's first week, deadline counts them from the week of
      #   the deadline. Basecamp refuses any other value with a 422.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(name:, description: nil, anchor_kind: nil, request_options: nil)
        with_operation(service: "templates", operation: "create", is_mutation: true) do
          http_post("/templates.json", body: compact_params(name: name, description: description, anchor_kind: anchor_kind), operation: "CreateTemplate", request_options: request_options).json(operation: "CreateTemplate")
        end
      end

      # Get a single template by id
      # @param template_id [Integer] template id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(template_id:, request_options: nil)
        with_operation(service: "templates", operation: "get", is_mutation: false, resource_id: template_id) do
          http_get("/templates/#{template_id}.json", operation: "GetTemplate", request_options: request_options).json(operation: "GetTemplate")
        end
      end

      # Update an existing template
      # @param template_id [Integer] template id ID
      # @param name [String, nil] name
      # @param description [String, nil] description
      # @param anchor_kind [String, nil] What the template's dates count from: start or deadline. Changing it
      #   moves the template's dates by whole weeks: to deadline, so that its
      #   latest date falls in the deadline week; to start, so that its earliest
      #   date falls in the first week. The kind and the dates change together
      #   shortly after the response; until then the template reads moving and
      #   refuses another change of kind, a project construction and a copy with
      #   a 422. Basecamp refuses any other value with a 422.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(template_id:, name: nil, description: nil, anchor_kind: nil, request_options: nil)
        with_operation(service: "templates", operation: "update", is_mutation: true, resource_id: template_id) do
          http_put("/templates/#{template_id}.json", body: compact_params(name: name, description: description, anchor_kind: anchor_kind), operation: "UpdateTemplate", request_options: request_options).json(operation: "UpdateTemplate")
        end
      end

      # Delete a template (trash it)
      # @param template_id [Integer] template id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(template_id:, request_options: nil)
        with_operation(service: "templates", operation: "delete", is_mutation: true, resource_id: template_id) do
          http_delete("/templates/#{template_id}.json", request_options: request_options, operation: "DeleteTemplate")
          nil
        end
      end

      # Create a project from a template (asynchronous)
      # @param template_id [Integer] template id ID
      # @param project [Hash] project
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_project(template_id:, project:, request_options: nil)
        with_operation(service: "templates", operation: "create_project", is_mutation: true, resource_id: template_id) do
          http_post("/templates/#{template_id}/project_constructions.json", body: compact_params(project: project), operation: "CreateProjectFromTemplate", request_options: request_options).json(operation: "CreateProjectFromTemplate")
        end
      end

      # Get the status of a project construction
      # @param template_id [Integer] template id ID
      # @param construction_id [Integer] construction id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_construction(template_id:, construction_id:, request_options: nil)
        with_operation(service: "templates", operation: "get_construction", is_mutation: false, resource_id: construction_id) do
          http_get("/templates/#{template_id}/project_constructions/#{construction_id}.json", operation: "GetProjectConstruction", request_options: request_options).json(operation: "GetProjectConstruction")
        end
      end
    end
  end
end
