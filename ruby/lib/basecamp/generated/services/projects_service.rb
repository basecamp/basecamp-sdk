# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Projects operations
    #
    # @generated from OpenAPI spec
    class ProjectsService < BaseService

      # Star a bucket (a project or a folder) on the current user's home page.
      # @param bucket_id [Integer] bucket id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def star_bucket(bucket_id:, request_options: nil)
        with_operation(service: "projects", operation: "star_bucket", is_mutation: true, project_id: bucket_id) do
          http_post("/buckets/#{bucket_id}/stars.json", request_options: request_options, operation: "StarBucket")
          nil
        end
      end

      # Star a bucket (a project or a folder) on the current user's home page.
      #
      # Sent to a server-provided Star link rather than built from ids: the
      # same request, hooks and response as {#star_bucket} (SPEC.md section 24).
      # @param link [Basecamp::Links::StarLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Star link for this client's
      #   origin and account; nothing is sent
      def star_bucket_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::StarLink)
        with_operation(service: "projects", operation: "star_bucket", is_mutation: true) do
          http_post(url, request_options: request_options, operation: "StarBucket")
          nil
        end
      end

      # Remove the current user's star from a bucket (a project or a folder).
      # @param bucket_id [Integer] bucket id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unstar_bucket(bucket_id:, request_options: nil)
        with_operation(service: "projects", operation: "unstar_bucket", is_mutation: true, project_id: bucket_id) do
          http_delete("/buckets/#{bucket_id}/stars.json", request_options: request_options, operation: "UnstarBucket")
          nil
        end
      end

      # Remove the current user's star from a bucket (a project or a folder).
      #
      # Sent to a server-provided Star link rather than built from ids: the
      # same request, hooks and response as {#unstar_bucket} (SPEC.md section 24).
      # @param link [Basecamp::Links::StarLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Star link for this client's
      #   origin and account; nothing is sent
      def unstar_bucket_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::StarLink)
        with_operation(service: "projects", operation: "unstar_bucket", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "UnstarBucket")
          nil
        end
      end

      # Join the current person to an all-access project. A 302 error means they're already on it.
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def join_project(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "join_project", is_mutation: true, project_id: project_id) do
          http_post("/buckets/#{project_id}/admissions.json", request_options: request_options, operation: "JoinProject")
          nil
        end
      end

      # Get the current user's home screen: the projects on it (pinned first, then
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_home(request_options: nil)
        with_operation(service: "projects", operation: "get_home", is_mutation: false) do
          http_get("/home.json", operation: "GetHome", request_options: request_options).json(operation: "GetHome")
        end
      end

      # List the projects the current user has most recently visited, most recent visit first.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def list_recent_projects(request_options: nil)
        with_operation(service: "projects", operation: "list_recent_projects", is_mutation: false) do
          http_get("/my/recent_projects.json", operation: "ListRecentProjects", request_options: request_options).json(operation: "ListRecentProjects")
        end
      end

      # List projects (active by default; optionally archived/trashed)
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(status: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "projects", operation: "list", is_mutation: false) do
          params = compact_query_params(status: status, page: page)
          paginate("/projects.json", params: params, operation: "ListProjects", max_items: max_items, request_options: request_options)
        end
      end

      # List projects (active by default; optionally archived/trashed)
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
        with_operation(service: "projects", operation: "list", is_mutation: false) do
          params = compact_query_params(status: status, page: page)
          read_page("/projects.json", params: params, operation: "ListProjects", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new project
      # @param name [String] name
      # @param description [String, nil] description
      # @param color [String, nil] The project's color, used for it on calendars: white, red, orange,
      #   yellow, green, blue, aqua, purple, gray, pink or brown. Omitted, Basecamp
      #   derives one from the project's name. Basecamp answers a value outside the enum
      #   with a server error, not a validation error.
      # @param purpose [String, nil] What kind of project it is: `topic` (a regular project, the default),
      #   `team`, or `company_hq` (the account's Company HQ, at most one per
      #   account; a second answers 422). BC3's enum also has `guide`, which marks
      #   a project as a sample nobody can edit afterwards, so it isn't offered.
      # @param admissions [String, nil] Who may join a project without an invitation. Values from bc3
      #   app/models/project/admissible.rb (`enum :admissions`).
      #   Open: Basecamp can add a value. A value this SDK does not list still decodes,
      #   keeps its exact string, and is sent back unchanged.
      # @param timesheet_enabled [Boolean, nil] Turn on the project's timesheet. Basecamp ignores this when the caller
      #   can't use timesheets (the account lacks them, or the caller is a client).
      # @param wallpaper_mode [String, nil] How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
      #   uploads one.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(name:, description: nil, color: nil, purpose: nil, admissions: nil, timesheet_enabled: nil, wallpaper_mode: nil, request_options: nil)
        with_operation(service: "projects", operation: "create", is_mutation: true) do
          http_post("/projects.json", body: compact_params(name: name, description: description, color: color, purpose: purpose, admissions: admissions, timesheet_enabled: timesheet_enabled, wallpaper_mode: wallpaper_mode), operation: "CreateProject", request_options: request_options).json(operation: "CreateProject")
        end
      end

      # List the project directory: every project the current user can see in the
      # @param name_filter [String, nil] Only projects whose name contains this fragment.
      # @param show_archived_and_trashed [Boolean, nil] Include archived and trashed projects alongside active ones. Ignored
      #   when `view` is `inactive`.
      # @param view [String, nil] `inactive` lists only archived and trashed projects, whatever
      #   `show_archived_and_trashed` says. Omit it for the default listing.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_projects_directory(name_filter: nil, show_archived_and_trashed: nil, view: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "projects", operation: "list_projects_directory", is_mutation: false) do
          params = compact_query_params(name_filter: name_filter, show_archived_and_trashed: show_archived_and_trashed, view: view, page: page)
          paginate("/projects/directory.json", params: params, operation: "ListProjectsDirectory", max_items: max_items, request_options: request_options)
        end
      end

      # List the project directory: every project the current user can see in the
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param name_filter [String, nil] Only projects whose name contains this fragment.
      # @param show_archived_and_trashed [Boolean, nil] Include archived and trashed projects alongside active ones. Ignored
      #   when `view` is `inactive`.
      # @param view [String, nil] `inactive` lists only archived and trashed projects, whatever
      #   `show_archived_and_trashed` says. Omit it for the default listing.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_projects_directory_page(name_filter: nil, show_archived_and_trashed: nil, view: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "projects", operation: "list_projects_directory", is_mutation: false) do
          params = compact_query_params(name_filter: name_filter, show_archived_and_trashed: show_archived_and_trashed, view: view, page: page)
          read_page("/projects/directory.json", params: params, operation: "ListProjectsDirectory", continuation: continuation, request_options: request_options)
        end
      end

      # Get a single project by id
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "get", is_mutation: false, project_id: project_id) do
          http_get("/projects/#{project_id}.json", operation: "GetProject", request_options: request_options).json(operation: "GetProject")
        end
      end

      # Update an existing project
      # @param project_id [Integer] project id ID
      # @param name [String] name
      # @param description [String, nil] description
      # @param admissions [String, nil] Who may join a project without an invitation. Values from bc3
      #   app/models/project/admissible.rb (`enum :admissions`).
      #   Open: Basecamp can add a value. A value this SDK does not list still decodes,
      #   keeps its exact string, and is sent back unchanged.
      # @param schedule_attributes [Hash, nil] schedule attributes
      # @param wallpaper_mode [String, nil] How the project's wallpaper is laid out. Changes only the layout of a
      #   wallpaper already attached; UpdateProjectWallpaper uploads one.
      # @param color [String, nil] The project's color, used for it on calendars: white, red, orange,
      #   yellow, green, blue, aqua, purple, gray, pink or brown. An empty string clears
      #   it, and Basecamp derives one from the project's name again. A value
      #   outside the enum answers a server error, not a validation error. The
      #   `color` a project read returns is something else: the caller's own color
      #   for the project on their home screen, null unless they set one.
      # @param purpose [String, nil] What kind of project it is: `topic` (a regular project), `team`, or
      #   `company_hq` (the account's Company HQ). Changing a `topic` to anything
      #   else deletes the project's start and end dates. An account has at most
      #   one `company_hq`; asking for a second answers 422. BC3's enum also has
      #   `guide`, which marks a project as a sample nobody can edit afterwards,
      #   so it isn't offered.
      # @param timesheet_enabled [Boolean, nil] Turn the project's timesheet on or off. Basecamp ignores this when the
      #   caller can't use timesheets (the account lacks them, or the caller is a
      #   client).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(project_id:, name:, description: nil, admissions: nil, schedule_attributes: nil, wallpaper_mode: nil, color: nil, purpose: nil, timesheet_enabled: nil, request_options: nil)
        with_operation(service: "projects", operation: "update", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}.json", body: compact_params(name: name, description: description, admissions: admissions, schedule_attributes: schedule_attributes, wallpaper_mode: wallpaper_mode, color: color, purpose: purpose, timesheet_enabled: timesheet_enabled), operation: "UpdateProject", request_options: request_options).json(operation: "UpdateProject")
        end
      end

      # Trash a project (returns 204 No Content)
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def trash(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "trash", is_mutation: true, project_id: project_id) do
          http_delete("/projects/#{project_id}.json", request_options: request_options, operation: "TrashProject")
          nil
        end
      end

      # Upload or replace the project's logo (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param io [IO, String] File data to upload (IO object or string)
      # @param filename [String] Display name for the uploaded file
      # @param content_type [String] MIME type of the file (e.g., "image/png")
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_project_logo(project_id:, io:, filename:, content_type:, request_options: nil)
        with_operation(service: "projects", operation: "update_project_logo", is_mutation: true, project_id: project_id) do
          http_put_multipart("/projects/#{project_id}/logo.json", io: io, filename: filename, content_type: content_type, field: "logo", request_options: request_options, operation: "UpdateProjectLogo")
          nil
        end
      end

      # Remove the project's logo (returns 204 even when absent). Wallpaper is unchanged.
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def remove_project_logo(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "remove_project_logo", is_mutation: true, project_id: project_id) do
          http_delete("/projects/#{project_id}/logo.json", request_options: request_options, operation: "RemoveProjectLogo")
          nil
        end
      end

      # Record that the current user visited a project, moving it to the front of ListRecentProjects (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def record_project_visit(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "record_project_visit", is_mutation: true, project_id: project_id) do
          http_post("/projects/#{project_id}/recent_visit.json", request_options: request_options, operation: "RecordProjectVisit")
          nil
        end
      end

      # Restore a project to active status from trash as well as from the archive (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unarchive(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "unarchive", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}/status/active.json", request_options: request_options, operation: "UnarchiveProject")
          nil
        end
      end

      # Archive a project, removing it from the active project list (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def archive(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "archive", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}/status/archived.json", request_options: request_options, operation: "ArchiveProject")
          nil
        end
      end

      # Upload or replace the project's wallpaper (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param io [IO, String] File data to upload (IO object or string)
      # @param filename [String] Display name for the uploaded file
      # @param content_type [String] MIME type of the file (e.g., "image/png")
      # @param mode [String, nil] How the wallpaper is laid out. Omitted, the project's current mode is kept.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_project_wallpaper(project_id:, io:, filename:, content_type:, mode: nil, request_options: nil)
        with_operation(service: "projects", operation: "update_project_wallpaper", is_mutation: true, project_id: project_id) do
          http_put_multipart("/projects/#{project_id}/wallpaper.json", io: io, filename: filename, content_type: content_type, field: "wallpaper", params: compact_query_params(mode: mode), request_options: request_options, operation: "UpdateProjectWallpaper")
          nil
        end
      end

      # Remove the project's wallpaper (returns 204 No Content).
      # @param project_id [Integer] project id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def remove_project_wallpaper(project_id:, request_options: nil)
        with_operation(service: "projects", operation: "remove_project_wallpaper", is_mutation: true, project_id: project_id) do
          http_delete("/projects/#{project_id}/wallpaper.json", request_options: request_options, operation: "RemoveProjectWallpaper")
          nil
        end
      end
    end
  end
end
