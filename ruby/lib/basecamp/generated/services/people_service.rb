# frozen_string_literal: true

module Basecamp
  module Services
    # Service for People operations
    #
    # @generated from OpenAPI spec
    class PeopleService < BaseService

      # List the people, and optionally the groups, who can be mentioned or assigned
      # @param project_id [Integer] project id ID
      # @param people_scope [String, nil] `users` for everyone, clients included, or `team_users` to leave out
      #   clients. Omitted or unrecognized, `users`.
      # @param include_groups [Boolean, nil] Follow the people with the account's groups that have someone among them.
      # @param exclude_agents [Boolean, nil] Leave out agents.
      # @param mentionable [Boolean, nil] Picking people to mention: a project template, where mentions aren't
      #   allowed, answers an empty list.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def list_project_autocompletables(project_id:, people_scope: nil, include_groups: nil, exclude_agents: nil, mentionable: nil, request_options: nil)
        with_operation(service: "people", operation: "list_project_autocompletables", is_mutation: false, project_id: project_id) do
          http_get("/autocompletables/buckets/#{project_id}/people.json", params: compact_query_params(people_scope: people_scope, include_groups: include_groups, exclude_agents: exclude_agents, mentionable: mentionable), operation: "ListProjectAutocompletables", request_options: request_options).json(operation: "ListProjectAutocompletables")
        end
      end

      # List all account users who can be pinged
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_pingable(max_items: nil, request_options: nil)
        wrap_paginated(service: "people", operation: "list_pingable", is_mutation: false) do
          paginate("/circles/people.json", operation: "ListPingablePeople", max_items: max_items, request_options: request_options)
        end
      end

      # List all account users who can be pinged
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_pingable_page(continuation: nil, request_options: nil)
        with_operation(service: "people", operation: "list_pingable", is_mutation: false) do
          read_page("/circles/people.json", operation: "ListPingablePeople", continuation: continuation, request_options: request_options)
        end
      end

      # Upload or replace the caller's own avatar (returns 204 No Content).
      # @param io [IO, String] File data to upload (IO object or string)
      # @param filename [String] Display name for the uploaded file
      # @param content_type [String] MIME type of the file (e.g., "image/png")
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_my_avatar(io:, filename:, content_type:, request_options: nil)
        with_operation(service: "people", operation: "update_my_avatar", is_mutation: true) do
          http_put_multipart("/my/avatar.json", io: io, filename: filename, content_type: content_type, field: "avatar", request_options: request_options, operation: "UpdateMyAvatar")
          nil
        end
      end

      # Remove the caller's own avatar, leaving their initials (returns 204 No Content).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_my_avatar(request_options: nil)
        with_operation(service: "people", operation: "delete_my_avatar", is_mutation: true) do
          http_delete("/my/avatar.json", request_options: request_options, operation: "DeleteMyAvatar")
          nil
        end
      end

      # Get the current user's preferences
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_preferences(request_options: nil)
        with_operation(service: "people", operation: "get_my_preferences", is_mutation: false) do
          http_get("/my/preferences.json", operation: "GetMyPreferences", request_options: request_options).json(operation: "GetMyPreferences")
        end
      end

      # Update the current user's preferences.
      # @param person [Hash] person
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_my_preferences(person:, request_options: nil)
        with_operation(service: "people", operation: "update_my_preferences", is_mutation: true) do
          http_put("/my/preferences.json", body: compact_params(person: person), operation: "UpdateMyPreferences", request_options: request_options).json(operation: "UpdateMyPreferences")
        end
      end

      # Get the current authenticated user's profile
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def my_profile(request_options: nil)
        with_operation(service: "people", operation: "my_profile", is_mutation: false) do
          http_get("/my/profile.json", operation: "GetMyProfile", request_options: request_options).json(operation: "GetMyProfile")
        end
      end

      # Update the current authenticated user's profile (returns 204 No Content)
      # @param name [String, nil] name
      # @param email_address [String, nil] The person's login address. A Basecamp API token (`bc_at_…`) can't change
      #   it: a different address is refused with 403 and nothing is saved. Change it
      #   in Basecamp on the web.
      # @param title [String, nil] title
      # @param bio [String, nil] bio
      # @param location [String, nil] location
      # @param time_zone_name [String, nil] time zone name
      # @param first_week_day [String, nil] first week day
      # @param time_format [String, nil] time format
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_my_profile(name: nil, email_address: nil, title: nil, bio: nil, location: nil, time_zone_name: nil, first_week_day: nil, time_format: nil, request_options: nil)
        with_operation(service: "people", operation: "update_my_profile", is_mutation: true) do
          http_put("/my/profile.json", body: compact_params(name: name, email_address: email_address, title: title, bio: bio, location: location, time_zone_name: time_zone_name, first_week_day: first_week_day, time_format: time_format), request_options: request_options, operation: "UpdateMyProfile")
          nil
        end
      end

      # List all people visible to the current user
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "people", operation: "list", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/people.json", params: params, operation: "ListPeople", max_items: max_items, request_options: request_options)
        end
      end

      # List all people visible to the current user
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "people", operation: "list", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/people.json", params: params, operation: "ListPeople", continuation: continuation, request_options: request_options)
        end
      end

      # Get a person by ID
      # @param person_id [Integer] person id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(person_id:, request_options: nil)
        with_operation(service: "people", operation: "get", is_mutation: false, resource_id: person_id) do
          http_get("/people/#{person_id}.json", operation: "GetPerson", request_options: request_options).json(operation: "GetPerson")
        end
      end

      # Get the out of office status for a person
      # @param person_id [Integer] person id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_out_of_office(person_id:, request_options: nil)
        with_operation(service: "people", operation: "get_out_of_office", is_mutation: false, resource_id: person_id) do
          http_get("/people/#{person_id}/out_of_office.json", operation: "GetOutOfOffice", request_options: request_options).json(operation: "GetOutOfOffice")
        end
      end

      # Enable or replace out of office for a person.
      # @param person_id [Integer] person id ID
      # @param out_of_office [Hash] out of office
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def enable_out_of_office(person_id:, out_of_office:, request_options: nil)
        with_operation(service: "people", operation: "enable_out_of_office", is_mutation: true, resource_id: person_id) do
          http_post("/people/#{person_id}/out_of_office.json", body: compact_params(out_of_office: out_of_office), operation: "EnableOutOfOffice", request_options: request_options).json(operation: "EnableOutOfOffice")
        end
      end

      # Disable out of office for a person.
      # @param person_id [Integer] person id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def disable_out_of_office(person_id:, request_options: nil)
        with_operation(service: "people", operation: "disable_out_of_office", is_mutation: true, resource_id: person_id) do
          http_delete("/people/#{person_id}/out_of_office.json", request_options: request_options, operation: "DisableOutOfOffice")
          nil
        end
      end

      # Enable clients on a project so client users can be added to it
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def enable_project_clients(project_id:, request_options: nil)
        with_operation(service: "people", operation: "enable_project_clients", is_mutation: true, project_id: project_id) do
          http_post("/projects/#{project_id}/client_enablement.json", operation: "EnableProjectClients", request_options: request_options).json(operation: "EnableProjectClients")
        end
      end

      # Disable clients on a project
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def disable_project_clients(project_id:, request_options: nil)
        with_operation(service: "people", operation: "disable_project_clients", is_mutation: true, project_id: project_id) do
          http_delete("/projects/#{project_id}/client_enablement.json", operation: "DisableProjectClients", request_options: request_options).json(operation: "DisableProjectClients")
        end
      end

      # List all active people on a project
      # @param project_id [Integer] project id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_for_project(project_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "people", operation: "list_for_project", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          paginate("/projects/#{project_id}/people.json", params: params, operation: "ListProjectPeople", max_items: max_items, request_options: request_options)
        end
      end

      # List all active people on a project
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param project_id [Integer] project id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_for_project_page(project_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "people", operation: "list_for_project", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          read_page("/projects/#{project_id}/people.json", params: params, operation: "ListProjectPeople", continuation: continuation, request_options: request_options)
        end
      end

      # Update project client access (grant/revoke/create client users)
      # @param project_id [Integer] project id ID
      # @param grant [Array, nil] Existing client people IDs to add to the project.
      # @param revoke [Array, nil] Client people IDs to remove from the project.
      # @param create [Array, nil] New clients to invite by email.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_project_client_access(project_id:, grant: nil, revoke: nil, create: nil, request_options: nil)
        with_operation(service: "people", operation: "update_project_client_access", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}/people/client_users.json", body: compact_params(grant: grant, revoke: revoke, create: create), operation: "UpdateProjectClientAccess", request_options: request_options).json(operation: "UpdateProjectClientAccess")
        end
      end

      # Update project access (grant/revoke/create people)
      # @param project_id [Integer] project id ID
      # @param grant [Array, nil] grant
      # @param revoke [Array, nil] revoke
      # @param create [Array, nil] create
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_project_access(project_id:, grant: nil, revoke: nil, create: nil, request_options: nil)
        with_operation(service: "people", operation: "update_project_access", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}/people/users.json", body: compact_params(grant: grant, revoke: revoke, create: create), operation: "UpdateProjectAccess", request_options: request_options).json(operation: "UpdateProjectAccess")
        end
      end

      # List people who can be assigned todos
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def list_assignable(request_options: nil)
        with_operation(service: "people", operation: "list_assignable", is_mutation: false) do
          http_get("/reports/todos/assigned.json", operation: "ListAssignablePeople", request_options: request_options).json(operation: "ListAssignablePeople")
        end
      end
    end
  end
end
