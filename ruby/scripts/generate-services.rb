#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates Ruby service classes from OpenAPI spec.
#
# Usage: ruby scripts/generate-services.rb [--openapi ../openapi.json] [--output lib/basecamp/generated/services]
#
# This generator:
# 1. Parses openapi.json
# 2. Groups operations by tag
# 3. Maps operationIds to method names
# 4. Generates Ruby service files

require 'json'
require 'fileutils'
require 'set'
require_relative 'wire_formats'

# Service generator for Ruby SDK
class ServiceGenerator
  # A Path Item Object is read by EXCLUSION. Its non-operation fields are a
  # closed, spec-defined set and its extensions are `x-` prefixed, so every
  # OTHER field is an operation. Enumerating the verbs instead is the defect
  # this replaces (#925): Smithy's `@http` trait takes the method as a
  # free-form string it "will use literally and will perform no validation
  # on", so a model author writing `method: "HEAD"` produced a valid model, a
  # valid openapi.json, and no method on any service — the verb was not in the
  # list, so the operation was stepped over in silence.
  NON_OPERATION_FIELDS = %w[summary description servers parameters].freeze

  # Discovery above is total; emission is bounded by the ONE declaration every
  # generator reads (spec/generated-verbs.json), whose header carries the
  # reasoning. Each verb in it has an `Http` helper (`http_get`, `http_post`, …)
  # the emitted method body calls. An operation on any other verb stops this
  # generator by name instead of vanishing from the SDK — a loud refusal is the
  # acceptable outcome, a silent drop never was.
  #
  # The declaration is ORDERED, and that order is emission order. Ordering is a
  # different job from deciding membership and cannot reproduce #925: membership
  # is decided by exclusion above, so a verb absent from the declaration is
  # refused, never skipped.
  # The self-test points this at a crafted declaration to prove the bound is
  # sourced from the shared file rather than a private literal; production runs
  # never set it.
  GENERATED_VERBS_FILE = ENV.fetch(
    'BASECAMP_GENERATED_VERBS', File.expand_path('../../spec/generated-verbs.json', __dir__)
  )

  EMITTABLE_METHODS = begin
    verbs = JSON.parse(File.read(GENERATED_VERBS_FILE, encoding: 'UTF-8'))['verbs']
    # An HTTP method is a TOKEN, so the rule is a positive character class rather
    # than a blankness predicate: `[a-z]+`, identical in all six loaders. Two
    # review rounds chased "blank" across languages — Kotlin and Rust rejected a
    # space while the others accepted it, then Ruby's ASCII `strip` accepted a
    # non-breaking space the Unicode-aware ones rejected — and the next
    # disagreement was guaranteed, because every language defines whitespace
    # differently (Java's Character.isWhitespace excludes U+00A0; Rust's
    # char::is_whitespace includes it; Ruby's String#strip is ASCII-only). A
    # closed positive rule has no such seam: "", " ", "\u00a0", "GET" and 1 are
    # all rejected the same way everywhere.
    unless verbs.is_a?(Array) && !verbs.empty? && verbs.all? { |v| v.is_a?(String) && v.match?(/\A[a-z]+\z/) }
      abort "Error: #{GENERATED_VERBS_FILE} must declare a non-empty `verbs` array of lowercase " \
            'ASCII method names (/\A[a-z]+\z/).'
    end
    verbs.freeze
  rescue Errno::ENOENT, JSON::ParserError => e
    abort "Error: cannot read the generated-verb declaration #{GENERATED_VERBS_FILE}: #{e.message}"
  end

  # Schema reference cache for resolving $ref
  attr_reader :schemas

  # Tag to service name mapping overrides
  TAG_TO_SERVICE = {
    'Card Tables' => 'CardTables',
    'Campfire' => 'Campfires',
    'Todos' => 'Todos',
    'Messages' => 'Messages',
    'Files' => 'Files',
    'Forwards' => 'Forwards',
    'Schedule' => 'Schedules',
    'People' => 'People',
    'Projects' => 'Projects',
    'ClientFeatures' => 'ClientFeatures',
    'Boosts' => 'Boosts',
    'Subtasks' => 'Subtasks',
    'Pings' => 'Pings',
    'Embeds' => 'Embeds',
    'Untagged' => 'Miscellaneous'
  }.freeze

  # Service splits - some tags map to multiple services
  SERVICE_SPLITS = {
    'Campfire' => {
      'Campfires' => %w[
        GetCampfire ListCampfires
        ListChatbots CreateChatbot GetChatbot UpdateChatbot DeleteChatbot
        ListCampfireLines CreateCampfireLine GetCampfireLine UpdateCampfireLine DeleteCampfireLine
        ListCampfireUploads CreateCampfireUpload
      ]
    },
    'Card Tables' => {
      'CardTables' => %w[GetCardTable],
      'Cards' => %w[GetCard UpdateCard MoveCard AssignCard CreateCard ListCards],
      'CardColumns' => %w[
        GetCardColumn UpdateCardColumn SetCardColumnColor
        EnableCardColumnOnHold DisableCardColumnOnHold
        CreateCardColumn MoveCardColumn
        SubscribeToCardColumn UnsubscribeFromCardColumn
      ],
      'CardSteps' => %w[
        GetCardStep CreateCardStep UpdateCardStep SetCardStepCompletion
        RepositionCardStep
      ],
      'Wormholes' => %w[CreateWormhole UpdateWormhole DeleteWormhole]
    },
    'Files' => {
      'Attachments' => %w[CreateAttachment CreateDirectUpload UploadDirectUpload],
      'Uploads' => %w[GetUpload UpdateUpload ListUploads CreateUpload ListUploadVersions CreateUploadVersion],
      'Vaults' => %w[GetVault UpdateVault ListVaults CreateVault],
      'Documents' => %w[GetDocument ReplaceDocument ListDocuments CreateDocument],
      'CloudFiles' => %w[GetCloudFile CreateCloudFile UpdateCloudFile],
      'GoogleDocuments' => %w[GetGoogleDocument CreateGoogleDocument UpdateGoogleDocument]
    },
    'Dock' => {
      'Tools' => %w[GetTool UpdateTool DeleteTool CreateTool EnableTool DisableTool RepositionTool],
      'Doors' => %w[ListDoors GetDoor CreateDoor UpdateDoor DeleteDoor]
    },
    'Recordings' => {
      'Events' => %w[ListEvents]
    },
    'Messages' => {
      'Messages' => %w[GetMessage UpdateMessage CreateMessage ListMessages PinMessage UnpinMessage],
      'MessageBoards' => %w[GetMessageBoard],
      'MessageTypes' => %w[
        ListMessageTypes CreateMessageType GetMessageType
        UpdateMessageType DeleteMessageType
      ],
      'Comments' => %w[GetComment UpdateComment ListComments CreateComment]
    },
    'People' => {
      'People' => %w[
        GetMyProfile ListPeople GetPerson ListProjectPeople
        UpdateProjectAccess ListPingablePeople
      ],
      'Subscriptions' => %w[GetSubscription Subscribe Unsubscribe UpdateSubscription]
    },
    'Schedule' => {
      'Schedules' => %w[
        GetSchedule UpdateScheduleSettings ListScheduleEntries
        CreateScheduleEntry GetScheduleEntry ReplaceScheduleEntry
        GetScheduleEntryOccurrence
      ],
      'Timesheets' => %w[GetRecordingTimesheet GetProjectTimesheet GetTimesheetReport GetTimesheetEntry CreateTimesheetEntry UpdateTimesheetEntry DestroyTimesheetEntry]
    },
    'ClientFeatures' => {
      'ClientApprovals' => %w[ListClientApprovals GetClientApproval],
      'ClientCorrespondences' => %w[ListClientCorrespondences GetClientCorrespondence],
      'ClientReplies' => %w[ListClientReplies GetClientReply],
      'ClientVisibility' => %w[SetClientVisibility]
    },
    'Todos' => {
      'Todos' => %w[ListTodos CreateTodo CreateTodosetTodo ListTodosetTodos GetTodo ReplaceTodo CompleteTodo UncompleteTodo],
      'Todolists' => %w[GetTodolistOrGroup UpdateTodolistOrGroup ListTodolists CreateTodolist RepositionTodolist],
      'Todosets' => %w[GetTodoset],
      'HillCharts' => %w[GetHillChart UpdateHillChartSettings ListHillChartVersions GetHillChartVersion CreateHillChartVersion],
      'TodolistGroups' => %w[ListTodolistGroups CreateTodolistGroup UpdateTodolistGroup RepositionTodolistGroup UngroupTodolistGroup]
    },
    'Untagged' => {
      'Timeline' => %w[GetProjectTimeline],
      'Reports' => %w[GetProgressReport GetUpcomingSchedule GetAssignedTodos GetOverdueTodos GetPersonProgress],
      'Checkins' => %w[
        GetQuestionReminders ListQuestionAnswerers GetAnswersByPerson
        UpdateQuestionNotificationSettings PauseQuestion ResumeQuestion
      ],
      'Todos' => %w[RepositionTodo],
      'People' => %w[ListAssignablePeople],
      'CardColumns' => %w[SubscribeToCardColumn UnsubscribeFromCardColumn]
    }
  }.freeze

  # Method name overrides
  METHOD_NAME_OVERRIDES = {
    'SpotlightRecording' => 'spotlight',
    'UnspotlightRecording' => 'unspotlight',
    'MoveRecordingToVault' => 'move_to_vault',
    'CopyRecording' => 'copy',
    'GetFiling' => 'get_filing',
    'GetMyProfile' => 'my_profile',
    'GetTodolistOrGroup' => 'get',
    # The plain `update` name belongs to the hand-written composite; the
    # generated PUT is the replace, which sends explicit clears. See #374.
    'UpdateTodolistOrGroup' => 'replace',
    'SetCardColumnColor' => 'set_color',
    'EnableCardColumnOnHold' => 'enable_on_hold',
    'DisableCardColumnOnHold' => 'disable_on_hold',
    'RepositionCardStep' => 'reposition',
    'CreateCardStep' => 'create',
    'UpdateCardStep' => 'update',
    # The plain `update` name belongs to the tri-state `due_on` wrapper in
    # CardsExtensions; the unnormalised path keeps a name that says what it
    # does. See #467.
    'UpdateCard' => 'update_verbatim',
    'SetCardStepCompletion' => 'set_completion',
    'GetQuestionnaire' => 'get_questionnaire',
    'GetQuestion' => 'get_question',
    'GetAnswer' => 'get_answer',
    'ListQuestions' => 'list_questions',
    'ListAnswers' => 'list_answers',
    'CreateQuestion' => 'create_question',
    'CreateAnswer' => 'create_answer',
    'UpdateQuestion' => 'update_question',
    'UpdateAnswer' => 'update_answer',
    'GetQuestionReminders' => 'reminders',
    'GetAnswersByPerson' => 'by_person',
    'ListQuestionAnswerers' => 'answerers',
    'UpdateQuestionNotificationSettings' => 'update_notification_settings',
    'PauseQuestion' => 'pause',
    'ResumeQuestion' => 'resume',
    'GetSearchMetadata' => 'metadata',
    'Search' => 'search',
    'CreateProjectFromTemplate' => 'create_project',
    'GetProjectConstruction' => 'get_construction',
    'GetTemplateLibraryTodolists' => 'get_library_todolists',
    'GetTemplateLibraryCardTables' => 'get_library_card_tables',
    'CreateTemplateLibraryCardTable' => 'create_library_card_table',
    'CreateTemplateLibraryTodolist' => 'create_library_todolist',
    'CreateTemplateLibraryCopy' => 'create_library_copy',
    'GetTemplateLibraryCopy' => 'get_library_copy',
    'GetRecordingTimesheet' => 'for_recording',
    'GetProjectTimesheet' => 'for_project',
    'GetTimesheetReport' => 'report',
    'GetTimesheetEntry' => 'get',
    'CreateTimesheetEntry' => 'create',
    'UpdateTimesheetEntry' => 'update',
    'DestroyTimesheetEntry' => 'destroy',
    'GetProgressReport' => 'progress',
    'GetUpcomingSchedule' => 'upcoming',
    'GetAssignedTodos' => 'assigned',
    'GetOverdueTodos' => 'overdue',
    'GetPersonProgress' => 'person_progress',
    'SubscribeToCardColumn' => 'subscribe_to_column',
    'UnsubscribeFromCardColumn' => 'unsubscribe_from_column',
    'SetClientVisibility' => 'set_visibility',
    # Campfires - use specific names to avoid conflicts between campfire, chatbots, and lines
    'GetCampfire' => 'get',
    'ListCampfires' => 'list',
    'ListChatbots' => 'list_chatbots',
    'CreateChatbot' => 'create_chatbot',
    'GetChatbot' => 'get_chatbot',
    'UpdateChatbot' => 'update_chatbot',
    'DeleteChatbot' => 'delete_chatbot',
    'ListCampfireLines' => 'list_lines',
    'CreateCampfireLine' => 'create_line',
    'GetCampfireLine' => 'get_line',
    'UpdateCampfireLine' => 'update_line',
    'DeleteCampfireLine' => 'delete_line',
    'ListCampfireUploads' => 'list_uploads',
    'CreateCampfireUpload' => 'create_upload',
    # Forwards - use specific names to avoid conflicts between forwards, replies, and inbox
    'GetForward' => 'get',
    'ListForwards' => 'list',
    'GetForwardReply' => 'get_reply',
    'ListForwardReplies' => 'list_replies',
    'GetInbox' => 'get_inbox',
    # Uploads - use specific names to avoid conflicts with versions
    'GetUpload' => 'get',
    'UpdateUpload' => 'update',
    'ListUploads' => 'list',
    'CreateUpload' => 'create',
    'ListUploadVersions' => 'list_versions',
    'CreateUploadVersion' => 'create_version',
    'GetMessage' => 'get',
    'UpdateMessage' => 'update',
    'CreateMessage' => 'create',
    'ListMessages' => 'list',
    'PinMessage' => 'pin',
    'AssignCard' => 'assign',
    'UnpinMessage' => 'unpin',
    'GetMessageBoard' => 'get',
    'GetMessageType' => 'get',
    'UpdateMessageType' => 'update',
    'CreateMessageType' => 'create',
    'ListMessageTypes' => 'list',
    'DeleteMessageType' => 'delete',
    'GetComment' => 'get',
    'UpdateComment' => 'update',
    'CreateComment' => 'create',
    'ListComments' => 'list',
    'ListProjectPeople' => 'list_for_project',
    'ListPingablePeople' => 'list_pingable',
    'ListAssignablePeople' => 'list_assignable',
    'GetSchedule' => 'get',
    'UpdateScheduleSettings' => 'update_settings',
    'GetScheduleEntry' => 'get_entry',
    # The plain `update_entry` name belongs to the hand-written composite; the raw
    # single-PUT path keeps a name that says what it does. Without the override
    # the algorithm yields a bare `replace` (scheduleentry is a SIMPLE_RESOURCE),
    # which reads as "replace the schedule". See #547.
    'ReplaceScheduleEntry' => 'replace_entry',
    'CreateScheduleEntry' => 'create_entry',
    'ListScheduleEntries' => 'list_entries',
    'GetScheduleEntryOccurrence' => 'get_entry_occurrence',
    'GetHillChart' => 'get',
    'UpdateHillChartSettings' => 'update_settings',
    'ListHillChartVersions' => 'list_versions',
    'GetHillChartVersion' => 'get_version',
    'CreateHillChartVersion' => 'create_version'
  }.freeze

  # Verb patterns for extracting method names
  VERB_PATTERNS = [
    { prefix: 'Subscribe', method: 'subscribe' },
    { prefix: 'Unsubscribe', method: 'unsubscribe' },
    { prefix: 'List', method: 'list' },
    { prefix: 'Get', method: 'get' },
    { prefix: 'Create', method: 'create' },
    { prefix: 'Update', method: 'update' },
    { prefix: 'Replace', method: 'replace' },
    { prefix: 'Delete', method: 'delete' },
    { prefix: 'Trash', method: 'trash' },
    { prefix: 'Archive', method: 'archive' },
    { prefix: 'Unarchive', method: 'unarchive' },
    { prefix: 'Complete', method: 'complete' },
    { prefix: 'Uncomplete', method: 'uncomplete' },
    { prefix: 'Enable', method: 'enable' },
    { prefix: 'Disable', method: 'disable' },
    { prefix: 'Reposition', method: 'reposition' },
    { prefix: 'Move', method: 'move' },
    { prefix: 'Clone', method: 'clone' },
    { prefix: 'Set', method: 'set' },
    { prefix: 'Pin', method: 'pin' },
    { prefix: 'Unpin', method: 'unpin' },
    { prefix: 'Pause', method: 'pause' },
    { prefix: 'Resume', method: 'resume' },
    { prefix: 'Search', method: 'search' }
  ].freeze

  # Hand-written methods appended to specific generated services.
  # Keyed by service name; value is an array of method code strings indented to match generated output.
  HAND_WRITTEN_METHODS = {
    'Uploads' => [
      <<~RUBY.chomp
        # Download an upload's file content in one call.
        # Fetches upload metadata, then delegates to the AccountClient download
        # primitive so the auth'd-hop + 302-follow flow lives in one place.
        # @param upload_id [Integer] upload id ID
        # @param request_options [Basecamp::RequestOptions, nil] per-call options for the metadata read
        # @return [Basecamp::DownloadResult]
        def download(upload_id:, request_options: nil)
          with_operation(service: "uploads", operation: "download", is_mutation: false, resource_id: upload_id) do
            upload = get(upload_id: upload_id, request_options: request_options)
            url = upload["download_url"]
            raise UsageError.new("upload \#{upload_id} has no download_url") if url.nil? || url.empty?

            result = @client.download_url(url)
            filename = upload["filename"]
            filename.to_s.empty? ? result : result.with(filename: filename)
          end
        end
      RUBY
    ]
  }.freeze

  SIMPLE_RESOURCES = %w[
    todo todos todolist todolists todoset message messages comment comments
    card cards cardtable cardcolumn cardstep column step project projects
    person people campfire campfires chatbot chatbots webhook webhooks
    vault vaults document documents upload uploads schedule scheduleentry
    scheduleentries event events recording recordings template templates
    attachment question questions answer answers questionnaire subscription
    forward forwards inbox messageboard messagetype messagetypes tool
    lineupmarker clientapproval clientapprovals clientcorrespondence
    clientcorrespondences clientreply clientreplies forwardreply
    forwardreplies campfireline campfirelines todolistgroup todolistgroups
    todolistorgroup uploadversions hillchart hillcharts subtask subtasks ping pings
    wormhole wormholes embed embeds door doors
  ].freeze

  def initialize(openapi_path)
    # UTF-8 regardless of process locale — see generate-metadata.rb
    @openapi = WireFormats.collapse_open_enums(JSON.parse(File.read(openapi_path, encoding: 'UTF-8')))
    @schemas = @openapi.dig('components', 'schemas') || {}
  end

  def generate(output_dir)
    FileUtils.mkdir_p(output_dir)

    services = group_operations
    generated_files = []

    services.each do |name, service|
      code = generate_service(service)
      filename = "#{to_snake_case(name)}_service.rb"
      filepath = File.join(output_dir, filename)
      File.write(filepath, code)
      generated_files << filename
      puts "Generated #{filename} (#{service[:operations].length} operations)"
    end

    # Remove stale generated files that are no longer produced by the current spec.
    # Only deletes files with the @generated marker to avoid removing hand-written files.
    generated_set = generated_files.to_set
    Dir.glob(File.join(output_dir, '*_service.rb')).each do |existing|
      basename = File.basename(existing)
      next if generated_set.include?(basename)
      next unless File.read(existing, 256).include?('@generated')

      File.delete(existing)
      puts "Removed stale #{basename}"
    end

    puts "\nGenerated #{services.length} services with #{services.values.sum { |s| s[:operations].length }} operations total."
    generated_files
  end

  private

  # Yields [verb, operation] for every operation in a path item, identifying an
  # operation by what it is NOT (see NON_OPERATION_FIELDS). Anything this
  # generator cannot render aborts the run naming the operation.
  def each_operation(path, path_item)
    unless path_item.is_a?(Hash)
      abort "Error: openapi.json path #{path} is a #{path_item.class}, not a path item object."
    end

    # A `$ref` path item points at operations this generator cannot see without
    # resolving the reference. Skipping it is the same silent under-count the
    # exclusion walk exists to prevent, so refuse until someone teaches it to
    # follow one.
    if path_item.key?('$ref')
      abort "Error: openapi.json path #{path} is a $ref to #{path_item['$ref'].inspect}. " \
            'This generator cannot resolve a path-item reference, and skipping it would hide ' \
            'every operation behind it from the SDK. Inline the path item, or teach this ' \
            'generator to resolve local references.'
    end

    # OpenAPI 3.2's `additionalOperations` is a MAP of method to Operation, not an
    # operation. Read as one it carries no operationId, so it would drop every
    # operation inside it without saying so. Refuse by name until the walk learns
    # the map shape.
    if path_item.key?('additionalOperations')
      abort "Error: openapi.json path #{path} declares `additionalOperations`, which OpenAPI 3.2 " \
            'defines as a map of method to Operation. This walk reads a path-item field as a ' \
            'single operation, so it would drop every operation inside it. Teach the walk the map ' \
            'shape, or take the field out of the spec.'
    end

    fields = path_item.keys.reject { |f| NON_OPERATION_FIELDS.include?(f) || f.start_with?('x-') }
    fields.sort_by! { |f| [ EMITTABLE_METHODS.index(f) || EMITTABLE_METHODS.length, f ] }

    fields.each do |field|
      operation = path_item[field]

      unless operation.is_a?(Hash)
        abort "Error: openapi.json path #{path} field #{field.inspect} is a #{operation.class}, " \
              'which is neither a known non-operation field nor an operation object. If a later ' \
              'OpenAPI version added it, add it to NON_OPERATION_FIELDS with a reason.'
      end

      unless EMITTABLE_METHODS.include?(field)
        op_id = operation['operationId'] || '(no operationId)'
        abort "Error: openapi.json declares #{field.upcase} #{path} (#{op_id}), and this generator " \
              "emits only #{EMITTABLE_METHODS.map(&:upcase).join('/')}. Generating the rest of the " \
              'SDK without it would drop the operation from every Ruby client in silence, which is ' \
              'the failure #925 closed. Give Basecamp::Http a ' \
              "http_#{field} helper, add #{field.inspect} to spec/generated-verbs.json (read that " \
              'file first — the other five SDKs need the same helper), or take the operation out ' \
              'of the Smithy model.'
      end

      # An operation has to be IDENTIFIABLE. OpenAPI lets operationId be omitted,
      # and every walker here used to step over one that was — a silent drop of a
      # real operation, which is #925 wearing a different field.
      op_id = operation['operationId']
      unless op_id.is_a?(String) && !op_id.empty?
        abort "Error: openapi.json declares #{field.upcase} #{path} with no operationId. " \
              'Everything downstream is keyed by it, and skipping the operation would drop it ' \
              'from the SDK in silence.'
      end

      yield field, operation
    end
  end

  def group_operations
    services = {}

    @openapi['paths'].each do |path, path_item|
      each_operation(path, path_item) do |method, operation|
        tag = operation['tags']&.first || 'Untagged'
        parsed = parse_operation(path, method, operation)

        # Determine which service this operation belongs to
        service_name = find_service_for_operation(tag, operation['operationId'])
        assert_visibility(operation, service_name)

        services[service_name] ||= {
          name: service_name,
          class_name: "#{service_name}Service",
          description: "Service for #{service_name} operations",
          operations: []
        }

        services[service_name][:operations] << parsed
      end
    end

    services
  end

  # The one service internal operations generate into, and the only thing in it
  # (SPEC.md section 5, "Internal Operations").
  INTERNAL_SERVICE = 'Internal'

  # Required body members refused when nil, as "operationId.member". A nil is
  # dropped from the body like any other, and Basecamp clears a group color the
  # body leaves out, so a nil here would clear it in silence. "" is the clear
  # (SPEC.md section 5, "A group's own route").
  REFUSED_WHEN_NIL = [ 'UpdateTodolistGroup.color' ].freeze

  # Reserved words a generated parameter can be named but not read by
  # (see read_param).
  RUBY_KEYWORDS = %w[
    alias and begin break case class def do else elsif end ensure false for if
    in module next nil not or redo rescue retry return self super then true
    undef unless until when while yield
  ].freeze

  # Said on every internal method and on the Internal service itself.
  INTERNAL_NOTICE = "Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version."

  # Fail closed on visibility. An operation marked x-basecamp-visibility:
  # internal must land in the Internal service and nothing else may, so a marked
  # operation can never surface on a public service and an unmarked one never
  # hides among the internal ones. Any value but "internal" is refused rather
  # than read as public: a typo must not publish an operation.
  def assert_visibility(operation, service_name)
    op_id = operation['operationId']
    internal = case operation.fetch('x-basecamp-visibility', :absent)
    when :absent then false
    when 'internal' then true
    else
      abort "Error: #{op_id}: x-basecamp-visibility must be \"internal\" or absent, " \
            "got #{operation['x-basecamp-visibility'].inspect}"
    end

    if internal && service_name != INTERNAL_SERVICE
      abort "Error: #{op_id} is marked x-basecamp-visibility: internal but would generate into the " \
            "public #{service_name} service; internal operations belong to the #{INTERNAL_SERVICE} " \
            "service (tag them #{INTERNAL_SERVICE})"
    elsif !internal && service_name == INTERNAL_SERVICE
      abort "Error: #{op_id} would generate into the #{INTERNAL_SERVICE} service but is not marked " \
            'x-basecamp-visibility: internal'
    end
  end

  def find_service_for_operation(tag, operation_id)
    if SERVICE_SPLITS[tag]
      SERVICE_SPLITS[tag].each do |svc, op_ids|
        return svc if op_ids.include?(operation_id)
      end
    end

    TAG_TO_SERVICE[tag] || tag.gsub(/\s+/, '')
  end

  def parse_operation(path, method, operation)
    operation_id = operation['operationId']
    method_name = extract_method_name(operation_id)
    http_method = method.upcase
    description = operation['description']&.lines&.first&.strip || "#{method_name} operation"

    # Extract path parameters (excluding accountId)
    path_params = (operation['parameters'] || [])
                  .select { |p| p['in'] == 'path' && p['name'] != 'accountId' }
                  .map { |p| { name: p['name'], type: schema_to_ruby_type(p['schema']), description: p['description'] } }

    # Extract query parameters
    query_params = (operation['parameters'] || [])
                   .select { |p| p['in'] == 'query' }
                   .map do |p|
      {
        # Strip a trailing `[]` from bracketed array wire names (e.g.
        # `bucket_ids[]`): the kwarg and the params-hash key are both clean
        # `bucket_ids`, and Faraday's NestedParamsEncoder re-adds the `[]` when
        # serializing the array value (a raw `bucket_ids[]` key would double to
        # `bucket_ids[][]=`).
        name: p['name'].sub(/\[\]\z/, ''),
        type: schema_to_ruby_type(p['schema']),
        required: p['required'] || false,
        description: p['description']
      }
    end

    # Check for request body (JSON or binary)
    body_schema_ref = operation.dig('requestBody', 'content', 'application/json', 'schema')
    has_binary_body = operation.dig('requestBody', 'content', 'application/octet-stream', 'schema')
    has_multipart_body = operation.dig('requestBody', 'content', 'multipart/form-data', 'schema')
    multipart_field = operation.dig('x-basecamp-multipart', 'field')

    # Extract body parameters from schema
    body_params = extract_body_params(body_schema_ref)
    explicit_clears = parse_explicit_clears(operation_id, operation['x-basecamp-write-semantics'], body_params)

    # Only "link" and "cursor" are implemented. Anything else -- a typo, or the
    # "page" style the trait used to advertise -- must fail loudly: read as "not
    # paginated" it would silently ship a method that never walks.
    pagination_style = operation.dig('x-basecamp-pagination', 'style')
    if operation['x-basecamp-pagination'] && !%w[ link cursor ].include?(pagination_style)
      raise "#{operation_id}: unsupported pagination style #{pagination_style.inspect} (expected \"link\" or \"cursor\")"
    end

    # Check response
    success_response = operation.dig('responses', '200') || operation.dig('responses', '201')
    response_schema = success_response&.dig('content', 'application/json', 'schema')
    returns_void = response_schema.nil?
    returns_array = response_schema&.dig('type') == 'array'
    # Bare-array responses are usually a $ref to a single-member output alias, so
    # the inline `type` is absent. Resolve the ref to detect them — used only for
    # the YARD @return doc (an unpaginated bare array returns an Array, not a
    # Hash); the pagination/body logic deliberately keys off the raw `type` so a
    # bare array without x-basecamp-pagination stays a single request.
    resolved_response = response_schema && response_schema['$ref'] ? resolve_schema_ref(response_schema) : response_schema
    returns_bare_array = resolved_response&.dig('type') == 'array'

    {
      operation_id: operation_id,
      method_name: method_name,
      http_method: http_method,
      path: convert_path(path, path_params),
      description: description,
      path_params: path_params,
      query_params: query_params,
      body_params: body_params,
      explicit_clears: explicit_clears,
      has_body: body_params.any?,
      has_binary_body: !!has_binary_body,
      has_multipart_body: !!has_multipart_body,
      multipart_field: multipart_field,
      returns_void: returns_void,
      may_be_empty: operation.key?('x-basecamp-empty-answer'),
      returns_array: returns_array,
      returns_bare_array: returns_bare_array,
      is_mutation: http_method != 'GET',
      # Auto-pagination is the "link" style alone: the generated method follows
      # Link: rel="next" and flattens the walk into one array. The "cursor"
      # style is declared for the catalogue and generates none -- each call
      # returns one page carrying its own opaque position, and flattening would
      # swallow every intermediate one.
      has_pagination: pagination_style == 'link',
      # Carried separately because has_pagination is false for cursor, and the
      # bare-array gate below would otherwise walk it anyway.
      cursor_pagination: pagination_style == 'cursor',
      # Link-style only: the key drives envelope unwrapping, and a cursor
      # operation must be typed as its envelope rather than the item under it.
      pagination_key: (pagination_style == 'link' ? operation.dig('x-basecamp-pagination', 'key') : nil),
      internal: operation['x-basecamp-visibility'] == 'internal',
      # SPEC §24: the link kind this operation acts on, if any. Its link
      # sibling is emitted next to it (generate_link_sibling).
      link_kind: operation.dig('x-basecamp-link-action', 'kind')
    }
  end

  # Extract body parameters from a schema reference
  def extract_body_params(schema_ref)
    return [] unless schema_ref

    # Resolve $ref
    schema = resolve_schema_ref(schema_ref)
    return [] unless schema && schema['properties']

    required_fields = schema['required'] || []
    schema_name = schema_ref['$ref']&.split('/')&.last || 'request body'

    schema['properties'].map do |name, prop|
      type = schema_to_ruby_type(prop)
      clearable_id = clearable_id?("#{schema_name}.#{name}", prop, required: required_fields.include?(name))
      format_hint = extract_format_hint(prop)
      # A bare `$ref` member (an open enum such as ProjectPurpose) carries no
      # description of its own; read it off the referenced schema, as the
      # Python generator does. A sibling description on the member still wins.
      description = prop['description']
      description ||= resolve_schema_ref(prop)&.fetch('description', nil) if prop['$ref']
      {
        name: name,
        type: clearable_id ? "#{type}, String" : type,
        clearable_id: clearable_id,
        # The member's own JSON type, unmapped: schema_to_ruby_type falls back
        # to String for anything it doesn't know, which would let an explicit
        # clear be spelled "" for a member that isn't a string.
        wire_type: resolve_schema_ref(prop)&.fetch('type', nil),
        required: required_fields.include?(name),
        description: description,
        format_hint: format_hint
      }
    end
  end

  # Whether a request member is an integer marked x-basecamp-clearable, whose
  # documented type needs a String beside the Integer for the "" that clears it
  # (SPEC section 18). A clearable string (a date) already takes "". A clearable
  # member of any other type, or a required one, which could never be left
  # alone, stops the run naming it.
  def clearable_id?(where, prop, required:)
    return false unless prop.key?('x-basecamp-clearable')
    raise "#{where}: x-basecamp-clearable on a required member, which can never be left alone" if required
    unless %w[string integer].include?(prop['type'])
      raise "#{where}: x-basecamp-clearable is supported on a string or an integer only"
    end

    prop['type'] == 'integer'
  end

  # What a clearable id's three spellings do, as the last line of its @param.
  CLEARABLE_ID_DOC = 'Unset (nil) leaves it unchanged, an id sets it, and "" removes it.'

  # The text of a body member's @param tag.
  def body_param_description(body_param)
    text = body_param[:description] || to_snake_case(body_param[:name]).gsub('_', ' ')
    yard_param_description(body_param[:clearable_id] ? "#{text.chomp('.')}.\n#{CLEARABLE_ID_DOC}" : text)
  end

  # The clear each JSON type is spelled with (SPEC section 18, Explicit Clears).
  # Never nil: a JSON null is not a clear.
  EXPLICIT_CLEAR_LITERALS = { 'string' => '""', 'array' => '[]', 'boolean' => 'false' }.freeze

  # The operation's explicit clears, from x-basecamp-write-semantics: each
  # listed member the caller leaves unset is sent cleared, or as its default
  # source's value when that one is set. Returns
  # [{ name:, literal:, default_from: }], empty when none are declared. A listed
  # member that isn't an optional request member, or whose type has no clear,
  # stops the run naming it.
  def parse_explicit_clears(operation_id, write_semantics, body_params)
    clears = write_semantics&.fetch('explicitClears', nil) || []
    defaults = write_semantics&.fetch('explicitClearDefaults', nil) || {}
    members = body_params.to_h { |b| [ b[:name], b ] }

    defaults.each do |field, source|
      unless clears.include?(field)
        raise "#{operation_id}: explicitClearDefaults names #{field.inspect}, which is not in explicitClears"
      end
      unless members.key?(source)
        raise "#{operation_id}: explicitClearDefaults source #{source.inspect} (for #{field.inspect}) " \
              'is not a request body member'
      end
    end

    clears.map do |field|
      member = members[field] or
        raise "#{operation_id}: explicitClears names #{field.inspect}, which is not a request body member"
      raise "#{operation_id}: explicitClears names #{field.inspect}, a required member" if member[:required]

      literal = EXPLICIT_CLEAR_LITERALS[member[:wire_type]] or
        raise "#{operation_id}: explicitClears names #{field.inspect}, whose type " \
              "#{member[:wire_type].inspect} has no explicit clear (string, array or boolean)"

      { name: field, literal: literal, default_from: defaults[field] }
    end
  end

  # Resolve a schema reference to its definition
  def resolve_schema_ref(schema_or_ref)
    return schema_or_ref unless schema_or_ref['$ref']

    ref_path = schema_or_ref['$ref']
    # Handle #/components/schemas/SchemaName format
    if ref_path.start_with?('#/components/schemas/')
      schema_name = ref_path.split('/').last
      @schemas[schema_name]
    else
      nil
    end
  end

  # Extract format hint for documentation
  def extract_format_hint(prop)
    return nil unless prop

    # Check for x-go-type hints (dates)
    case prop['x-go-type']
    when 'types.Date'
      return 'YYYY-MM-DD'
    when 'types.DateTime', 'time.Time'
      return 'RFC3339 (e.g., 2024-12-15T09:00:00Z)'
    end

    # Check for format field
    case prop['format']
    when 'date'
      'YYYY-MM-DD'
    when 'date-time'
      'RFC3339 (e.g., 2024-12-15T09:00:00Z)'
    end
  end

  def extract_method_name(operation_id)
    return METHOD_NAME_OVERRIDES[operation_id] if METHOD_NAME_OVERRIDES.key?(operation_id)

    VERB_PATTERNS.each do |pattern|
      if operation_id.start_with?(pattern[:prefix])
        remainder = operation_id[pattern[:prefix].length..]
        return pattern[:method] if remainder.empty?

        resource = to_snake_case(remainder)
        return pattern[:method] if simple_resource?(resource)

        return "#{pattern[:method]}_#{resource}"
      end
    end

    to_snake_case(operation_id)
  end

  def simple_resource?(resource)
    SIMPLE_RESOURCES.include?(resource.downcase.gsub('_', ''))
  end

  def convert_path(path, path_params = [])
    # Remove /{accountId} prefix
    path = path.sub(%r{^/\{accountId\}}, '')
    string_params = path_params.select { |p| p[:type] == 'String' }.map { |p| p[:name] }
    # Convert {camelCaseParam} to an interpolation of snake_case_param
    path.gsub(/\{(\w+)\}/) do |_match|
      param = ::Regexp.last_match(1)
      value = read_param(param)
      string_params.include?(param) ? "\#{path_segment(#{value})}" : "\#{#{value}}"
    end
  end

  def schema_to_ruby_type(schema)
    return 'Object' unless schema

    # Object-valued members (e.g. a `project`/`gauge`/`schedule` envelope) are passed
    # as a Hash. Resolve $refs and treat only object-typed schemas as Hash; a string
    # ref such as FirstWeekDay must stay String.
    resolved = schema['$ref'] ? resolve_schema_ref(schema) : schema
    return 'Hash' if resolved && resolved['type'] == 'object'

    case resolved&.fetch('type', nil)
    when 'integer' then 'Integer'
    when 'boolean' then 'Boolean'
    when 'array' then 'Array'
    else 'String'
    end
  end

  def to_snake_case(str)
    str.gsub(/([a-z\d])([A-Z])/, '\1_\2')
       .gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2')
       .downcase
  end

  # The expression a method body reads a parameter with. A Ruby keyword can name
  # a keyword argument (`until:`) but not be read by that name, since `until` in
  # an expression starts a loop, so it is read through the binding instead.
  def read_param(name)
    ruby_name = to_snake_case(name)
    RUBY_KEYWORDS.include?(ruby_name) ? "binding.local_variable_get(:#{ruby_name})" : ruby_name
  end

  # Folds a multi-line description into the body of a YARD `@param` tag.
  #
  # The first line is returned bare — the caller has already written
  # `# @param name [Type] ` in front of it. Every later line is indented under
  # it, EXCEPT a blank one: a paragraph break must emit a bare `#`, not `#`
  # followed by the continuation padding. Padding an empty line is trailing
  # whitespace, which `git diff --check` fails on, and it stayed fixed only
  # because this lives in the generator — patching the emitted file put it back
  # on the next `make generate`.
  #
  # Any trailing whitespace already in the description is stripped for the same
  # reason: a Smithy doc comment can carry it, and the generator should not
  # launder it into a generated file.
  YARD_CONTINUATION_INDENT = '      #   '

  def yard_param_description(text)
    text.to_s.split("\n", -1).each_with_index.map do |line, index|
      stripped = line.rstrip
      if index.zero?
        stripped
      elsif stripped.empty?
        '      #'
      else
        "#{YARD_CONTINUATION_INDENT}#{stripped}"
      end
    end.join("\n")
  end

  def generate_service(service)
    lines = []

    # Check if any operation uses URI encoding (binary uploads with query params)
    needs_uri = service[:operations].any? { |op| op[:has_binary_body] && op[:query_params].any? }

    lines << '# frozen_string_literal: true'
    lines << ''
    lines << 'require "uri"' if needs_uri
    lines << '' if needs_uri
    lines << 'module Basecamp'
    lines << '  module Services'
    lines << "    # #{service[:description]}"
    lines << '    #'
    if service[:name] == INTERNAL_SERVICE
      lines << "    # #{INTERNAL_NOTICE}"
      lines << '    #'
    end
    lines << '    # @generated from OpenAPI spec'
    lines << "    class #{service[:class_name]} < BaseService"

    check_page_sibling_names!(service)

    check_link_sibling_names!(service)

    check_partial_sibling_names!(service)

    service[:operations].each do |op|
      lines << ''
      lines.concat(generate_method(op, service_name: service[:name]))
      if page_sibling?(op)
        lines << ''
        lines.concat(generate_page_method(op, service_name: service[:name]))
      end

      if op[:link_kind]
        lines << ''
        lines.concat(generate_link_sibling(op, service_name: service[:name]))
      end

      if partial_sibling?(op)
        lines << ''
        lines.concat(generate_partial_sibling(op, service_name: service[:name]))
      end
    end

    (HAND_WRITTEN_METHODS[service[:name]] || []).each do |method_code|
      lines << ''
      method_code.each_line do |l|
        lines << (l.chomp.empty? ? '' : "      #{l.chomp}")
      end
    end

    lines << '    end'
    lines << '  end'
    lines << 'end'
    lines << ''

    lines.join("\n")
  end

  # SPEC §24 "Link Siblings": the name of an operation's link sibling.
  def link_sibling_name(op)
    "#{op[:method_name]}_by_link"
  end

  # Refuses, before anything is emitted, a link sibling this generator cannot
  # render faithfully: one whose name another method of the service already
  # has (an operation's, a sibling's, or a hand-written one), one whose body
  # would shadow the \`link:\` keyword, and one whose operation takes input a
  # link cannot carry (a query, which the link owns, or an upload body).
  def check_link_sibling_names!(service)
    hand_written = (HAND_WRITTEN_METHODS[service[:name]] || []).flat_map { |code| code.scan(/^\s*def\s+([a-z_][a-zA-Z0-9_]*[?!]?)/).flatten }
    taken = service[:operations].map { |op| op[:method_name] } + hand_written

    service[:operations].select { |op| op[:link_kind] }.each_with_object(Set.new) do |op, siblings|
      name = link_sibling_name(op)
      if taken.include?(name) || siblings.include?(name)
        raise "#{op[:operation_id]}: link sibling #{name.inspect} collides with another method of #{service[:class_name]}"
      end
      if op[:query_params].any? || op[:has_binary_body] || op[:has_multipart_body]
        raise "#{op[:operation_id]}: a link sibling takes the link and JSON body members only; " \
              'this operation also takes query parameters or an upload body'
      end
      shadowed = op[:body_params].map { |b| to_snake_case(b[:name]) } & %w[link url]
      if shadowed.any?
        raise "#{op[:operation_id]}: a body member named #{shadowed.first.inspect} would shadow the link sibling's " \
              "#{shadowed.first == 'link' ? 'link: keyword' : 'validated url'}"
      end
      if !op[:cursor_pagination] && (op[:returns_array] || op[:has_pagination])
        raise "#{op[:operation_id]}: a link sibling sends one request; this operation walks pages"
      end
      if op[:http_method] == 'DELETE' && op[:has_body]
        raise "#{op[:operation_id]}: Http#delete sends no body, so a DELETE link sibling cannot carry one"
      end

      siblings << name
    end
  end

  # SPEC §24: the link sibling of an operation with x-basecamp-link-action.
  # It takes the kind's link in place of every path parameter (the account id
  # included) plus the operation's body members and the per-call request
  # options every generated operation takes (SPEC §13), validates the link
  # before any request and before the operation hooks, then sends the
  # operation's method to the validated URL verbatim. The request itself is
  # emitted by the same body emitters the id-addressed method uses, with the
  # URL in place of the path, so it reaches the executor (default or app)
  # through the same http_* call, under the same hook names and operation id.
  def generate_link_sibling(op, service_name:)
    link_class = "Basecamp::Links::#{op[:link_kind]}Link"
    lines = []

    lines << "      # #{op[:description]}"
    lines << '      #'
    lines << "      # Sent to a server-provided #{op[:link_kind]} link rather than built from ids: the"
    lines << "      # same request, hooks and response as {##{op[:method_name]}} (SPEC.md section 24)."
    lines << "      # @param link [#{link_class}, String] the link, as Basecamp sent it"
    op[:body_params].each do |b|
      type = b[:type] || 'Object'
      type = "#{type}, nil" unless b[:required]
      desc = body_param_description(b)
      format_hint = b[:format_hint] ? " (#{b[:format_hint]})" : ''
      lines << "      # @param #{to_snake_case(b[:name])} [#{type}] #{desc}#{format_hint}"
    end
    lines << '      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport'
    lines << if op[:returns_void]
      '      # @return [void]'
    elsif op[:returns_bare_array]
      '      # @return [Array<Hash>] response data'
    else
      '      # @return [Hash] response data'
    end
    lines << "      # @raise [Basecamp::UsageError] when the link is not a #{op[:link_kind]} link for this client's"
    lines << '      #   origin and account; nothing is sent'

    required = op[:body_params].select { |b| b[:required] }.map { |b| "#{to_snake_case(b[:name])}:" }
    optional = op[:body_params].reject { |b| b[:required] }.map { |b| "#{to_snake_case(b[:name])}: nil" }
    params = [ 'link:' ] + required + optional + [ 'request_options: nil' ]
    lines << "      def #{link_sibling_name(op)}(#{params.join(', ')})"
    lines << "        url = link_url(link, #{link_class})"
    lines << "        with_operation(service: \"#{service_name.downcase}\", operation: \"#{op[:method_name]}\", " \
             "is_mutation: #{op[:is_mutation]}) do"
    body_lines = op[:returns_void] ? generate_void_method_body(op, 'url') : generate_get_method_body(op, 'url')
    body_lines.each { |l| lines << "  #{l}" }
    lines << '        end'
    lines << '      end'
    lines
  end

  # An operation that declares explicit clears gets a partial sibling (SPEC.md
  # section 18, Explicit Clears).
  def partial_sibling?(op)
    op[:explicit_clears]&.any? || false
  end

  # The partial sibling's name: the replace's name with `_partial` appended.
  def partial_sibling_name(op)
    "#{op[:method_name]}_partial"
  end

  # Refuses a partial sibling whose name another method of the service already
  # has (an operation's, another sibling's, or a hand-written one): the later
  # `def` would silently replace the earlier.
  def check_partial_sibling_names!(service)
    hand_written = (HAND_WRITTEN_METHODS[service[:name]] || []).flat_map { |code| code.scan(/^\s*def\s+([a-z_][a-zA-Z0-9_]*[?!]?)/).flatten }
    taken = service[:operations].flat_map { |op| [ op[:method_name], page_method_name(op), link_sibling_name(op) ] } + hand_written

    service[:operations].select { |op| partial_sibling?(op) }.each_with_object(Set.new) do |op, siblings|
      name = partial_sibling_name(op)
      if taken.include?(name) || siblings.include?(name)
        raise "#{op[:operation_id]}: partial sibling #{name.inspect} collides with another method of #{service[:class_name]}"
      end
      if op[:query_params].any? || op[:has_binary_body] || op[:has_multipart_body]
        raise "#{op[:operation_id]}: a partial sibling takes path and JSON body members only; " \
              'this operation also takes query parameters or an upload body'
      end

      siblings << name
    end
  end

  # The private partial sibling of a replace: the same request, hooks and
  # operation, with every body member optional and the body sent as given. No
  # explicit clear is filled and no member is required, so it sends exactly the
  # members it is passed. The hand-written update and edit composites send
  # their one PUT through it; it is private so nothing public reaches it.
  def generate_partial_sibling(op, service_name:)
    lines = []
    # Every body member is optional here, and no clear is filled.
    partial = op.merge(explicit_clears: [], body_params: op[:body_params].map { |b| b.merge(required: false) })
    lines << "      # The partial sibling of {##{op[:method_name]}}: sends exactly the members given, with"
    lines << '      # no explicit clears and no member required. Same request, hooks and'
    lines << '      # operation. Private: the update and edit composites send their one PUT'
    lines << '      # through it (SPEC.md section 18, Explicit Clears).'
    lines.concat(param_doc_lines(partial))
    lines << '      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport'
    lines << (op[:returns_void] ? '      # @return [void]' : '      # @return [Hash] response data')
    lines << "      private def #{partial_sibling_name(op)}(#{build_params(partial)})"
    lines << "        with_operation(#{build_hook_kwargs(op, service_name)}) do"
    body_lines = if op[:returns_void]
      generate_void_method_body(partial, build_path_expression(op))
    else
      generate_get_method_body(partial, build_path_expression(op))
    end
    body_lines.each { |l| lines << "  #{l}" }
    lines << '        end'
    lines << '      end'
    lines
  end

  def generate_method(op, service_name:)
    lines = []

    # A cursor operation never walks, whatever its response shape: has_pagination
    # is already false for it, but a bare-array response would otherwise send it
    # down the Link-following path through returns_array.
    is_paginated = !op[:cursor_pagination] && (op[:returns_array] || op[:has_pagination]) && !op[:pagination_key]
    is_wrapped_paginated = op[:has_pagination] && op[:pagination_key]

    # Method signature (paginated operations gain a trailing max_items: kwarg)
    params = build_params(op, paginated: is_paginated || is_wrapped_paginated)

    # YARD documentation
    lines << "      # #{op[:description]}"
    if op[:internal]
      lines << '      #'
      lines << "      # #{INTERNAL_NOTICE}"
    end

    lines.concat(param_doc_lines(op))

    # Add @param tag for the pagination cap on paginated operations
    if is_paginated || is_wrapped_paginated
      lines << '      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap'
    end

    # Every generated operation takes per-call request options (SPEC §13)
    lines << '      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport'

    # Add @return tag
    if op[:returns_void]
      lines << '      # @return [void]'
    elsif is_wrapped_paginated
      lines << '      # @return [Hash] wrapper fields merged with a ListEnumerator of the paginated items'
    elsif is_paginated
      lines << '      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)'
    elsif op[:returns_bare_array]
      # Unpaginated bare array (single request, no Link-following) — e.g. the
      # overdue todo/card feeds. Returns the parsed JSON array, not a Hash.
      lines << '      # @return [Array<Hash>] response data'
    else
      lines << (op[:may_be_empty] ? '      # @return [Hash, nil] response data, or nil when there is none' : '      # @return [Hash] response data')
    end

    lines << "      def #{op[:method_name]}(#{params})"

    (op[:body_params] || []).each do |b|
      if REFUSED_WHEN_NIL.include?("#{op[:operation_id]}.#{b[:name]}")
        lines << "        raise Basecamp::UsageError.new(\"#{to_snake_case(b[:name])} is required\") " \
                 "if #{read_param(b[:name])}.nil?"
        lines << ''
      end
    end

    # Build the path
    path_expr = build_path_expression(op)

    hook_kwargs = build_hook_kwargs(op, service_name)

    if is_wrapped_paginated
      pagination_key = op[:pagination_key]
      lines << "        wrap_paginated_wrapped(key: \"#{pagination_key}\", #{hook_kwargs}) do"
      body_lines = generate_wrapped_paginated_method_body(op, path_expr, pagination_key)
      body_lines.each { |l| lines << "  #{l}" }
      lines << '        end'
    elsif is_paginated
      # wrap_paginated fires the start hook eagerly (page 1 is fetched inside
      # the block) and the end hook when iteration completes
      lines << "        wrap_paginated(#{hook_kwargs}) do"
      body_lines = generate_list_method_body(op, path_expr)
      body_lines.each { |l| lines << "  #{l}" }
      lines << '        end'
    else
      lines << "        with_operation(#{hook_kwargs}) do"

      body_lines = if op[:returns_void]
        generate_void_method_body(op, path_expr)
      else
        generate_get_method_body(op, path_expr)
      end

      body_lines.each { |l| lines << "  #{l}" }
      lines << '        end'
    end

    lines << '      end'
    lines
  end

  # YARD @param tags for an operation's path, upload, body and query
  # parameters, shared by the walking method and its page sibling.
  def param_doc_lines(op)
    lines = []

    # Add @param tags for path params
    op[:path_params].each do |p|
      ruby_name = to_snake_case(p[:name])
      type = p[:type] || 'Integer'
      desc = yard_param_description(p[:description] || "#{ruby_name.gsub('_', ' ')} ID")
      lines << "      # @param #{ruby_name} [#{type}] #{desc}"
    end

    # Add @param tags for binary upload params
    if op[:has_binary_body]
      lines << '      # @param data [String, IO, Basecamp::RequestBody] Binary file data to upload: bytes, an IO, or a'
      lines << '      #   RequestBody (a file or a stream factory, with optional length and on_progress) so a large'
      lines << '      #   upload is never held in memory'
      lines << '      # @param content_type [String] MIME type of the file (e.g., "application/pdf", "image/png")'
    end

    # Add @param tags for multipart upload params
    if op[:has_multipart_body]
      lines << '      # @param io [IO, String] File data to upload (IO object or string)'
      lines << '      # @param filename [String] Display name for the uploaded file'
      lines << '      # @param content_type [String] MIME type of the file (e.g., "image/png")'
    end

    # Add @param tags for body params
    if op[:body_params]&.any?
      op[:body_params].each do |b|
        ruby_name = to_snake_case(b[:name])
        type = b[:type] || 'Object'
        type = "#{type}, nil" unless b[:required]
        desc = body_param_description(b)
        format_hint = b[:format_hint] ? " (#{b[:format_hint]})" : ''
        lines << "      # @param #{ruby_name} [#{type}] #{desc}#{format_hint}"
      end
    end

    # Add @param tags for query params
    op[:query_params].each do |q|
      ruby_name = to_snake_case(q[:name])
      type = q[:type] || 'String'
      type = "#{type}, nil" unless q[:required]
      desc = yard_param_description(q[:description] || ruby_name.gsub('_', ' '))
      lines << "      # @param #{ruby_name} [#{type}] #{desc}"
    end

    lines
  end

  # The page sibling's name: the walking method's name with `_page` appended
  # (SPEC section 8, "Single-Page Reads").
  def page_method_name(op)
    "#{op[:method_name]}_page"
  end

  # Link-style operations get a page sibling; cursor-style ones do not (each
  # call already answers one page with its own position).
  def page_sibling?(op)
    op[:has_pagination]
  end

  # Refuses a service whose page sibling name would collide with any other
  # method on it — a generated operation, a hand-written method, or another
  # sibling. Emitting both would leave the later `def` silently replacing the
  # earlier one.
  def check_page_sibling_names!(service)
    names = service[:operations].map { |op| op[:method_name] }
    (HAND_WRITTEN_METHODS[service[:name]] || []).each do |code|
      names.concat(code.scan(/^\s*def\s+(\w+[?!]?)/).flatten)
    end

    seen = names.tally
    service[:operations].select { |op| page_sibling?(op) }.each do |op|
      sibling = page_method_name(op)
      if seen.key?(sibling)
        raise "#{op[:operation_id]}: page sibling #{sibling.inspect} collides with another method " \
              "on #{service[:class_name]}"
      end

      seen[sibling] = 1
    end
  end

  # The single-page sibling of a link-paginated operation: the walk's
  # parameters minus max_items, plus a continuation (SPEC section 8).
  def generate_page_method(op, service_name:)
    lines = []
    lines << "      # #{op[:description]}"
    lines << '      #'
    lines << '      # Reads ONE page with one request. Pass the returned page\'s #next back as'
    lines << '      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").'
    lines << '      # A non-empty continuation wins: this call\'s filters and page are ignored and'
    lines << '      # the continuation\'s own query is used. A nil or empty one reads the first page.'
    lines << '      # One not on the configured base URL\'s origin, or whose path is not the one'
    lines << '      # this call\'s path parameters build, raises UsageError before any request.'
    required_query = op[:query_params].select { |q| q[:required] }.map { |q| to_snake_case(q[:name]) }
    if required_query.any?
      lines << "      # #{required_query.join(', ')} may be nil when a continuation is given: it carries the query."
    end
    # A walk-required query param is optional here, so its type admits nil.
    lines.concat(param_doc_lines(op).map do |line|
      name = required_query.find { |n| line.start_with?("      # @param #{n} [") }
      name ? line.sub(/\A(      # @param #{name} \[)([^\]]+)\]/) { "#{::Regexp.last_match(1)}#{::Regexp.last_match(2)}, nil]" } : line
    end)
    lines << '      # @param continuation [String, nil] a previous page\'s #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page'
    lines << '      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport'
    lines << if op[:pagination_key]
      "      # @return [Hash] this response's wrapper fields merged with a Basecamp::Page of its #{op[:pagination_key].inspect}"
    else
      '      # @return [Basecamp::Page<Hash>] this page\'s items and the continuation for the next one'
    end

    # continuation before request_options, which stays last as on every method
    params = build_params(op, page_sibling: true).sub(/request_options: nil\z/, 'continuation: nil, request_options: nil')
    lines << "      def #{page_method_name(op)}(#{params})"
    required_query.each do |name|
      lines << "        if #{name}.nil? && continuation.to_s.empty?"
      lines << "          raise Basecamp::UsageError.new(\"#{name} is required unless a continuation is given\")"
      lines << '        end'
    end
    lines << "        with_operation(#{build_hook_kwargs(op, service_name)}) do"

    path_expr = build_path_expression(op)
    reader = op[:pagination_key] ? "read_page_wrapped(#{path_expr}, key: \"#{op[:pagination_key]}\", " : "read_page(#{path_expr}, "
    if op[:query_params].any?
      param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
      lines << "          params = compact_query_params(#{param_names.join(', ')})"
      lines << "          #{reader}params: params, operation: \"#{op[:operation_id]}\", continuation: continuation, " \
               'request_options: request_options)'
    else
      lines << "          #{reader}operation: \"#{op[:operation_id]}\", continuation: continuation, " \
               'request_options: request_options)'
    end

    lines << '        end'
    lines << '      end'
    lines
  end

  def build_hook_kwargs(op, service_name)
    kwargs = []
    kwargs << "service: \"#{service_name.downcase}\""
    kwargs << "operation: \"#{op[:method_name]}\""
    kwargs << "is_mutation: #{op[:is_mutation]}"

    project_param = op[:path_params].find { |p| %w[projectId bucketId].include?(p[:name]) }
    resource_param = op[:path_params].reject { |p| %w[projectId bucketId].include?(p[:name]) }
      .select { |p| p[:name].end_with?("Id") || p[:name] == "id" }.last

    kwargs << "project_id: #{read_param(project_param[:name])}" if project_param
    kwargs << "resource_id: #{read_param(resource_param[:name])}" if resource_param

    kwargs.join(', ')
  end

  # A page sibling (page_sibling: true) takes its required query parameters as
  # nil-able: a continuation carries the query (SPEC section 8, step 2d).
  def build_params(op, paginated: false, page_sibling: false)
    params = []

    # Path parameters as keyword args
    op[:path_params].each do |p|
      params << "#{to_snake_case(p[:name])}:"
    end

    # Binary upload parameters
    if op[:has_multipart_body]
      params << 'io:'
      params << 'filename:'
      params << 'content_type:'
    elsif op[:has_binary_body]
      params << 'data:'
      params << 'content_type:'
    elsif op[:has_body]
      # Request body parameters as explicit keyword args (not **body)
      # Required body params first (no default), then optional (with nil default)
      required_body_params = op[:body_params].select { |b| b[:required] }
      optional_body_params = op[:body_params].reject { |b| b[:required] }

      required_body_params.each do |b|
        params << "#{to_snake_case(b[:name])}:"
      end

      optional_body_params.each do |b|
        params << "#{to_snake_case(b[:name])}: nil"
      end
    end

    # Query parameters - required first (no default), then optional (with nil default)
    required_query_params = op[:query_params].select { |q| q[:required] }
    optional_query_params = op[:query_params].reject { |q| q[:required] }

    required_query_params.each do |q|
      params << (page_sibling ? "#{to_snake_case(q[:name])}: nil" : "#{to_snake_case(q[:name])}:")
    end

    optional_query_params.each do |q|
      params << "#{to_snake_case(q[:name])}: nil"
    end

    # Client-side pagination cap, threaded into the base paginators
    params << 'max_items: nil' if paginated

    # Per-call request options (SPEC §13), last so every other signature is unchanged
    params << 'request_options: nil'

    params.join(', ')
  end

  # Build body hash expression from explicit body params
  def build_body_expression(op)
    return '{}' unless op[:body_params]&.any?

    # Build compact_params call with all body params
    param_mappings = op[:body_params].map do |b|
      # Use original API name as key (snake_case), ruby variable as value
      "#{b[:name]}: #{read_param(b[:name])}"
    end

    compacted = "compact_params(#{param_mappings.join(', ')})"
    clears = op[:explicit_clears] || []

    if clears.empty?
      compacted
    else
      # Each declared member the caller left unset goes on the wire cleared
      # (or as its default source's value), so the replace holds whether the
      # server clears what a body omits or keeps it (SPEC section 18).
      clear_pairs = clears.map { |c| "#{c[:name]}: #{c[:literal]}" }
      default_pairs = clears.select { |c| c[:default_from] }.map { |c| "#{c[:name]}: :#{c[:default_from]}" }
      defaults_arg = default_pairs.empty? ? '' : ", defaults: { #{default_pairs.join(', ')} }"
      "explicit_clears(#{compacted}, clears: { #{clear_pairs.join(', ')} }#{defaults_arg})"
    end
  end

  def build_path_expression(op)
    "\"#{op[:path]}\""
  end

  def generate_void_method_body(op, path_expr)
    lines = []
    http_method = op[:http_method].downcase
    # A mutation names its operation so an app executor (SPEC §13 "Request
    # Executor") can read its declared idempotent trait. The default stack
    # ignores it: only a GET is retry-governed in Ruby, and a void GET keeps
    # its ungoverned retry by passing nothing.
    op_arg = http_method == 'get' ? '' : ", operation: \"#{op[:operation_id]}\""

    if op[:has_multipart_body]
      field = op[:multipart_field] || 'file'
      params_arg = ''
      if op[:query_params].any?
        param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
        params_arg = ", params: compact_query_params(#{param_names.join(', ')})"
      end
      lines << "        http_#{http_method}_multipart(#{path_expr}, io: io, filename: filename, " \
               "content_type: content_type, field: \"#{field}\"#{params_arg}, request_options: request_options#{op_arg})"
    elsif op[:has_binary_body]
      # A binary body with no response (UploadDirectUpload's 204): the same
      # raw send as the decoding branch in generate_get_method_body, minus the
      # decode. Without this branch the void path fell through to a bare
      # http_put and the file never reached the wire.
      path_arg = if op[:query_params].any?
        query_parts = op[:query_params].map { |q| "#{q[:name]}=\#{URI.encode_www_form_component(#{read_param(q[:name])}.to_s)}" }
        path_expr.sub(/"$/, "?#{query_parts.join('&')}\"")
      else
        path_expr
      end
      lines << "        http_#{http_method}_raw(#{path_arg}, body: data, content_type: content_type" \
               ", operation: \"#{op[:operation_id]}\", request_options: request_options)"
    elsif op[:has_body]
      raise "#{op[:operation_id]}: a void operation with a body and query parameters is not generated" \
        if op[:query_params].any?

      body_expr = build_body_expression(op)
      lines << "        http_#{http_method}(#{path_expr}, body: #{body_expr}, request_options: request_options#{op_arg})"
    elsif op[:query_params].any?
      raise "#{op[:operation_id]}: query parameters on a void #{op[:http_method]} are not generated" \
        unless http_method == 'delete'

      # Merged with any literal query the path carries (UngroupTodolistGroup's
      # ?ungroup=true): Faraday reads the path's query into the same params.
      param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
      lines << "        http_#{http_method}(#{path_expr}, params: compact_query_params(#{param_names.join(', ')}), " \
               "request_options: request_options#{op_arg})"
    else
      lines << "        http_#{http_method}(#{path_expr}, request_options: request_options#{op_arg})"
    end
    lines << '        nil'
    lines
  end

  def generate_list_method_body(op, path_expr)
    lines = []

    # Build params hash for query params
    if op[:query_params].any?
      param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
      lines << "        params = compact_query_params(#{param_names.join(', ')})"
      lines << "        paginate(#{path_expr}, params: params, operation: \"#{op[:operation_id]}\", max_items: max_items" \
               ", request_options: request_options)"
    else
      lines << "        paginate(#{path_expr}, operation: \"#{op[:operation_id]}\", max_items: max_items, request_options: request_options)"
    end

    lines
  end

  def generate_wrapped_paginated_method_body(op, path_expr, pagination_key)
    lines = []

    if op[:query_params].any?
      param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
      lines << "        params = compact_query_params(#{param_names.join(', ')})"
      lines << "        paginate_wrapped(#{path_expr}, key: \"#{pagination_key}\", params: params, " \
               "operation: \"#{op[:operation_id]}\", max_items: max_items, request_options: request_options)"
    else
      lines << "        paginate_wrapped(#{path_expr}, key: \"#{pagination_key}\", " \
               "operation: \"#{op[:operation_id]}\", max_items: max_items, request_options: request_options)"
    end

    lines
  end

  def generate_get_method_body(op, path_expr)
    lines = []
    http_method = op[:http_method].downcase
    # Every verb names its operation. On a GET it selects the declared retry
    # block; a mutation still goes through single_request with no retry, and
    # the name only tells an app executor (SPEC §13 "Request Executor") the
    # operation's declared idempotent trait.
    operation_arg = ", operation: \"#{op[:operation_id]}\""
    # Every verb names its operation to the body decode, which is a separate
    # channel from the retry keyword above: the typed person-id decode
    # (Basecamp::PersonIdSites) is keyed by operation id, and a mutation's
    # response carries people exactly as a read's does.
    empty_arg = op[:may_be_empty] ? ', may_be_empty: true' : ''
    json_call = ".json(operation: \"#{op[:operation_id]}\"#{empty_arg})"

    if op[:has_binary_body]
      # Binary upload - use raw body and set Content-Type header
      # post_raw accepts (path, body:, content_type:) - no params keyword
      # Query params must be embedded in the URL
      if op[:query_params].any?
        # Build URL with query string
        query_parts = op[:query_params].map { |q| "#{q[:name]}=\#{URI.encode_www_form_component(#{read_param(q[:name])}.to_s)}" }
        query_string = query_parts.join('&')
        # Modify path_expr to include query string
        path_expr_with_query = path_expr.sub(/"$/, "?#{query_string}\"")
        lines << "        http_#{http_method}_raw(#{path_expr_with_query}, body: data, content_type: content_type" \
                 "#{operation_arg}, request_options: request_options)#{json_call}"
      else
        lines << "        http_#{http_method}_raw(#{path_expr}, body: data, content_type: content_type" \
                 "#{operation_arg}, request_options: request_options)#{json_call}"
      end
    elsif op[:has_body]
      body_expr = build_body_expression(op)
      lines << "        http_#{http_method}(#{path_expr}, body: #{body_expr}#{operation_arg}, " \
               "request_options: request_options)#{json_call}"
    elsif op[:query_params].any?
      param_names = op[:query_params].map { |q| "#{to_snake_case(q[:name])}: #{read_param(q[:name])}" }
      lines << "        http_#{http_method}(#{path_expr}, params: compact_query_params(#{param_names.join(', ')})" \
               "#{operation_arg}, request_options: request_options)#{json_call}"
    else
      lines << "        http_#{http_method}(#{path_expr}#{operation_arg}, request_options: request_options)#{json_call}"
    end

    lines
  end
end

# Main execution
if __FILE__ == $PROGRAM_NAME
  openapi_path = nil
  output_dir = nil

  i = 0
  while i < ARGV.length
    case ARGV[i]
    when '--openapi'
      openapi_path = ARGV[i + 1]
      i += 2
    when '--output'
      output_dir = ARGV[i + 1]
      i += 2
    else
      i += 1
    end
  end

  openapi_path ||= File.expand_path('../../openapi.json', __dir__)
  output_dir ||= File.expand_path('../lib/basecamp/generated/services', __dir__)

  unless File.exist?(openapi_path)
    warn "Error: OpenAPI file not found: #{openapi_path}"
    exit 1
  end

  generator = ServiceGenerator.new(openapi_path)
  generator.generate(output_dir)
end
