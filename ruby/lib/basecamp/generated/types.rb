# frozen_string_literal: true

# Auto-generated from OpenAPI spec. Do not edit manually.

require "json"
require "time"

# Type conversion helpers
module TypeHelpers
  module_function

  def identity(value)
    value
  end

  # A Float reads as its nearest integer, half away from zero (Go's
  # math.Round): the API serves fractional pixel dimensions (538.125 for a
  # PDF page in points, 1012.5 for a scaled image), and to_i would truncate
  # 751.9999999999999 to 751. Anything else keeps to_i's reading.
  def parse_integer(value)
    case value
    when nil then nil
    when Float then value.round
    else value.to_i
    end
  end

  # A PERSON's id: the one field in this model the reference decodes
  # flexibly (x-go-type: types.FlexibleInt64), and the only one that may
  # arrive as a JSON string.
  #
  # Read with Basecamp::Ids.person_from_wire, which is Go's
  # strconv.ParseInt(s, 10, 64) and is already the rule at the other two
  # person-id sites (the pre-decode normalizer in Basecamp::Http and the
  # flexible reader itself). NOT parse_integer, whose to_i answers 0 for
  # "basecamp" without recording the label, 8 for "010", and — since the
  # normalizer now leaves an out-of-range id as a String for the reader to
  # refuse — a bignum for "18446744073709551616x", which is not an id any
  # API can hold. A refused id is nil here, the same nil a malformed value
  # of any other type gets.
  def parse_flexible_person_id(value)
    Basecamp::Ids.person_from_wire(value)
  end

  def parse_float(value)
    return nil if value.nil?
    value.to_f
  end

  def parse_boolean(value)
    return nil if value.nil?
    !!value
  end

  def parse_datetime(value)
    return nil if value.nil?
    return value if value.is_a?(Time)
    Time.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def parse_type(value, type_name)
    return nil if value.nil?
    return value unless value.is_a?(Hash)

    type_class = Basecamp::Types.const_get(type_name)
    type_class.new(value)
  rescue NameError
    value
  end

  def parse_array(value, type_name)
    return nil if value.nil?
    return value unless value.is_a?(Array)

    type_class = Basecamp::Types.const_get(type_name)
    value.map { |item| item.is_a?(Hash) ? type_class.new(item) : item }
  rescue NameError
    value
  end
end

module Basecamp
  module Types
    include TypeHelpers

    # AdmissionsPolicy: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module AdmissionsPolicy
      INVITE = "invite"
      EMPLOYEE = "employee"
      TEAM = "team"

      # Every value this SDK knows, in spec order.
      ALL = [
        INVITE,
        EMPLOYEE,
        TEAM,
      ].freeze
    end

    # DevicePlatform: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module DevicePlatform
      IOS = "ios"
      ANDROID = "android"

      # Every value this SDK knows, in spec order.
      ALL = [
        IOS,
        ANDROID,
      ].freeze
    end

    # EmbedStatus: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module EmbedStatus
      PENDING = "pending"
      ACTIVE = "active"
      NOT_FOUND = "not_found"

      # Every value this SDK knows, in spec order.
      ALL = [
        PENDING,
        ACTIVE,
        NOT_FOUND,
      ].freeze
    end

    # FilingStatus: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module FilingStatus
      PENDING = "pending"
      PROCESSING = "processing"
      COMPLETED = "completed"
      FAILED = "failed"

      # Every value this SDK knows, in spec order.
      ALL = [
        PENDING,
        PROCESSING,
        COMPLETED,
        FAILED,
      ].freeze
    end

    # FirstWeekDay: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module FirstWeekDay
      SUNDAY = "Sunday"
      MONDAY = "Monday"
      TUESDAY = "Tuesday"
      WEDNESDAY = "Wednesday"
      THURSDAY = "Thursday"
      FRIDAY = "Friday"
      SATURDAY = "Saturday"

      # Every value this SDK knows, in spec order.
      ALL = [
        SUNDAY,
        MONDAY,
        TUESDAY,
        WEDNESDAY,
        THURSDAY,
        FRIDAY,
        SATURDAY,
      ].freeze
    end

    # GoogleDocumentType: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module GoogleDocumentType
      DOC = "doc"
      SHEET = "sheet"
      SLIDE = "slide"
      OTHER = "other"

      # Every value this SDK knows, in spec order.
      ALL = [
        DOC,
        SHEET,
        SLIDE,
        OTHER,
      ].freeze
    end

    # NotificationSettingsState: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module NotificationSettingsState
      ON = "on"
      SNOOZED = "snoozed"
      OFF_BY_CHOICE = "off_by_choice"
      OFF_BY_SCHEDULE = "off_by_schedule"
      OFF_DE_FACTO = "off_de_facto"

      # Every value this SDK knows, in spec order.
      ALL = [
        ON,
        SNOOZED,
        OFF_BY_CHOICE,
        OFF_BY_SCHEDULE,
        OFF_DE_FACTO,
      ].freeze
    end

    # ProjectConstructionStatus: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module ProjectConstructionStatus
      PENDING = "pending"
      PROCESSING = "processing"
      COMPLETED = "completed"
      FAILED = "failed"

      # Every value this SDK knows, in spec order.
      ALL = [
        PENDING,
        PROCESSING,
        COMPLETED,
        FAILED,
      ].freeze
    end

    # ProjectPurpose: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module ProjectPurpose
      TOPIC = "topic"
      TEAM = "team"
      COMPANY_HQ = "company_hq"
      GUIDE = "guide"

      # Every value this SDK knows, in spec order.
      ALL = [
        TOPIC,
        TEAM,
        COMPANY_HQ,
        GUIDE,
      ].freeze
    end

    # ProjectStatus: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module ProjectStatus
      ACTIVE = "active"
      DRAFTED = "drafted"
      ARCHIVED = "archived"
      TRASHED = "trashed"
      PLAYGROUNDED = "playgrounded"
      DELETED = "deleted"
      IMPORTING = "importing"

      # Every value this SDK knows, in spec order.
      ALL = [
        ACTIVE,
        DRAFTED,
        ARCHIVED,
        TRASHED,
        PLAYGROUNDED,
        DELETED,
        IMPORTING,
      ].freeze
    end

    # RecordingStatus: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module RecordingStatus
      ACTIVE = "active"
      DRAFTED = "drafted"
      ARCHIVED = "archived"
      TRASHED = "trashed"
      DELETED = "deleted"
      COPYING = "copying"

      # Every value this SDK knows, in spec order.
      ALL = [
        ACTIVE,
        DRAFTED,
        ARCHIVED,
        TRASHED,
        DELETED,
        COPYING,
      ].freeze
    end

    # RecordingType: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module RecordingType
      ATTACHMENT = "Attachment"
      AUTOLINKED_IMAGE = "AutolinkedImage"
      CHAT_TRANSCRIPT = "Chat::Transcript"
      CHAT_LINES_CODE = "Chat::Lines::Code"
      CHAT_LINES_INTEGRATION = "Chat::Lines::Integration"
      CHAT_LINES_MEMBERSHIP_CHANGE = "Chat::Lines::MembershipChange"
      CHAT_LINES_PLAY = "Chat::Lines::Play"
      CHAT_LINES_REIMAGING = "Chat::Lines::Reimaging"
      CHAT_LINES_RENAMING = "Chat::Lines::Renaming"
      CHAT_LINES_RICH_TEXT = "Chat::Lines::RichText"
      CHAT_LINES_TEXT = "Chat::Lines::Text"
      CHAT_LINES_UPLOAD = "Chat::Lines::Upload"
      CLIENT_BOARD = "Client::Board"
      CLIENT_INTRODUCTION = "Client::Introduction"
      CLIENT_CORRESPONDENCE = "Client::Correspondence"
      CLIENT_FORWARD = "Client::Forward"
      CLIENT_REPLY = "Client::Reply"
      CLIENT_APPROVAL = "Client::Approval"
      CLIENT_APPROVAL_RESPONSE = "Client::Approval::Response"
      CLOUD_FILE = "CloudFile"
      COMMENT = "Comment"
      DOCK = "Dock"
      DOCUMENT = "Document"
      DOOR = "Door"
      EMBED = "Embed"
      GALLERY = "Gallery"
      GAUGE = "Gauge"
      GAUGE_NEEDLE = "Gauge::Needle"
      GOOGLE_DOCUMENT = "GoogleDocument"
      HILL_DOT = "Hill::Dot"
      HILL_VERSION = "Hill::Version"
      INBOX = "Inbox"
      INBOX_FORWARD = "Inbox::Forward"
      INBOX_REPLY = "Inbox::Reply"
      JOURNAL = "Journal"
      JOURNAL_ENTRY = "Journal::Entry"
      KANBAN_BOARDSET = "Kanban::Boardset"
      KANBAN_BOARD = "Kanban::Board"
      KANBAN_CARD = "Kanban::Card"
      KANBAN_COLUMN = "Kanban::Column"
      KANBAN_DONE_COLUMN = "Kanban::DoneColumn"
      KANBAN_NOT_NOW_COLUMN = "Kanban::NotNowColumn"
      KANBAN_ON_HOLD = "Kanban::OnHold"
      KANBAN_STEP = "Kanban::Step"
      KANBAN_TRIAGE = "Kanban::Triage"
      KANBAN_WORMHOLE = "Kanban::Wormhole"
      MESSAGE = "Message"
      MESSAGE_BOARD = "Message::Board"
      NOTEBOOK_NOTE = "Notebook::Note"
      PRINTOUT = "Printout"
      QUESTIONNAIRE = "Questionnaire"
      QUESTION = "Question"
      QUESTION_ANSWER = "Question::Answer"
      RELAY = "Relay"
      SCHEDULE = "Schedule"
      SCHEDULE_ENTRY = "Schedule::Entry"
      SCHEDULE_ENTRY_OCCURRENCE = "Schedule::Entry::Occurrence"
      TIMELINE = "Timeline"
      TIMESHEET = "Timesheet"
      TIMESHEET_ENTRY = "Timesheet::Entry"
      TODOSET = "Todoset"
      TODOLIST = "Todolist"
      TODO = "Todo"
      UPLOAD = "Upload"
      VAULT = "Vault"

      # Every value this SDK knows, in spec order.
      ALL = [
        ATTACHMENT,
        AUTOLINKED_IMAGE,
        CHAT_TRANSCRIPT,
        CHAT_LINES_CODE,
        CHAT_LINES_INTEGRATION,
        CHAT_LINES_MEMBERSHIP_CHANGE,
        CHAT_LINES_PLAY,
        CHAT_LINES_REIMAGING,
        CHAT_LINES_RENAMING,
        CHAT_LINES_RICH_TEXT,
        CHAT_LINES_TEXT,
        CHAT_LINES_UPLOAD,
        CLIENT_BOARD,
        CLIENT_INTRODUCTION,
        CLIENT_CORRESPONDENCE,
        CLIENT_FORWARD,
        CLIENT_REPLY,
        CLIENT_APPROVAL,
        CLIENT_APPROVAL_RESPONSE,
        CLOUD_FILE,
        COMMENT,
        DOCK,
        DOCUMENT,
        DOOR,
        EMBED,
        GALLERY,
        GAUGE,
        GAUGE_NEEDLE,
        GOOGLE_DOCUMENT,
        HILL_DOT,
        HILL_VERSION,
        INBOX,
        INBOX_FORWARD,
        INBOX_REPLY,
        JOURNAL,
        JOURNAL_ENTRY,
        KANBAN_BOARDSET,
        KANBAN_BOARD,
        KANBAN_CARD,
        KANBAN_COLUMN,
        KANBAN_DONE_COLUMN,
        KANBAN_NOT_NOW_COLUMN,
        KANBAN_ON_HOLD,
        KANBAN_STEP,
        KANBAN_TRIAGE,
        KANBAN_WORMHOLE,
        MESSAGE,
        MESSAGE_BOARD,
        NOTEBOOK_NOTE,
        PRINTOUT,
        QUESTIONNAIRE,
        QUESTION,
        QUESTION_ANSWER,
        RELAY,
        SCHEDULE,
        SCHEDULE_ENTRY,
        SCHEDULE_ENTRY_OCCURRENCE,
        TIMELINE,
        TIMESHEET,
        TIMESHEET_ENTRY,
        TODOSET,
        TODOLIST,
        TODO,
        UPLOAD,
        VAULT,
      ].freeze
    end

    # RecurrenceFrequency: open enum (SPEC.md §10, Open Enums). Values are plain Strings;
    # a model keeps one BC3 added after this SDK was built exactly as sent.
    module RecurrenceFrequency
      EVERY_DAY = "every_day"
      EVERY_WEEKDAY = "every_weekday"
      EVERY_WEEK = "every_week"
      EVERY_OTHER_WEEK = "every_other_week"
      EVERY_MONTH = "every_month"
      EVERY_DAY_OF_MONTH = "every_day_of_month"
      EVERY_YEAR = "every_year"
      CUSTOM_WEEK = "custom_week"
      CUSTOM_MONTH = "custom_month"

      # Every value this SDK knows, in spec order.
      ALL = [
        EVERY_DAY,
        EVERY_WEEKDAY,
        EVERY_WEEK,
        EVERY_OTHER_WEEK,
        EVERY_MONTH,
        EVERY_DAY_OF_MONTH,
        EVERY_YEAR,
        CUSTOM_WEEK,
        CUSTOM_MONTH,
      ].freeze
    end

    # Account
    class Account
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] trial_ends_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :created_at, :id, :name, :updated_at, :active, :frozen, :limits, :logo, :owner_name, :paused, :settings, :subscription, :trial, :trial_ends_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id name updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @updated_at = parse_datetime(data["updated_at"])
        @active = parse_boolean(data["active"])
        @frozen = parse_boolean(data["frozen"])
        @limits = parse_type(data["limits"], "AccountLimits")
        @logo = parse_type(data["logo"], "AccountLogo")
        @owner_name = data["owner_name"]
        @paused = parse_boolean(data["paused"])
        @settings = parse_type(data["settings"], "AccountSettings")
        @subscription = parse_type(data["subscription"], "AccountSubscription")
        @trial = parse_boolean(data["trial"])
        @trial_ends_on = data["trial_ends_on"]
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "name" => @name,
          "updated_at" => @updated_at,
          "active" => @active,
          "frozen" => @frozen,
          "limits" => @limits,
          "logo" => @logo,
          "owner_name" => @owner_name,
          "paused" => @paused,
          "settings" => @settings,
          "subscription" => @subscription,
          "trial" => @trial,
          "trial_ends_on" => @trial_ends_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # AccountLimits
    class AccountLimits
      include TypeHelpers
      attr_accessor :can_archive_and_trash_projects, :can_create_projects, :can_create_users, :can_pin_projects, :can_upload_files

      def initialize(data = {})
        @can_archive_and_trash_projects = parse_boolean(data["can_archive_and_trash_projects"])
        @can_create_projects = parse_boolean(data["can_create_projects"])
        @can_create_users = parse_boolean(data["can_create_users"])
        @can_pin_projects = parse_boolean(data["can_pin_projects"])
        @can_upload_files = parse_boolean(data["can_upload_files"])
      end

      def to_h
        {
          "can_archive_and_trash_projects" => @can_archive_and_trash_projects,
          "can_create_projects" => @can_create_projects,
          "can_create_users" => @can_create_users,
          "can_pin_projects" => @can_pin_projects,
          "can_upload_files" => @can_upload_files,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # AccountLogo
    class AccountLogo
      include TypeHelpers
      attr_accessor :url

      def initialize(data = {})
        @url = data["url"]
      end

      def to_h
        {
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # AccountSettings
    class AccountSettings
      include TypeHelpers
      attr_accessor :company_hq_enabled, :projects_enabled, :teams_enabled

      def initialize(data = {})
        @company_hq_enabled = parse_boolean(data["company_hq_enabled"])
        @projects_enabled = parse_boolean(data["projects_enabled"])
        @teams_enabled = parse_boolean(data["teams_enabled"])
      end

      def to_h
        {
          "company_hq_enabled" => @company_hq_enabled,
          "projects_enabled" => @projects_enabled,
          "teams_enabled" => @teams_enabled,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # AccountSubscription
    class AccountSubscription
      include TypeHelpers
      attr_accessor :clients, :logo, :project_limit, :proper_name, :short_name, :teams, :templates, :timesheet

      def initialize(data = {})
        @clients = parse_boolean(data["clients"])
        @logo = parse_boolean(data["logo"])
        @project_limit = parse_integer(data["project_limit"])
        @proper_name = data["proper_name"]
        @short_name = data["short_name"]
        @teams = parse_boolean(data["teams"])
        @templates = parse_boolean(data["templates"])
        @timesheet = parse_boolean(data["timesheet"])
      end

      def to_h
        {
          "clients" => @clients,
          "logo" => @logo,
          "project_limit" => @project_limit,
          "proper_name" => @proper_name,
          "short_name" => @short_name,
          "teams" => @teams,
          "templates" => @templates,
          "timesheet" => @timesheet,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Bookmark
    class Bookmark
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :id, :recording, :updated_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id recording updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @recording = parse_type(data["recording"], "Recording")
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "recording" => @recording,
          "updated_at" => @updated_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # BookmarkStatus
    class BookmarkStatus
      include TypeHelpers
      attr_accessor :bookmarked

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bookmarked].freeze
      end

      def initialize(data = {})
        @bookmarked = parse_boolean(data["bookmarked"])
      end

      def to_h
        {
          "bookmarked" => @bookmarked,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Boost
    class Boost
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :id, :booster, :content, :recording

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @booster = parse_type(data["booster"], "Person")
        @content = data["content"]
        @recording = parse_type(data["recording"], "RecordingParent")
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "booster" => @booster,
          "content" => @content,
          "recording" => @recording,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # BubbleUpStatus
    class BubbleUpStatus
      include TypeHelpers
      # @!attribute [rw] bubble_up_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :bubble_up_at, :bubbled

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bubble_up_at bubbled].freeze
      end

      def initialize(data = {})
        @bubble_up_at = parse_datetime(data["bubble_up_at"])
        @bubbled = parse_boolean(data["bubbled"])
      end

      def to_h
        {
          "bubble_up_at" => @bubble_up_at,
          "bubbled" => @bubbled,
        }.reject { |k, v| v.nil? && !["bubble_up_at"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # BucketCardsGroup
    class BucketCardsGroup
      include TypeHelpers
      attr_accessor :bucket, :cards

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket cards].freeze
      end

      def initialize(data = {})
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @cards = parse_array(data["cards"], "Card")
      end

      def to_h
        {
          "bucket" => @bucket,
          "cards" => @cards,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # BucketTodosGroup
    class BucketTodosGroup
      include TypeHelpers
      attr_accessor :bucket, :todos

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket todos].freeze
      end

      def initialize(data = {})
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @todos = parse_array(data["todos"], "Todo")
      end

      def to_h
        {
          "bucket" => @bucket,
          "todos" => @todos,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Calendar
    class Calendar
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :color, :created_at, :id, :name, :schedule_url, :type, :updated_at, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url color created_at id name schedule_url type updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @color = data["color"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @schedule_url = data["schedule_url"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "color" => @color,
          "created_at" => @created_at,
          "id" => @id,
          "name" => @name,
          "schedule_url" => @schedule_url,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
        }.reject { |k, v| v.nil? && !["color"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CalendarAttributes
    class CalendarAttributes
      include TypeHelpers
      attr_accessor :color

      # @return [Array<Symbol>]
      def self.required_fields
        %i[color].freeze
      end

      def initialize(data = {})
        @color = data["color"]
      end

      def to_h
        {
          "color" => @color,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Campfire
    class Campfire
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :files_url, :lines_url, :position, :subscription_url, :topic

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @files_url = data["files_url"]
        @lines_url = data["lines_url"]
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
        @topic = data["topic"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "files_url" => @files_url,
          "lines_url" => @lines_url,
          "position" => @position,
          "subscription_url" => @subscription_url,
          "topic" => @topic,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CampfireLine
    class CampfireLine
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :attachments, :bookmark_url, :boosts_count, :boosts_url, :content, :image_url, :language, :original, :original_id, :sound_url, :uuid

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @attachments = parse_array(data["attachments"], "CampfireLineAttachment")
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @content = data["content"]
        @image_url = data["image_url"]
        @language = data["language"]
        @original = parse_type(data["original"], "CampfireLineOriginal")
        @original_id = parse_integer(data["original_id"])
        @sound_url = data["sound_url"]
        @uuid = data["uuid"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "attachments" => @attachments,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "content" => @content,
          "image_url" => @image_url,
          "language" => @language,
          "original" => @original,
          "original_id" => @original_id,
          "sound_url" => @sound_url,
          "uuid" => @uuid,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CampfireLineAttachment
    class CampfireLineAttachment
      include TypeHelpers
      attr_accessor :byte_size, :content_type, :download_url, :filename, :height, :key, :preview_url, :previewable, :processing_preview, :thumbnail_url, :title, :url, :width

      def initialize(data = {})
        @byte_size = parse_integer(data["byte_size"])
        @content_type = data["content_type"]
        @download_url = data["download_url"]
        @filename = data["filename"]
        @height = parse_integer(data["height"])
        @key = data["key"]
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @processing_preview = parse_boolean(data["processing_preview"])
        @thumbnail_url = data["thumbnail_url"]
        @title = data["title"]
        @url = data["url"]
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "byte_size" => @byte_size,
          "content_type" => @content_type,
          "download_url" => @download_url,
          "filename" => @filename,
          "height" => @height,
          "key" => @key,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "processing_preview" => @processing_preview,
          "thumbnail_url" => @thumbnail_url,
          "title" => @title,
          "url" => @url,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CampfireLineOriginal
    class CampfireLineOriginal
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :created_at, :creator, :id, :status, :title, :type, :url, :attachments, :content, :excerpt, :image_url, :language, :plain_text_content, :sound_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url created_at creator id status title type url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @url = data["url"]
        @attachments = parse_array(data["attachments"], "CampfireLineAttachment")
        @content = data["content"]
        @excerpt = data["excerpt"]
        @image_url = data["image_url"]
        @language = data["language"]
        @plain_text_content = data["plain_text_content"]
        @sound_url = data["sound_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "url" => @url,
          "attachments" => @attachments,
          "content" => @content,
          "excerpt" => @excerpt,
          "image_url" => @image_url,
          "language" => @language,
          "plain_text_content" => @plain_text_content,
          "sound_url" => @sound_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Card
    class Card
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] completed_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      #   @deprecated This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead
      # @!attribute [rw] completer
      #   @deprecated This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :created_at, :creator, :description_attachments, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :assignees, :bookmark_url, :boosts_count, :boosts_url, :comment_count, :comments_count, :comments_url, :completed, :completed_at, :completer, :completion, :completion_subscribers, :completion_url, :content, :description, :due_on, :position, :steps, :subscription_url, :subtasks_completed_count, :subtasks_count, :subtasks_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator description_attachments id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @assignees = parse_array(data["assignees"], "Person")
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @comment_count = parse_integer(data["comment_count"])
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @completed = parse_boolean(data["completed"])
        @completed_at = parse_datetime(data["completed_at"])
        @completer = parse_type(data["completer"], "Person")
        @completion = parse_type(data["completion"], "RecordingCompletion")
        @completion_subscribers = parse_array(data["completion_subscribers"], "Person")
        @completion_url = data["completion_url"]
        @content = data["content"]
        @description = data["description"]
        @due_on = data["due_on"]
        @position = parse_integer(data["position"])
        @steps = parse_array(data["steps"], "Subtask")
        @subscription_url = data["subscription_url"]
        @subtasks_completed_count = parse_integer(data["subtasks_completed_count"])
        @subtasks_count = parse_integer(data["subtasks_count"])
        @subtasks_url = data["subtasks_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "assignees" => @assignees,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "comment_count" => @comment_count,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "completed" => @completed,
          "completed_at" => @completed_at,
          "completer" => @completer,
          "completion" => @completion,
          "completion_subscribers" => @completion_subscribers,
          "completion_url" => @completion_url,
          "content" => @content,
          "description" => @description,
          "due_on" => @due_on,
          "position" => @position,
          "steps" => @steps,
          "subscription_url" => @subscription_url,
          "subtasks_completed_count" => @subtasks_completed_count,
          "subtasks_count" => @subtasks_count,
          "subtasks_url" => @subtasks_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CardColumn
    class CardColumn
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] comments_count
      #   @deprecated This shape is deprecated since 2026-12: Never sent by Basecamp for a card column; read comment_count instead
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :archived_cards_count, :bookmark_url, :can_archive_or_trash, :can_move, :cards_count, :cards_url, :color, :comment_count, :comments_count, :description, :on_hold, :position, :subscribers

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @archived_cards_count = parse_integer(data["archived_cards_count"])
        @bookmark_url = data["bookmark_url"]
        @can_archive_or_trash = parse_boolean(data["can_archive_or_trash"])
        @can_move = parse_boolean(data["can_move"])
        @cards_count = parse_integer(data["cards_count"])
        @cards_url = data["cards_url"]
        @color = data["color"]
        @comment_count = parse_integer(data["comment_count"])
        @comments_count = parse_integer(data["comments_count"])
        @description = data["description"]
        @on_hold = parse_type(data["on_hold"], "CardColumnOnHold")
        @position = parse_integer(data["position"])
        @subscribers = parse_array(data["subscribers"], "Person")
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "archived_cards_count" => @archived_cards_count,
          "bookmark_url" => @bookmark_url,
          "can_archive_or_trash" => @can_archive_or_trash,
          "can_move" => @can_move,
          "cards_count" => @cards_count,
          "cards_url" => @cards_url,
          "color" => @color,
          "comment_count" => @comment_count,
          "comments_count" => @comments_count,
          "description" => @description,
          "on_hold" => @on_hold,
          "position" => @position,
          "subscribers" => @subscribers,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CardColumnOnHold
    class CardColumnOnHold
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :cards_count, :cards_url, :created_at, :id, :inherits_status, :status, :title, :updated_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[cards_count cards_url created_at id inherits_status status title updated_at].freeze
      end

      def initialize(data = {})
        @cards_count = parse_integer(data["cards_count"])
        @cards_url = data["cards_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "cards_count" => @cards_count,
          "cards_url" => @cards_url,
          "created_at" => @created_at,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "updated_at" => @updated_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CardTable
    class CardTable
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :archived_columns_count, :bookmark_url, :can_move, :can_share_publicly, :lists, :parent, :position, :public_link_url, :signed_stream_name, :subscribers, :subscription_url, :wormholes

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @archived_columns_count = parse_integer(data["archived_columns_count"])
        @bookmark_url = data["bookmark_url"]
        @can_move = parse_boolean(data["can_move"])
        @can_share_publicly = parse_boolean(data["can_share_publicly"])
        @lists = parse_array(data["lists"], "CardColumn")
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @public_link_url = data["public_link_url"]
        @signed_stream_name = data["signed_stream_name"]
        @subscribers = parse_array(data["subscribers"], "Person")
        @subscription_url = data["subscription_url"]
        @wormholes = parse_array(data["wormholes"], "Wormhole")
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "archived_columns_count" => @archived_columns_count,
          "bookmark_url" => @bookmark_url,
          "can_move" => @can_move,
          "can_share_publicly" => @can_share_publicly,
          "lists" => @lists,
          "parent" => @parent,
          "position" => @position,
          "public_link_url" => @public_link_url,
          "signed_stream_name" => @signed_stream_name,
          "subscribers" => @subscribers,
          "subscription_url" => @subscription_url,
          "wormholes" => @wormholes,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Chatbot
    class Chatbot
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :id, :service_name, :updated_at, :app_url, :command_url, :lines_url, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id service_name updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @service_name = data["service_name"]
        @updated_at = parse_datetime(data["updated_at"])
        @app_url = data["app_url"]
        @command_url = data["command_url"]
        @lines_url = data["lines_url"]
        @url = data["url"]
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "service_name" => @service_name,
          "updated_at" => @updated_at,
          "app_url" => @app_url,
          "command_url" => @command_url,
          "lines_url" => @lines_url,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientApproval
    class ClientApproval
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :approval_status, :approver, :bookmark_url, :content, :due_on, :replies_count, :replies_url, :responses, :subject, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @approval_status = data["approval_status"]
        @approver = parse_type(data["approver"], "Person")
        @bookmark_url = data["bookmark_url"]
        @content = data["content"]
        @due_on = data["due_on"]
        @replies_count = parse_integer(data["replies_count"])
        @replies_url = data["replies_url"]
        @responses = parse_array(data["responses"], "ClientApprovalResponse")
        @subject = data["subject"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "approval_status" => @approval_status,
          "approver" => @approver,
          "bookmark_url" => @bookmark_url,
          "content" => @content,
          "due_on" => @due_on,
          "replies_count" => @replies_count,
          "replies_url" => @replies_url,
          "responses" => @responses,
          "subject" => @subject,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientApprovalResponse
    class ClientApprovalResponse
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :approved, :bookmark_url, :bucket, :content, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :visible_to_clients

      def initialize(data = {})
        @app_url = data["app_url"]
        @approved = parse_boolean(data["approved"])
        @bookmark_url = data["bookmark_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @content = data["content"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "approved" => @approved,
          "bookmark_url" => @bookmark_url,
          "bucket" => @bucket,
          "content" => @content,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "visible_to_clients" => @visible_to_clients,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientCompany
    class ClientCompany
      include TypeHelpers
      attr_accessor :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientCorrespondence
    class ClientCorrespondence
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :subject, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :content, :replies_count, :replies_url, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content_attachments created_at creator id inherits_status parent status subject title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @subject = data["subject"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @content = data["content"]
        @replies_count = parse_integer(data["replies_count"])
        @replies_url = data["replies_url"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "subject" => @subject,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "content" => @content,
          "replies_count" => @replies_count,
          "replies_url" => @replies_url,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientInvitationError
    class ClientInvitationError
      include TypeHelpers
      attr_accessor :email_address, :messages

      # @return [Array<Symbol>]
      def self.required_fields
        %i[email_address messages].freeze
      end

      def initialize(data = {})
        @email_address = data["email_address"]
        @messages = data["messages"]
      end

      def to_h
        {
          "email_address" => @email_address,
          "messages" => @messages,
        }.reject { |k, v| v.nil? && !["email_address"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientInvitationErrors
    class ClientInvitationErrors
      include TypeHelpers
      attr_accessor :errors

      # @return [Array<Symbol>]
      def self.required_fields
        %i[errors].freeze
      end

      def initialize(data = {})
        @errors = parse_array(data["errors"], "ClientInvitationError")
      end

      def to_h
        {
          "errors" => @errors,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientReply
    class ClientReply
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ClientSide
    # @deprecated This shape is deprecated since 2024-01: Use Client Visibility feature instead
    class ClientSide
      include TypeHelpers
      attr_accessor :app_url, :url

      def initialize(data = {})
        @app_url = data["app_url"]
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CloudFile
    class CloudFile
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :description_attachments, :id, :inherits_status, :parent, :service, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :color, :comments_count, :comments_url, :description, :position, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator description_attachments id inherits_status parent service status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @service = parse_type(data["service"], "CloudFileService")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @description = data["description"]
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "service" => @service,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "description" => @description,
          "position" => @position,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CloudFileService
    class CloudFileService
      include TypeHelpers
      attr_accessor :code, :example_url, :name, :valid_patterns, :supporting_text

      # @return [Array<Symbol>]
      def self.required_fields
        %i[code example_url name valid_patterns].freeze
      end

      def initialize(data = {})
        @code = data["code"]
        @example_url = data["example_url"]
        @name = data["name"]
        @valid_patterns = data["valid_patterns"]
        @supporting_text = data["supporting_text"]
      end

      def to_h
        {
          "code" => @code,
          "example_url" => @example_url,
          "name" => @name,
          "valid_patterns" => @valid_patterns,
          "supporting_text" => @supporting_text,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Comment
    class Comment
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts, :boosts_count, :boosts_url, :content_version, :excerpt, :original, :original_id

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts = parse_array(data["boosts"], "Boost")
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @content_version = data["content_version"]
        @excerpt = data["excerpt"]
        @original = parse_type(data["original"], "CommentOriginal")
        @original_id = parse_integer(data["original_id"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts" => @boosts,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "content_version" => @content_version,
          "excerpt" => @excerpt,
          "original" => @original,
          "original_id" => @original_id,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CommentOriginal
    class CommentOriginal
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] type
      #   @return [String, nil] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :content, :content_attachments, :created_at, :creator, :id, :status, :url, :title, :type

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url content content_attachments created_at creator id status url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @status = data["status"]
        @url = data["url"]
        @title = data["title"]
        @type = data["type"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "status" => @status,
          "url" => @url,
          "title" => @title,
          "type" => @type,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CreateClientRequest
    class CreateClientRequest
      include TypeHelpers
      attr_accessor :email_address, :company_name, :name, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[email_address].freeze
      end

      def initialize(data = {})
        @email_address = data["email_address"]
        @company_name = data["company_name"]
        @name = data["name"]
        @title = data["title"]
      end

      def to_h
        {
          "email_address" => @email_address,
          "company_name" => @company_name,
          "name" => @name,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CreateDoorPayload
    class CreateDoorPayload
      include TypeHelpers
      attr_accessor :service, :url, :description, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[service url].freeze
      end

      def initialize(data = {})
        @service = data["service"]
        @url = data["url"]
        @description = data["description"]
        @title = data["title"]
      end

      def to_h
        {
          "service" => @service,
          "url" => @url,
          "description" => @description,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CreatePersonRequest
    class CreatePersonRequest
      include TypeHelpers
      attr_accessor :email_address, :name, :company_name, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[email_address name].freeze
      end

      def initialize(data = {})
        @email_address = data["email_address"]
        @name = data["name"]
        @company_name = data["company_name"]
        @title = data["title"]
      end

      def to_h
        {
          "email_address" => @email_address,
          "name" => @name,
          "company_name" => @company_name,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Device
    class Device
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :id, :name, :token, :updated_at, :user_id, :platform, :uuid

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id name token updated_at user_id].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @token = data["token"]
        @updated_at = parse_datetime(data["updated_at"])
        @user_id = parse_integer(data["user_id"])
        @platform = data["platform"]
        @uuid = data["uuid"]
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "name" => @name,
          "token" => @token,
          "updated_at" => @updated_at,
          "user_id" => @user_id,
          "platform" => @platform,
          "uuid" => @uuid,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end

      # Every redacted member as [REDACTED] (SPEC.md section 9).
      def inspect
        "#<#{self.class.name} created_at=#{@created_at.inspect}, id=#{@id.inspect}, name=#{@name.inspect}, token=#{@token.nil? || @token.to_s.empty? ? @token.inspect : "[REDACTED]"}, updated_at=#{@updated_at.inspect}, user_id=#{@user_id.inspect}, platform=#{@platform.inspect}, uuid=#{@uuid.inspect}>"
      end
    end

    # DirectUploadBlob
    class DirectUploadBlob
      include TypeHelpers
      attr_accessor :byte_size, :content_type, :filename

      # @return [Array<Symbol>]
      def self.required_fields
        %i[byte_size content_type filename].freeze
      end

      def initialize(data = {})
        @byte_size = parse_integer(data["byte_size"])
        @content_type = data["content_type"]
        @filename = data["filename"]
      end

      def to_h
        {
          "byte_size" => @byte_size,
          "content_type" => @content_type,
          "filename" => @filename,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # DirectUploadTarget
    class DirectUploadTarget
      include TypeHelpers
      attr_accessor :headers, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[headers url].freeze
      end

      def initialize(data = {})
        @headers = parse_type(data["headers"], "DirectUploadHeaders")
        @url = data["url"]
      end

      def to_h
        {
          "headers" => @headers,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # DockItem
    class DockItem
      include TypeHelpers
      attr_accessor :app_url, :enabled, :id, :name, :title, :url, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url enabled id name title url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @enabled = parse_boolean(data["enabled"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @title = data["title"]
        @url = data["url"]
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "enabled" => @enabled,
          "id" => @id,
          "name" => @name,
          "title" => @title,
          "url" => @url,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Document
    class Document
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :color, :comments_count, :comments_url, :content, :content_version, :position, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content = data["content"]
        @content_version = data["content_version"]
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content" => @content,
          "content_version" => @content_version,
          "position" => @position,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Door
    class Door
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :service, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :description, :position, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status service status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @service = parse_type(data["service"], "DoorService")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @description = data["description"]
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "service" => @service,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "description" => @description,
          "position" => @position,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # DoorService
    class DoorService
      include TypeHelpers
      attr_accessor :code, :example_url, :name, :supporting_text, :valid_patterns

      def initialize(data = {})
        @code = data["code"]
        @example_url = data["example_url"]
        @name = data["name"]
        @supporting_text = data["supporting_text"]
        @valid_patterns = data["valid_patterns"]
      end

      def to_h
        {
          "code" => @code,
          "example_url" => @example_url,
          "name" => @name,
          "supporting_text" => @supporting_text,
          "valid_patterns" => @valid_patterns,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Draft
    class Draft
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] scheduled_posting_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :excerpt, :id, :parent, :scheduled_posting_at, :title, :type, :updated_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at excerpt id parent scheduled_posting_at title type updated_at].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "DraftBucket")
        @created_at = parse_datetime(data["created_at"])
        @excerpt = data["excerpt"]
        @id = parse_integer(data["id"])
        @parent = data["parent"]
        @scheduled_posting_at = parse_datetime(data["scheduled_posting_at"])
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "excerpt" => @excerpt,
          "id" => @id,
          "parent" => @parent,
          "scheduled_posting_at" => @scheduled_posting_at,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
        }.reject { |k, v| v.nil? && !["scheduled_posting_at"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # DraftBucket
    class DraftBucket
      include TypeHelpers
      attr_accessor :app_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id name].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # DraftParent
    class DraftParent
      include TypeHelpers
      attr_accessor :app_url, :id, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id title].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @title = data["title"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Embed
    class Embed
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::EmbedStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :sgid, :status, :url, :content, :content_type, :image_url, :type

      # @return [Array<Symbol>]
      def self.required_fields
        %i[sgid status url].freeze
      end

      def initialize(data = {})
        @sgid = data["sgid"]
        @status = data["status"]
        @url = data["url"]
        @content = data["content"]
        @content_type = data["content_type"]
        @image_url = data["image_url"]
        @type = data["type"]
      end

      def to_h
        {
          "sgid" => @sgid,
          "status" => @status,
          "url" => @url,
          "content" => @content,
          "content_type" => @content_type,
          "image_url" => @image_url,
          "type" => @type,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Event
    class Event
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :action, :created_at, :creator, :id, :recording_id, :boosts_count, :boosts_url, :details, :performed_by

      # @return [Array<Symbol>]
      def self.required_fields
        %i[action created_at creator id recording_id].freeze
      end

      def initialize(data = {})
        @action = data["action"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @recording_id = parse_integer(data["recording_id"])
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @details = parse_type(data["details"], "EventDetails")
        @performed_by = parse_type(data["performed_by"], "Person")
      end

      def to_h
        {
          "action" => @action,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "recording_id" => @recording_id,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "details" => @details,
          "performed_by" => @performed_by,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # EventDetails
    class EventDetails
      include TypeHelpers
      attr_accessor :added_person_ids, :notified_recipient_ids, :removed_person_ids

      def initialize(data = {})
        @added_person_ids = data["added_person_ids"]
        @notified_recipient_ids = data["notified_recipient_ids"]
        @removed_person_ids = data["removed_person_ids"]
      end

      def to_h
        {
          "added_person_ids" => @added_person_ids,
          "notified_recipient_ids" => @notified_recipient_ids,
          "removed_person_ids" => @removed_person_ids,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # EverythingFile
    class EverythingFile
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_download_url, :app_url, :attachable_sgid, :bookmark_url, :boosts_count, :boosts_url, :bucket, :byte_size, :color, :comments_count, :comments_url, :content, :content_attachments, :content_type, :content_version, :created_at, :creator, :description, :description_attachments, :download_url, :filename, :height, :id, :inherits_status, :parent, :position, :preview_url, :previewable, :status, :subscription_url, :thumbnail_url, :title, :type, :updated_at, :url, :visible_to_clients, :width

      def initialize(data = {})
        @app_download_url = data["app_download_url"]
        @app_url = data["app_url"]
        @attachable_sgid = data["attachable_sgid"]
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @byte_size = parse_integer(data["byte_size"])
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @content_type = data["content_type"]
        @content_version = data["content_version"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description = data["description"]
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @download_url = data["download_url"]
        @filename = data["filename"]
        @height = parse_integer(data["height"])
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @status = data["status"]
        @subscription_url = data["subscription_url"]
        @thumbnail_url = data["thumbnail_url"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "app_download_url" => @app_download_url,
          "app_url" => @app_url,
          "attachable_sgid" => @attachable_sgid,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "bucket" => @bucket,
          "byte_size" => @byte_size,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "content_type" => @content_type,
          "content_version" => @content_version,
          "created_at" => @created_at,
          "creator" => @creator,
          "description" => @description,
          "description_attachments" => @description_attachments,
          "download_url" => @download_url,
          "filename" => @filename,
          "height" => @height,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "position" => @position,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "status" => @status,
          "subscription_url" => @subscription_url,
          "thumbnail_url" => @thumbnail_url,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # FeedEvent
    class FeedEvent
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :action, :bucket_id, :created_at, :creator_id, :event_type, :id, :kind, :recording_id, :details, :performed_by_id

      # @return [Array<Symbol>]
      def self.required_fields
        %i[action bucket_id created_at creator_id event_type id kind recording_id].freeze
      end

      def initialize(data = {})
        @action = data["action"]
        @bucket_id = parse_integer(data["bucket_id"])
        @created_at = parse_datetime(data["created_at"])
        @creator_id = parse_integer(data["creator_id"])
        @event_type = data["event_type"]
        @id = parse_integer(data["id"])
        @kind = data["kind"]
        @recording_id = parse_integer(data["recording_id"])
        @details = data["details"]
        @performed_by_id = data["performed_by_id"]
      end

      def to_h
        {
          "action" => @action,
          "bucket_id" => @bucket_id,
          "created_at" => @created_at,
          "creator_id" => @creator_id,
          "event_type" => @event_type,
          "id" => @id,
          "kind" => @kind,
          "recording_id" => @recording_id,
          "details" => @details,
          "performed_by_id" => @performed_by_id,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # FieldKeyedErrors
    class FieldKeyedErrors
      include TypeHelpers
      attr_accessor :errors

      # @return [Array<Symbol>]
      def self.required_fields
        %i[errors].freeze
      end

      def initialize(data = {})
        @errors = parse_type(data["errors"], "FieldErrorMap")
      end

      def to_h
        {
          "errors" => @errors,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Filing
    class Filing
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::FilingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :id, :source_recording_id, :status, :type, :url, :destination_recording

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id source_recording_id status type url].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @source_recording_id = parse_integer(data["source_recording_id"])
        @status = data["status"]
        @type = data["type"]
        @url = data["url"]
        @destination_recording = parse_type(data["destination_recording"], "FilingDestinationRecording")
      end

      def to_h
        {
          "id" => @id,
          "source_recording_id" => @source_recording_id,
          "status" => @status,
          "type" => @type,
          "url" => @url,
          "destination_recording" => @destination_recording,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # FilingDestinationRecording
    class FilingDestinationRecording
      include TypeHelpers
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :id, :type, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id type url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @type = data["type"]
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "type" => @type,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Folder
    class Folder
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :bucket_ids, :color, :created_at, :gauges_url, :id, :image_url, :is_emoji_only_name, :name, :star_url, :type, :updated_at, :url, :bookmarked, :gauges_app_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket_ids color created_at gauges_url id image_url is_emoji_only_name name star_url type updated_at url].freeze
      end

      def initialize(data = {})
        @bucket_ids = data["bucket_ids"]
        @color = data["color"]
        @created_at = parse_datetime(data["created_at"])
        @gauges_url = data["gauges_url"]
        @id = parse_integer(data["id"])
        @image_url = data["image_url"]
        @is_emoji_only_name = parse_boolean(data["is_emoji_only_name"])
        @name = data["name"]
        @star_url = data["star_url"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @bookmarked = parse_boolean(data["bookmarked"])
        @gauges_app_url = data["gauges_app_url"]
      end

      def to_h
        {
          "bucket_ids" => @bucket_ids,
          "color" => @color,
          "created_at" => @created_at,
          "gauges_url" => @gauges_url,
          "id" => @id,
          "image_url" => @image_url,
          "is_emoji_only_name" => @is_emoji_only_name,
          "name" => @name,
          "star_url" => @star_url,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "bookmarked" => @bookmarked,
          "gauges_app_url" => @gauges_app_url,
        }.reject { |k, v| v.nil? && !["color", "gauges_url", "image_url"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # FolderWithProjects
    class FolderWithProjects
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :bucket_ids, :color, :created_at, :gauges_url, :id, :image_url, :is_emoji_only_name, :name, :projects, :star_url, :type, :updated_at, :url, :gauges_app_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket_ids color created_at gauges_url id image_url is_emoji_only_name name projects star_url type updated_at url].freeze
      end

      def initialize(data = {})
        @bucket_ids = data["bucket_ids"]
        @color = data["color"]
        @created_at = parse_datetime(data["created_at"])
        @gauges_url = data["gauges_url"]
        @id = parse_integer(data["id"])
        @image_url = data["image_url"]
        @is_emoji_only_name = parse_boolean(data["is_emoji_only_name"])
        @name = data["name"]
        @projects = parse_array(data["projects"], "Project")
        @star_url = data["star_url"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @gauges_app_url = data["gauges_app_url"]
      end

      def to_h
        {
          "bucket_ids" => @bucket_ids,
          "color" => @color,
          "created_at" => @created_at,
          "gauges_url" => @gauges_url,
          "id" => @id,
          "image_url" => @image_url,
          "is_emoji_only_name" => @is_emoji_only_name,
          "name" => @name,
          "projects" => @projects,
          "star_url" => @star_url,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "gauges_app_url" => @gauges_app_url,
        }.reject { |k, v| v.nil? && !["color", "gauges_url", "image_url"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Forward
    class Forward
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :subject, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :content, :from, :replies_count, :replies_url, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content_attachments created_at creator id inherits_status parent status subject title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @subject = data["subject"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @content = data["content"]
        @from = data["from"]
        @replies_count = parse_integer(data["replies_count"])
        @replies_url = data["replies_url"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "subject" => @subject,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "content" => @content,
          "from" => @from,
          "replies_count" => @replies_count,
          "replies_url" => @replies_url,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ForwardReply
    class ForwardReply
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Gauge
    class Gauge
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :created_at, :id, :updated_at, :app_url, :bookmark_url, :bucket, :creator, :description, :description_attachments, :enabled, :inherits_status, :last_needle_color, :last_needle_position, :previous_needle_position, :status, :title, :type, :url, :visible_to_clients

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @updated_at = parse_datetime(data["updated_at"])
        @app_url = data["app_url"]
        @bookmark_url = data["bookmark_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @creator = parse_type(data["creator"], "Person")
        @description = data["description"]
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @enabled = parse_boolean(data["enabled"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @last_needle_color = data["last_needle_color"]
        @last_needle_position = parse_integer(data["last_needle_position"])
        @previous_needle_position = parse_integer(data["previous_needle_position"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "updated_at" => @updated_at,
          "app_url" => @app_url,
          "bookmark_url" => @bookmark_url,
          "bucket" => @bucket,
          "creator" => @creator,
          "description" => @description,
          "description_attachments" => @description_attachments,
          "enabled" => @enabled,
          "inherits_status" => @inherits_status,
          "last_needle_color" => @last_needle_color,
          "last_needle_position" => @last_needle_position,
          "previous_needle_position" => @previous_needle_position,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # GaugeNeedle
    class GaugeNeedle
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :comment_count, :created_at, :description_attachments, :id, :updated_at, :app_url, :bookmark_url, :boosts_count, :boosts_url, :bucket, :color, :comments_count, :comments_url, :creator, :description, :inherits_status, :parent, :position, :status, :subscription_url, :title, :type, :url, :visible_to_clients

      # @return [Array<Symbol>]
      def self.required_fields
        %i[comment_count created_at description_attachments id updated_at].freeze
      end

      def initialize(data = {})
        @comment_count = parse_integer(data["comment_count"])
        @created_at = parse_datetime(data["created_at"])
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @updated_at = parse_datetime(data["updated_at"])
        @app_url = data["app_url"]
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @creator = parse_type(data["creator"], "Person")
        @description = data["description"]
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @status = data["status"]
        @subscription_url = data["subscription_url"]
        @title = data["title"]
        @type = data["type"]
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
      end

      def to_h
        {
          "comment_count" => @comment_count,
          "created_at" => @created_at,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "updated_at" => @updated_at,
          "app_url" => @app_url,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "bucket" => @bucket,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "creator" => @creator,
          "description" => @description,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "position" => @position,
          "status" => @status,
          "subscription_url" => @subscription_url,
          "title" => @title,
          "type" => @type,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # GaugeNeedlePayload
    class GaugeNeedlePayload
      include TypeHelpers
      attr_accessor :position, :color, :description

      # @return [Array<Symbol>]
      def self.required_fields
        %i[position].freeze
      end

      def initialize(data = {})
        @position = parse_integer(data["position"])
        @color = data["color"]
        @description = data["description"]
      end

      def to_h
        {
          "position" => @position,
          "color" => @color,
          "description" => @description,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # GaugeNeedleUpdatePayload
    class GaugeNeedleUpdatePayload
      include TypeHelpers
      attr_accessor :description

      # @return [Array<Symbol>]
      def self.required_fields
        %i[description].freeze
      end

      def initialize(data = {})
        @description = data["description"]
      end

      def to_h
        {
          "description" => @description,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # GaugeTogglePayload
    class GaugeTogglePayload
      include TypeHelpers
      attr_accessor :enabled

      # @return [Array<Symbol>]
      def self.required_fields
        %i[enabled].freeze
      end

      def initialize(data = {})
        @enabled = parse_boolean(data["enabled"])
      end

      def to_h
        {
          "enabled" => @enabled,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # GoogleDocument
    class GoogleDocument
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] document_type
      #   @return [String] one of Basecamp::Types::GoogleDocumentType::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :description_attachments, :document_type, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :color, :comments_count, :comments_url, :description, :position, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator description_attachments document_type id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @document_type = data["document_type"]
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @description = data["description"]
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "document_type" => @document_type,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "description" => @description,
          "position" => @position,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # HillChart
    class HillChart
      include TypeHelpers
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :enabled, :stale, :app_update_url, :app_versions_url, :dots, :updated_at, :versions_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[enabled stale].freeze
      end

      def initialize(data = {})
        @enabled = parse_boolean(data["enabled"])
        @stale = parse_boolean(data["stale"])
        @app_update_url = data["app_update_url"]
        @app_versions_url = data["app_versions_url"]
        @dots = parse_array(data["dots"], "HillChartDot")
        @updated_at = parse_datetime(data["updated_at"])
        @versions_url = data["versions_url"]
      end

      def to_h
        {
          "enabled" => @enabled,
          "stale" => @stale,
          "app_update_url" => @app_update_url,
          "app_versions_url" => @app_versions_url,
          "dots" => @dots,
          "updated_at" => @updated_at,
          "versions_url" => @versions_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # HillChartDot
    class HillChartDot
      include TypeHelpers
      attr_accessor :color, :id, :label, :position, :app_url, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[color id label position].freeze
      end

      def initialize(data = {})
        @color = data["color"]
        @id = parse_integer(data["id"])
        @label = data["label"]
        @position = parse_integer(data["position"])
        @app_url = data["app_url"]
        @url = data["url"]
      end

      def to_h
        {
          "color" => @color,
          "id" => @id,
          "label" => @label,
          "position" => @position,
          "app_url" => @app_url,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # HillChartDotPosition
    class HillChartDotPosition
      include TypeHelpers
      attr_accessor :id, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id position].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "id" => @id,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # HillChartVersion
    class HillChartVersion
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :description_attachments, :dots, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :comments_count, :comments_url, :description, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator description_attachments dots id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @dots = parse_array(data["dots"], "HillChartVersionDot")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @description = data["description"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "dots" => @dots,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "description" => @description,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # HillChartVersionDot
    class HillChartVersionDot
      include TypeHelpers
      attr_accessor :color, :label, :position, :app_url, :id, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[color label position].freeze
      end

      def initialize(data = {})
        @color = data["color"]
        @label = data["label"]
        @position = parse_integer(data["position"])
        @app_url = data["app_url"]
        @id = data["id"]
        @url = data["url"]
      end

      def to_h
        {
          "color" => @color,
          "label" => @label,
          "position" => @position,
          "app_url" => @app_url,
          "id" => @id,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Inbox
    class Inbox
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :forwards_count, :forwards_url, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @forwards_count = parse_integer(data["forwards_count"])
        @forwards_url = data["forwards_url"]
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "forwards_count" => @forwards_count,
          "forwards_url" => @forwards_url,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # InboxItem
    class InboxItem
      include TypeHelpers
      # @!attribute [rw] addressed_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :addressed_at, :addressing_id, :event, :reason

      # @return [Array<Symbol>]
      def self.required_fields
        %i[addressed_at addressing_id event reason].freeze
      end

      def initialize(data = {})
        @addressed_at = parse_datetime(data["addressed_at"])
        @addressing_id = parse_integer(data["addressing_id"])
        @event = parse_type(data["event"], "FeedEvent")
        @reason = data["reason"]
      end

      def to_h
        {
          "addressed_at" => @addressed_at,
          "addressing_id" => @addressing_id,
          "event" => @event,
          "reason" => @reason,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # LineupMarker
    class LineupMarker
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] date
      #   @return [String] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :date, :id, :name, :updated_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at date id name updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @date = data["date"]
        @id = parse_integer(data["id"])
        @name = data["name"]
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "created_at" => @created_at,
          "date" => @date,
          "id" => @id,
          "name" => @name,
          "updated_at" => @updated_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # LinkPreview
    class LinkPreview
      include TypeHelpers
      attr_accessor :description, :title, :url, :image

      # @return [Array<Symbol>]
      def self.required_fields
        %i[description title url].freeze
      end

      def initialize(data = {})
        @description = data["description"]
        @title = data["title"]
        @url = data["url"]
        @image = data["image"]
      end

      def to_h
        {
          "description" => @description,
          "title" => @title,
          "url" => @url,
          "image" => @image,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Message
    class Message
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :content, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :subject, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :category, :comments_count, :comments_url, :content_version, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content content_attachments created_at creator id inherits_status parent status subject title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @subject = data["subject"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @category = parse_type(data["category"], "RecordingCategory")
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content_version = data["content_version"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "subject" => @subject,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "category" => @category,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content_version" => @content_version,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MessageBoard
    class MessageBoard
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :app_messages_url, :bookmark_url, :messages_count, :messages_url, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @app_messages_url = data["app_messages_url"]
        @bookmark_url = data["bookmark_url"]
        @messages_count = parse_integer(data["messages_count"])
        @messages_url = data["messages_url"]
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "app_messages_url" => @app_messages_url,
          "bookmark_url" => @bookmark_url,
          "messages_count" => @messages_count,
          "messages_url" => @messages_url,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MessageType
    class MessageType
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :icon, :id, :name, :updated_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at icon id name updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @icon = data["icon"]
        @id = parse_integer(data["id"])
        @name = data["name"]
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "created_at" => @created_at,
          "icon" => @icon,
          "id" => @id,
          "name" => @name,
          "updated_at" => @updated_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignment
    class MyAssignment
      include TypeHelpers
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] starts_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :assignees, :bucket, :children, :comments_count, :completed, :content, :has_description, :id, :parent, :type, :due_on, :priority_recording_id, :starts_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url assignees bucket children comments_count completed content has_description id parent type].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @assignees = parse_array(data["assignees"], "MyAssignmentAssignee")
        @bucket = parse_type(data["bucket"], "MyAssignmentBucket")
        @children = parse_array(data["children"], "MyAssignment")
        @comments_count = parse_integer(data["comments_count"])
        @completed = parse_boolean(data["completed"])
        @content = data["content"]
        @has_description = parse_boolean(data["has_description"])
        @id = parse_integer(data["id"])
        @parent = parse_type(data["parent"], "MyAssignmentParent")
        @type = data["type"]
        @due_on = data["due_on"]
        @priority_recording_id = parse_integer(data["priority_recording_id"])
        @starts_on = data["starts_on"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "assignees" => @assignees,
          "bucket" => @bucket,
          "children" => @children,
          "comments_count" => @comments_count,
          "completed" => @completed,
          "content" => @content,
          "has_description" => @has_description,
          "id" => @id,
          "parent" => @parent,
          "type" => @type,
          "due_on" => @due_on,
          "priority_recording_id" => @priority_recording_id,
          "starts_on" => @starts_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignmentAssignee
    class MyAssignmentAssignee
      include TypeHelpers
      attr_accessor :avatar_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url id name].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignmentBucket
    class MyAssignmentBucket
      include TypeHelpers
      attr_accessor :app_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id name].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignmentParent
    class MyAssignmentParent
      include TypeHelpers
      attr_accessor :app_url, :id, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id title].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @title = data["title"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignmentProject
    class MyAssignmentProject
      include TypeHelpers
      attr_accessor :app_url, :id, :lists, :name, :starred

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id lists name starred].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @lists = parse_array(data["lists"], "MyAssignmentProjectList")
        @name = data["name"]
        @starred = parse_boolean(data["starred"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "lists" => @lists,
          "name" => @name,
          "starred" => @starred,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyAssignmentProjectList
    class MyAssignmentProjectList
      include TypeHelpers
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :assignments, :id, :title, :type

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url assignments id title type].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @assignments = parse_array(data["assignments"], "MyAssignment")
        @id = parse_integer(data["id"])
        @title = data["title"]
        @type = data["type"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "assignments" => @assignments,
          "id" => @id,
          "title" => @title,
          "type" => @type,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyNote
    class MyNote
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :content, :content_attachments, :created_at, :id, :type, :updated_at, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url content content_attachments created_at id type updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @id = data["id"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "id" => @id,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
        }.reject { |k, v| v.nil? && !["created_at", "id", "updated_at"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # MyNoteAttributes
    class MyNoteAttributes
      include TypeHelpers
      attr_accessor :content

      # @return [Array<Symbol>]
      def self.required_fields
        %i[content].freeze
      end

      def initialize(data = {})
        @content = data["content"]
      end

      def to_h
        {
          "content" => @content,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # NavigationPingRecent
    class NavigationPingRecent
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :avatar_url, :bookmark_url, :created_at, :id, :links, :named, :people, :room_url, :title, :updated_at, :url, :edit_title_url, :image_url, :text_excerpt, :text_excerpt_author, :unread_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url avatar_url bookmark_url created_at id links named people room_url title updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @avatar_url = data["avatar_url"]
        @bookmark_url = data["bookmark_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @links = parse_type(data["links"], "PingLinks")
        @named = parse_boolean(data["named"])
        @people = parse_array(data["people"], "Person")
        @room_url = data["room_url"]
        @title = data["title"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @edit_title_url = data["edit_title_url"]
        @image_url = data["image_url"]
        @text_excerpt = data["text_excerpt"]
        @text_excerpt_author = parse_type(data["text_excerpt_author"], "Person")
        @unread_url = data["unread_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "avatar_url" => @avatar_url,
          "bookmark_url" => @bookmark_url,
          "created_at" => @created_at,
          "id" => @id,
          "links" => @links,
          "named" => @named,
          "people" => @people,
          "room_url" => @room_url,
          "title" => @title,
          "updated_at" => @updated_at,
          "url" => @url,
          "edit_title_url" => @edit_title_url,
          "image_url" => @image_url,
          "text_excerpt" => @text_excerpt,
          "text_excerpt_author" => @text_excerpt_author,
          "unread_url" => @unread_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # NavigationPingUnread
    class NavigationPingUnread
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] read_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] unread_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :avatar_url, :bookmark_url, :created_at, :id, :links, :named, :people, :room_url, :title, :updated_at, :url, :edit_title_url, :image_url, :read_at, :text_excerpt, :text_excerpt_author, :unread_at, :unread_count, :unread_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url avatar_url bookmark_url created_at id links named people room_url title updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @avatar_url = data["avatar_url"]
        @bookmark_url = data["bookmark_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @links = parse_type(data["links"], "PingLinks")
        @named = parse_boolean(data["named"])
        @people = parse_array(data["people"], "Person")
        @room_url = data["room_url"]
        @title = data["title"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @edit_title_url = data["edit_title_url"]
        @image_url = data["image_url"]
        @read_at = parse_datetime(data["read_at"])
        @text_excerpt = data["text_excerpt"]
        @text_excerpt_author = parse_type(data["text_excerpt_author"], "Person")
        @unread_at = parse_datetime(data["unread_at"])
        @unread_count = parse_integer(data["unread_count"])
        @unread_url = data["unread_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "avatar_url" => @avatar_url,
          "bookmark_url" => @bookmark_url,
          "created_at" => @created_at,
          "id" => @id,
          "links" => @links,
          "named" => @named,
          "people" => @people,
          "room_url" => @room_url,
          "title" => @title,
          "updated_at" => @updated_at,
          "url" => @url,
          "edit_title_url" => @edit_title_url,
          "image_url" => @image_url,
          "read_at" => @read_at,
          "text_excerpt" => @text_excerpt,
          "text_excerpt_author" => @text_excerpt_author,
          "unread_at" => @unread_at,
          "unread_count" => @unread_count,
          "unread_url" => @unread_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Notification
    class Notification
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] bubble_up_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] read_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] unread_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bookmark_url, :bucket_name, :created_at, :creator, :icon_type, :id, :readable_identifier, :readable_sgid, :section, :subscribed, :title, :type, :unread_count, :unread_url, :updated_at, :avatar_url, :bubble_up_at, :bubble_up_url, :content_excerpt, :external_url, :image_url, :memory_url, :named, :participants, :previewable_attachments, :read_at, :subscription_url, :unread_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bookmark_url bucket_name created_at creator icon_type id readable_identifier readable_sgid section subscribed title type unread_count unread_url updated_at].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bookmark_url = data["bookmark_url"]
        @bucket_name = data["bucket_name"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @icon_type = data["icon_type"]
        @id = parse_integer(data["id"])
        @readable_identifier = data["readable_identifier"]
        @readable_sgid = data["readable_sgid"]
        @section = data["section"]
        @subscribed = parse_boolean(data["subscribed"])
        @title = data["title"]
        @type = data["type"]
        @unread_count = parse_integer(data["unread_count"])
        @unread_url = data["unread_url"]
        @updated_at = parse_datetime(data["updated_at"])
        @avatar_url = data["avatar_url"]
        @bubble_up_at = parse_datetime(data["bubble_up_at"])
        @bubble_up_url = data["bubble_up_url"]
        @content_excerpt = data["content_excerpt"]
        @external_url = data["external_url"]
        @image_url = data["image_url"]
        @memory_url = data["memory_url"]
        @named = parse_boolean(data["named"])
        @participants = parse_array(data["participants"], "Person")
        @previewable_attachments = parse_array(data["previewable_attachments"], "PreviewableAttachment")
        @read_at = parse_datetime(data["read_at"])
        @subscription_url = data["subscription_url"]
        @unread_at = parse_datetime(data["unread_at"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bookmark_url" => @bookmark_url,
          "bucket_name" => @bucket_name,
          "created_at" => @created_at,
          "creator" => @creator,
          "icon_type" => @icon_type,
          "id" => @id,
          "readable_identifier" => @readable_identifier,
          "readable_sgid" => @readable_sgid,
          "section" => @section,
          "subscribed" => @subscribed,
          "title" => @title,
          "type" => @type,
          "unread_count" => @unread_count,
          "unread_url" => @unread_url,
          "updated_at" => @updated_at,
          "avatar_url" => @avatar_url,
          "bubble_up_at" => @bubble_up_at,
          "bubble_up_url" => @bubble_up_url,
          "content_excerpt" => @content_excerpt,
          "external_url" => @external_url,
          "image_url" => @image_url,
          "memory_url" => @memory_url,
          "named" => @named,
          "participants" => @participants,
          "previewable_attachments" => @previewable_attachments,
          "read_at" => @read_at,
          "subscription_url" => @subscription_url,
          "unread_at" => @unread_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # NotificationSettings
    class NotificationSettings
      include TypeHelpers
      # @!attribute [rw] state
      #   @return [String] one of Basecamp::Types::NotificationSettingsState::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] refresh_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :hide_badge_counts, :sort_pings_first, :state, :refresh_at, :refresh_in

      # @return [Array<Symbol>]
      def self.required_fields
        %i[hide_badge_counts sort_pings_first state].freeze
      end

      def initialize(data = {})
        @hide_badge_counts = parse_boolean(data["hide_badge_counts"])
        @sort_pings_first = parse_boolean(data["sort_pings_first"])
        @state = data["state"]
        @refresh_at = parse_datetime(data["refresh_at"])
        @refresh_in = parse_integer(data["refresh_in"])
      end

      def to_h
        {
          "hide_badge_counts" => @hide_badge_counts,
          "sort_pings_first" => @sort_pings_first,
          "state" => @state,
          "refresh_at" => @refresh_at,
          "refresh_in" => @refresh_in,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # OutOfOffice
    class OutOfOffice
      include TypeHelpers
      # @!attribute [rw] back_on_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] end_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :back_on_date, :enabled, :end_date, :ongoing, :person, :start_date

      def initialize(data = {})
        @back_on_date = data["back_on_date"]
        @enabled = parse_boolean(data["enabled"])
        @end_date = data["end_date"]
        @ongoing = parse_boolean(data["ongoing"])
        @person = parse_type(data["person"], "OutOfOfficePerson")
        @start_date = data["start_date"]
      end

      def to_h
        {
          "back_on_date" => @back_on_date,
          "enabled" => @enabled,
          "end_date" => @end_date,
          "ongoing" => @ongoing,
          "person" => @person,
          "start_date" => @start_date,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # OutOfOfficePayload
    class OutOfOfficePayload
      include TypeHelpers
      # @!attribute [rw] end_date
      #   @return [String] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] start_date
      #   @return [String] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :end_date, :start_date

      # @return [Array<Symbol>]
      def self.required_fields
        %i[end_date start_date].freeze
      end

      def initialize(data = {})
        @end_date = data["end_date"]
        @start_date = data["start_date"]
      end

      def to_h
        {
          "end_date" => @end_date,
          "start_date" => @start_date,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # OutOfOfficePerson
    class OutOfOfficePerson
      include TypeHelpers
      attr_accessor :avatar_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url id name].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Person
    class Person
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] tombstoned_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :id, :name, :admin, :attachable_sgid, :avatar_url, :bio, :boss, :can_access_hill_charts, :can_access_timesheet, :can_manage_people, :can_manage_projects, :can_ping, :client, :company, :created_at, :email_address, :employee, :location, :out_of_office, :owner, :personable_type, :tagline, :time_zone, :title, :tombstoned_at, :updated_at, :system_label

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_flexible_person_id(data["id"])
        @system_label = data["system_label"]
        @name = data["name"]
        @admin = parse_boolean(data["admin"])
        @attachable_sgid = data["attachable_sgid"]
        @avatar_url = data["avatar_url"]
        @bio = data["bio"]
        @boss = parse_type(data["boss"], "PersonBoss")
        @can_access_hill_charts = parse_boolean(data["can_access_hill_charts"])
        @can_access_timesheet = parse_boolean(data["can_access_timesheet"])
        @can_manage_people = parse_boolean(data["can_manage_people"])
        @can_manage_projects = parse_boolean(data["can_manage_projects"])
        @can_ping = parse_boolean(data["can_ping"])
        @client = parse_boolean(data["client"])
        @company = parse_type(data["company"], "PersonCompany")
        @created_at = parse_datetime(data["created_at"])
        @email_address = data["email_address"]
        @employee = parse_boolean(data["employee"])
        @location = data["location"]
        @out_of_office = parse_type(data["out_of_office"], "PersonOutOfOffice")
        @owner = parse_boolean(data["owner"])
        @personable_type = data["personable_type"]
        @tagline = data["tagline"]
        @time_zone = data["time_zone"]
        @title = data["title"]
        @tombstoned_at = parse_datetime(data["tombstoned_at"])
        @updated_at = parse_datetime(data["updated_at"])
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
          "admin" => @admin,
          "attachable_sgid" => @attachable_sgid,
          "avatar_url" => @avatar_url,
          "bio" => @bio,
          "boss" => @boss,
          "can_access_hill_charts" => @can_access_hill_charts,
          "can_access_timesheet" => @can_access_timesheet,
          "can_manage_people" => @can_manage_people,
          "can_manage_projects" => @can_manage_projects,
          "can_ping" => @can_ping,
          "client" => @client,
          "company" => @company,
          "created_at" => @created_at,
          "email_address" => @email_address,
          "employee" => @employee,
          "location" => @location,
          "out_of_office" => @out_of_office,
          "owner" => @owner,
          "personable_type" => @personable_type,
          "tagline" => @tagline,
          "time_zone" => @time_zone,
          "title" => @title,
          "tombstoned_at" => @tombstoned_at,
          "updated_at" => @updated_at,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PersonBoss
    class PersonBoss
      include TypeHelpers
      attr_accessor :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PersonCompany
    class PersonCompany
      include TypeHelpers
      attr_accessor :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PersonOutOfOffice
    class PersonOutOfOffice
      include TypeHelpers
      attr_accessor :back_on_date, :end_date, :start_date

      def initialize(data = {})
        @back_on_date = data["back_on_date"]
        @end_date = data["end_date"]
        @start_date = data["start_date"]
      end

      def to_h
        {
          "back_on_date" => @back_on_date,
          "end_date" => @end_date,
          "start_date" => @start_date,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Ping
    class Ping
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :avatar_url, :bookmark_url, :created_at, :id, :links, :named, :people, :room_url, :title, :updated_at, :url, :edit_title_url, :image_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url avatar_url bookmark_url created_at id links named people room_url title updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @avatar_url = data["avatar_url"]
        @bookmark_url = data["bookmark_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @links = parse_type(data["links"], "PingLinks")
        @named = parse_boolean(data["named"])
        @people = parse_array(data["people"], "Person")
        @room_url = data["room_url"]
        @title = data["title"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @edit_title_url = data["edit_title_url"]
        @image_url = data["image_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "avatar_url" => @avatar_url,
          "bookmark_url" => @bookmark_url,
          "created_at" => @created_at,
          "id" => @id,
          "links" => @links,
          "named" => @named,
          "people" => @people,
          "room_url" => @room_url,
          "title" => @title,
          "updated_at" => @updated_at,
          "url" => @url,
          "edit_title_url" => @edit_title_url,
          "image_url" => @image_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PingAutocompletable
    class PingAutocompletable
      include TypeHelpers
      attr_accessor :avatar_url, :name, :type, :value, :agent, :client, :company_id, :company_name, :description, :employee, :mentionable, :out_of_office, :rank, :status, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url name type value].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @name = data["name"]
        @type = data["type"]
        @value = data["value"]
        @agent = parse_boolean(data["agent"])
        @client = parse_boolean(data["client"])
        @company_id = data["company_id"]
        @company_name = data["company_name"]
        @description = data["description"]
        @employee = parse_boolean(data["employee"])
        @mentionable = parse_type(data["mentionable"], "PingAutocompletableMentionable")
        @out_of_office = parse_type(data["out_of_office"], "PingAutocompletableOutOfOffice")
        @rank = parse_integer(data["rank"])
        @status = data["status"]
        @url = data["url"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "name" => @name,
          "type" => @type,
          "value" => @value,
          "agent" => @agent,
          "client" => @client,
          "company_id" => @company_id,
          "company_name" => @company_name,
          "description" => @description,
          "employee" => @employee,
          "mentionable" => @mentionable,
          "out_of_office" => @out_of_office,
          "rank" => @rank,
          "status" => @status,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PingAutocompletableMentionable
    class PingAutocompletableMentionable
      include TypeHelpers
      attr_accessor :gid, :name, :sgid, :type

      # @return [Array<Symbol>]
      def self.required_fields
        %i[gid name sgid type].freeze
      end

      def initialize(data = {})
        @gid = data["gid"]
        @name = data["name"]
        @sgid = data["sgid"]
        @type = data["type"]
      end

      def to_h
        {
          "gid" => @gid,
          "name" => @name,
          "sgid" => @sgid,
          "type" => @type,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PingAutocompletableOutOfOffice
    class PingAutocompletableOutOfOffice
      include TypeHelpers
      attr_accessor :back_on_date, :end_date, :start_date

      # @return [Array<Symbol>]
      def self.required_fields
        %i[back_on_date end_date start_date].freeze
      end

      def initialize(data = {})
        @back_on_date = data["back_on_date"]
        @end_date = data["end_date"]
        @start_date = data["start_date"]
      end

      def to_h
        {
          "back_on_date" => @back_on_date,
          "end_date" => @end_date,
          "start_date" => @start_date,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PingGroupMatch
    class PingGroupMatch
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :avatar_url, :created_at, :id, :named, :people, :title, :updated_at, :url, :image_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url avatar_url created_at id named people title updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @avatar_url = data["avatar_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @named = parse_boolean(data["named"])
        @people = parse_array(data["people"], "Person")
        @title = data["title"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @image_url = data["image_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "avatar_url" => @avatar_url,
          "created_at" => @created_at,
          "id" => @id,
          "named" => @named,
          "people" => @people,
          "title" => @title,
          "updated_at" => @updated_at,
          "url" => @url,
          "image_url" => @image_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PingLinks
    class PingLinks
      include TypeHelpers
      attr_accessor :files, :lines

      # @return [Array<Symbol>]
      def self.required_fields
        %i[files lines].freeze
      end

      def initialize(data = {})
        @files = data["files"]
        @lines = data["lines"]
      end

      def to_h
        {
          "files" => @files,
          "lines" => @lines,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Preferences
    class Preferences
      include TypeHelpers
      attr_accessor :app_url, :first_week_day, :time_format, :time_zone_name, :url

      def initialize(data = {})
        @app_url = data["app_url"]
        @first_week_day = data["first_week_day"]
        @time_format = data["time_format"]
        @time_zone_name = data["time_zone_name"]
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "first_week_day" => @first_week_day,
          "time_format" => @time_format,
          "time_zone_name" => @time_zone_name,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PreferencesPayload
    class PreferencesPayload
      include TypeHelpers
      attr_accessor :first_week_day, :time_format, :time_zone_name

      def initialize(data = {})
        @first_week_day = data["first_week_day"]
        @time_format = data["time_format"]
        @time_zone_name = data["time_zone_name"]
      end

      def to_h
        {
          "first_week_day" => @first_week_day,
          "time_format" => @time_format,
          "time_zone_name" => @time_zone_name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # PreviewableAttachment
    class PreviewableAttachment
      include TypeHelpers
      # @!attribute [rw] app_url
      #   @deprecated This shape is deprecated since 2026-12: Never sent by Basecamp; read the notification's app_url instead
      # @!attribute [rw] filesize
      #   @deprecated This shape is deprecated since 2026-12: Never sent by Basecamp; read byte_size instead
      # @!attribute [rw] url
      #   @deprecated This shape is deprecated since 2026-12: Never sent by Basecamp; read download_url for the file, or preview_url for an image of it
      attr_accessor :app_url, :attachable_sgid, :byte_size, :caption, :content_type, :download_url, :filename, :filesize, :height, :id, :key, :preview_url, :previewable, :processing_preview, :sgid, :status_url, :thumbnail_url, :url, :width

      def initialize(data = {})
        @app_url = data["app_url"]
        @attachable_sgid = data["attachable_sgid"]
        @byte_size = parse_integer(data["byte_size"])
        @caption = data["caption"]
        @content_type = data["content_type"]
        @download_url = data["download_url"]
        @filename = data["filename"]
        @filesize = parse_integer(data["filesize"])
        @height = parse_integer(data["height"])
        @id = parse_integer(data["id"])
        @key = data["key"]
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @processing_preview = parse_boolean(data["processing_preview"])
        @sgid = data["sgid"]
        @status_url = data["status_url"]
        @thumbnail_url = data["thumbnail_url"]
        @url = data["url"]
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "attachable_sgid" => @attachable_sgid,
          "byte_size" => @byte_size,
          "caption" => @caption,
          "content_type" => @content_type,
          "download_url" => @download_url,
          "filename" => @filename,
          "filesize" => @filesize,
          "height" => @height,
          "id" => @id,
          "key" => @key,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "processing_preview" => @processing_preview,
          "sgid" => @sgid,
          "status_url" => @status_url,
          "thumbnail_url" => @thumbnail_url,
          "url" => @url,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Project
    class Project
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::ProjectStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] clientside
      #   @deprecated This shape is deprecated since 2024-01: Use Client Visibility feature instead
      # @!attribute [rw] end_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] purpose
      #   @return [String, nil] one of Basecamp::Types::ProjectPurpose::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :created_at, :id, :name, :people, :status, :updated_at, :url, :all_access, :bookmark_url, :bookmarked, :client_company, :clients_enabled, :clientside, :color, :description, :dock, :end_date, :logo, :purpose, :star_url, :starred, :start_date, :timesheet_enabled, :wallpaper

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url created_at id name people status updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @people = parse_type(data["people"], "ProjectPeople")
        @status = data["status"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @all_access = parse_boolean(data["all_access"])
        @bookmark_url = data["bookmark_url"]
        @bookmarked = parse_boolean(data["bookmarked"])
        @client_company = parse_type(data["client_company"], "ClientCompany")
        @clients_enabled = parse_boolean(data["clients_enabled"])
        @clientside = parse_type(data["clientside"], "ClientSide")
        @color = data["color"]
        @description = data["description"]
        @dock = parse_array(data["dock"], "DockItem")
        @end_date = data["end_date"]
        @logo = parse_type(data["logo"], "ProjectLogo")
        @purpose = data["purpose"]
        @star_url = data["star_url"]
        @starred = parse_boolean(data["starred"])
        @start_date = data["start_date"]
        @timesheet_enabled = parse_boolean(data["timesheet_enabled"])
        @wallpaper = parse_type(data["wallpaper"], "ProjectWallpaper")
      end

      def to_h
        {
          "app_url" => @app_url,
          "created_at" => @created_at,
          "id" => @id,
          "name" => @name,
          "people" => @people,
          "status" => @status,
          "updated_at" => @updated_at,
          "url" => @url,
          "all_access" => @all_access,
          "bookmark_url" => @bookmark_url,
          "bookmarked" => @bookmarked,
          "client_company" => @client_company,
          "clients_enabled" => @clients_enabled,
          "clientside" => @clientside,
          "color" => @color,
          "description" => @description,
          "dock" => @dock,
          "end_date" => @end_date,
          "logo" => @logo,
          "purpose" => @purpose,
          "star_url" => @star_url,
          "starred" => @starred,
          "start_date" => @start_date,
          "timesheet_enabled" => @timesheet_enabled,
          "wallpaper" => @wallpaper,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectAccessResult
    class ProjectAccessResult
      include TypeHelpers
      attr_accessor :granted, :revoked

      def initialize(data = {})
        @granted = parse_array(data["granted"], "Person")
        @revoked = parse_array(data["revoked"], "Person")
      end

      def to_h
        {
          "granted" => @granted,
          "revoked" => @revoked,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectClientEnablement
    class ProjectClientEnablement
      include TypeHelpers
      attr_accessor :clients_enabled

      # @return [Array<Symbol>]
      def self.required_fields
        %i[clients_enabled].freeze
      end

      def initialize(data = {})
        @clients_enabled = parse_boolean(data["clients_enabled"])
      end

      def to_h
        {
          "clients_enabled" => @clients_enabled,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectConstruction
    class ProjectConstruction
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::ProjectConstructionStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :id, :status, :project, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id status].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @status = data["status"]
        @project = parse_type(data["project"], "Project")
        @url = data["url"]
      end

      def to_h
        {
          "id" => @id,
          "status" => @status,
          "project" => @project,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectConstructionAttributes
    class ProjectConstructionAttributes
      include TypeHelpers
      # @!attribute [rw] admissions
      #   @return [String, nil] one of Basecamp::Types::AdmissionsPolicy::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :name, :admissions, :description, :start_date, :timesheet_enabled

      # @return [Array<Symbol>]
      def self.required_fields
        %i[name].freeze
      end

      def initialize(data = {})
        @name = data["name"]
        @admissions = data["admissions"]
        @description = data["description"]
        @start_date = data["start_date"]
        @timesheet_enabled = parse_boolean(data["timesheet_enabled"])
      end

      def to_h
        {
          "name" => @name,
          "admissions" => @admissions,
          "description" => @description,
          "start_date" => @start_date,
          "timesheet_enabled" => @timesheet_enabled,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectDirectoryEntry
    class ProjectDirectoryEntry
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::ProjectStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] purpose
      #   @return [String, nil] one of Basecamp::Types::ProjectPurpose::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :bookmark_url, :bookmarked, :can_join, :color, :id, :name, :star_url, :status, :client_name, :clients_enabled, :description, :purpose

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bookmark_url bookmarked can_join color id name star_url status].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bookmark_url = data["bookmark_url"]
        @bookmarked = parse_boolean(data["bookmarked"])
        @can_join = parse_boolean(data["can_join"])
        @color = data["color"]
        @id = parse_integer(data["id"])
        @name = data["name"]
        @star_url = data["star_url"]
        @status = data["status"]
        @client_name = data["client_name"]
        @clients_enabled = parse_boolean(data["clients_enabled"])
        @description = data["description"]
        @purpose = data["purpose"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bookmark_url" => @bookmark_url,
          "bookmarked" => @bookmarked,
          "can_join" => @can_join,
          "color" => @color,
          "id" => @id,
          "name" => @name,
          "star_url" => @star_url,
          "status" => @status,
          "client_name" => @client_name,
          "clients_enabled" => @clients_enabled,
          "description" => @description,
          "purpose" => @purpose,
        }.reject { |k, v| v.nil? && !["color"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectLogo
    class ProjectLogo
      include TypeHelpers
      attr_accessor :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[url].freeze
      end

      def initialize(data = {})
        @url = data["url"]
      end

      def to_h
        {
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectPeople
    class ProjectPeople
      include TypeHelpers
      attr_accessor :team

      # @return [Array<Symbol>]
      def self.required_fields
        %i[team].freeze
      end

      def initialize(data = {})
        @team = parse_type(data["team"], "ProjectTeam")
      end

      def to_h
        {
          "team" => @team,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectTeam
    class ProjectTeam
      include TypeHelpers
      attr_accessor :count, :sample

      # @return [Array<Symbol>]
      def self.required_fields
        %i[count sample].freeze
      end

      def initialize(data = {})
        @count = parse_integer(data["count"])
        @sample = parse_array(data["sample"], "ProjectTeamPerson")
      end

      def to_h
        {
          "count" => @count,
          "sample" => @sample,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectTeamPerson
    class ProjectTeamPerson
      include TypeHelpers
      attr_accessor :avatar_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url id name].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ProjectWallpaper
    class ProjectWallpaper
      include TypeHelpers
      attr_accessor :mode, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[mode url].freeze
      end

      def initialize(data = {})
        @mode = data["mode"]
        @url = data["url"]
      end

      def to_h
        {
          "mode" => @mode,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Question
    class Question
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :answers_count, :answers_url, :bookmark_url, :paused, :schedule, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @answers_count = parse_integer(data["answers_count"])
        @answers_url = data["answers_url"]
        @bookmark_url = data["bookmark_url"]
        @paused = parse_boolean(data["paused"])
        @schedule = parse_type(data["schedule"], "QuestionSchedule")
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "answers_count" => @answers_count,
          "answers_url" => @answers_url,
          "bookmark_url" => @bookmark_url,
          "paused" => @paused,
          "schedule" => @schedule,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionAnswer
    class QuestionAnswer
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] group_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :content, :content_attachments, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :comments_count, :comments_url, :group_on, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content content_attachments created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @group_on = data["group_on"]
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "group_on" => @group_on,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionAnswerPayload
    class QuestionAnswerPayload
      include TypeHelpers
      # @!attribute [rw] group_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :content, :group_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[content].freeze
      end

      def initialize(data = {})
        @content = data["content"]
        @group_on = data["group_on"]
      end

      def to_h
        {
          "content" => @content,
          "group_on" => @group_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionAnswerUpdatePayload
    class QuestionAnswerUpdatePayload
      include TypeHelpers
      # @!attribute [rw] group_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :content, :group_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[content].freeze
      end

      def initialize(data = {})
        @content = data["content"]
        @group_on = data["group_on"]
      end

      def to_h
        {
          "content" => @content,
          "group_on" => @group_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionReminder
    class QuestionReminder
      include TypeHelpers
      # @!attribute [rw] group_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] remind_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :group_on, :question, :remind_at, :reminder_id

      def initialize(data = {})
        @group_on = data["group_on"]
        @question = parse_type(data["question"], "Question")
        @remind_at = parse_datetime(data["remind_at"])
        @reminder_id = parse_integer(data["reminder_id"])
      end

      def to_h
        {
          "group_on" => @group_on,
          "question" => @question,
          "remind_at" => @remind_at,
          "reminder_id" => @reminder_id,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionSchedule
    class QuestionSchedule
      include TypeHelpers
      # @!attribute [rw] end_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :days, :end_date, :frequency, :hour, :minute, :month_interval, :start_date, :week_instance, :week_interval

      def initialize(data = {})
        @days = data["days"]
        @end_date = data["end_date"]
        @frequency = data["frequency"]
        @hour = parse_integer(data["hour"])
        @minute = parse_integer(data["minute"])
        @month_interval = parse_integer(data["month_interval"])
        @start_date = data["start_date"]
        @week_instance = parse_integer(data["week_instance"])
        @week_interval = parse_integer(data["week_interval"])
      end

      def to_h
        {
          "days" => @days,
          "end_date" => @end_date,
          "frequency" => @frequency,
          "hour" => @hour,
          "minute" => @minute,
          "month_interval" => @month_interval,
          "start_date" => @start_date,
          "week_instance" => @week_instance,
          "week_interval" => @week_interval,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # QuestionScheduleInput
    class QuestionScheduleInput
      include TypeHelpers
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :days, :frequency, :start_date, :time_of_day, :week_instance

      def initialize(data = {})
        @days = data["days"]
        @frequency = data["frequency"]
        @start_date = data["start_date"]
        @time_of_day = data["time_of_day"]
        @week_instance = parse_integer(data["week_instance"])
      end

      def to_h
        {
          "days" => @days,
          "frequency" => @frequency,
          "start_date" => @start_date,
          "time_of_day" => @time_of_day,
          "week_instance" => @week_instance,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Questionnaire
    class Questionnaire
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :name, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :questions_count, :questions_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status name status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @name = data["name"]
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @questions_count = parse_integer(data["questions_count"])
        @questions_url = data["questions_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "name" => @name,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "questions_count" => @questions_count,
          "questions_url" => @questions_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Recording
    class Recording
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] group_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] referenced_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :bubble_up_url, :category, :comments_count, :comments_url, :content, :content_attachments, :content_version, :description, :description_attachments, :excerpt, :excerpt_highlight, :from, :group_on, :parent, :ping_title, :position, :referenced_at, :replies_count, :replies_url, :service, :subject, :subscription_url, :subtasks_completed_count, :subtasks_count, :subtasks_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @bubble_up_url = data["bubble_up_url"]
        @category = parse_type(data["category"], "RecordingCategory")
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content = data["content"]
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @content_version = data["content_version"]
        @description = data["description"]
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @excerpt = data["excerpt"]
        @excerpt_highlight = data["excerpt_highlight"]
        @from = data["from"]
        @group_on = data["group_on"]
        @parent = parse_type(data["parent"], "RecordingParent")
        @ping_title = data["ping_title"]
        @position = parse_integer(data["position"])
        @referenced_at = parse_datetime(data["referenced_at"])
        @replies_count = parse_integer(data["replies_count"])
        @replies_url = data["replies_url"]
        @service = parse_type(data["service"], "DoorService")
        @subject = data["subject"]
        @subscription_url = data["subscription_url"]
        @subtasks_completed_count = parse_integer(data["subtasks_completed_count"])
        @subtasks_count = parse_integer(data["subtasks_count"])
        @subtasks_url = data["subtasks_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "bubble_up_url" => @bubble_up_url,
          "category" => @category,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content" => @content,
          "content_attachments" => @content_attachments,
          "content_version" => @content_version,
          "description" => @description,
          "description_attachments" => @description_attachments,
          "excerpt" => @excerpt,
          "excerpt_highlight" => @excerpt_highlight,
          "from" => @from,
          "group_on" => @group_on,
          "parent" => @parent,
          "ping_title" => @ping_title,
          "position" => @position,
          "referenced_at" => @referenced_at,
          "replies_count" => @replies_count,
          "replies_url" => @replies_url,
          "service" => @service,
          "subject" => @subject,
          "subscription_url" => @subscription_url,
          "subtasks_completed_count" => @subtasks_completed_count,
          "subtasks_count" => @subtasks_count,
          "subtasks_url" => @subtasks_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RecordingBucket
    class RecordingBucket
      include TypeHelpers
      attr_accessor :id, :name, :type, :app_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name type].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
        @type = data["type"]
        @app_url = data["app_url"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
          "type" => @type,
          "app_url" => @app_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RecordingCategory
    class RecordingCategory
      include TypeHelpers
      attr_accessor :id, :name, :icon

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
        @icon = data["icon"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
          "icon" => @icon,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RecordingCompletion
    class RecordingCompletion
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :creator

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at creator].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
      end

      def to_h
        {
          "created_at" => @created_at,
          "creator" => @creator,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RecordingParent
    class RecordingParent
      include TypeHelpers
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :id, :title, :type, :url, :bucket

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id title type url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @title = data["title"]
        @type = data["type"]
        @url = data["url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "title" => @title,
          "type" => @type,
          "url" => @url,
          "bucket" => @bucket,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RecurrenceSchedule
    class RecurrenceSchedule
      include TypeHelpers
      # @!attribute [rw] frequency
      #   @return [String] one of Basecamp::Types::RecurrenceFrequency::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] start_date
      #   @return [String] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] end_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :frequency, :hour, :minute, :start_date, :days, :duration, :end_date, :month_interval, :week_instance, :week_interval

      # @return [Array<Symbol>]
      def self.required_fields
        %i[frequency hour minute start_date].freeze
      end

      def initialize(data = {})
        @frequency = data["frequency"]
        @hour = parse_integer(data["hour"])
        @minute = parse_integer(data["minute"])
        @start_date = data["start_date"]
        @days = data["days"]
        @duration = parse_integer(data["duration"])
        @end_date = data["end_date"]
        @month_interval = parse_integer(data["month_interval"])
        @week_instance = parse_integer(data["week_instance"])
        @week_interval = parse_integer(data["week_interval"])
      end

      def to_h
        {
          "frequency" => @frequency,
          "hour" => @hour,
          "minute" => @minute,
          "start_date" => @start_date,
          "days" => @days,
          "duration" => @duration,
          "end_date" => @end_date,
          "month_interval" => @month_interval,
          "week_instance" => @week_instance,
          "week_interval" => @week_interval,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # RichTextAttachment
    class RichTextAttachment
      include TypeHelpers
      attr_accessor :byte_size, :content_type, :download_url, :filename, :id, :preview_url, :previewable, :sgid, :thumbnail_url, :caption, :height, :width

      # @return [Array<Symbol>]
      def self.required_fields
        %i[byte_size content_type download_url filename id preview_url previewable sgid thumbnail_url].freeze
      end

      def initialize(data = {})
        @byte_size = parse_integer(data["byte_size"])
        @content_type = data["content_type"]
        @download_url = data["download_url"]
        @filename = data["filename"]
        @id = parse_integer(data["id"])
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @sgid = data["sgid"]
        @thumbnail_url = data["thumbnail_url"]
        @caption = data["caption"]
        @height = parse_integer(data["height"])
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "byte_size" => @byte_size,
          "content_type" => @content_type,
          "download_url" => @download_url,
          "filename" => @filename,
          "id" => @id,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "sgid" => @sgid,
          "thumbnail_url" => @thumbnail_url,
          "caption" => @caption,
          "height" => @height,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Schedule
    class Schedule
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :entries_count, :entries_url, :include_due_assignments, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @entries_count = parse_integer(data["entries_count"])
        @entries_url = data["entries_url"]
        @include_due_assignments = parse_boolean(data["include_due_assignments"])
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "entries_count" => @entries_count,
          "entries_url" => @entries_url,
          "include_due_assignments" => @include_due_assignments,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ScheduleAttributes
    class ScheduleAttributes
      include TypeHelpers
      # @!attribute [rw] end_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] start_date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :end_date, :start_date

      def initialize(data = {})
        @end_date = data["end_date"]
        @start_date = data["start_date"]
      end

      def to_h
        {
          "end_date" => @end_date,
          "start_date" => @start_date,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ScheduleEntry
    class ScheduleEntry
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] ends_at
      #   @return [String] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] starts_at
      #   @return [String] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :all_day, :app_url, :bucket, :created_at, :creator, :description_attachments, :ends_at, :id, :inherits_status, :parent, :starts_at, :status, :summary, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :comments_count, :comments_url, :description, :highlighted, :join_url, :participants, :recurrence_schedule, :subscription_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[all_day app_url bucket created_at creator description_attachments ends_at id inherits_status parent starts_at status summary title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @all_day = parse_boolean(data["all_day"])
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @ends_at = data["ends_at"]
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @starts_at = data["starts_at"]
        @status = data["status"]
        @summary = data["summary"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @description = data["description"]
        @highlighted = parse_boolean(data["highlighted"])
        @join_url = data["join_url"]
        @participants = parse_array(data["participants"], "Person")
        @recurrence_schedule = parse_type(data["recurrence_schedule"], "RecurrenceSchedule")
        @subscription_url = data["subscription_url"]
      end

      def to_h
        {
          "all_day" => @all_day,
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "ends_at" => @ends_at,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "starts_at" => @starts_at,
          "status" => @status,
          "summary" => @summary,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "description" => @description,
          "highlighted" => @highlighted,
          "join_url" => @join_url,
          "participants" => @participants,
          "recurrence_schedule" => @recurrence_schedule,
          "subscription_url" => @subscription_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # ScheduleEntryRecurrence
    class ScheduleEntryRecurrence
      include TypeHelpers
      # @!attribute [rw] frequency
      #   @return [String] one of Basecamp::Types::RecurrenceFrequency::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :frequency, :days, :month_interval, :week_instance, :week_interval

      # @return [Array<Symbol>]
      def self.required_fields
        %i[frequency].freeze
      end

      def initialize(data = {})
        @frequency = data["frequency"]
        @days = data["days"]
        @month_interval = parse_integer(data["month_interval"])
        @week_instance = parse_integer(data["week_instance"])
        @week_interval = parse_integer(data["week_interval"])
      end

      def to_h
        {
          "frequency" => @frequency,
          "days" => @days,
          "month_interval" => @month_interval,
          "week_instance" => @week_instance,
          "week_interval" => @week_interval,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # SearchMetadata
    class SearchMetadata
      include TypeHelpers
      attr_accessor :default_bucket_label, :default_circle_label, :default_creator_label, :default_file_type_label, :default_type_label, :file_search_types, :recording_search_types

      # @return [Array<Symbol>]
      def self.required_fields
        %i[default_bucket_label default_circle_label default_creator_label default_file_type_label default_type_label file_search_types recording_search_types].freeze
      end

      def initialize(data = {})
        @default_bucket_label = data["default_bucket_label"]
        @default_circle_label = data["default_circle_label"]
        @default_creator_label = data["default_creator_label"]
        @default_file_type_label = data["default_file_type_label"]
        @default_type_label = data["default_type_label"]
        @file_search_types = parse_array(data["file_search_types"], "SearchType")
        @recording_search_types = parse_array(data["recording_search_types"], "SearchType")
      end

      def to_h
        {
          "default_bucket_label" => @default_bucket_label,
          "default_circle_label" => @default_circle_label,
          "default_creator_label" => @default_creator_label,
          "default_file_type_label" => @default_file_type_label,
          "default_type_label" => @default_type_label,
          "file_search_types" => @file_search_types,
          "recording_search_types" => @recording_search_types,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # SearchResult
    class SearchResult
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] ends_at
      #   @return [String, nil] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] starts_at
      #   @return [String, nil] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :content, :description, :all_day, :app_download_url, :app_url, :archived_cards_count, :attachments, :bookmark_url, :boosts_count, :boosts_url, :bubble_up_url, :bucket, :byte_size, :cards_count, :cards_url, :category, :color, :comment_count, :comments_count, :comments_url, :completed, :content_attachments, :content_type, :created_at, :creator, :description_attachments, :documents_count, :download_url, :ends_at, :filename, :height, :id, :image_url, :inherits_status, :language, :name, :on_hold, :original, :original_id, :parent, :plain_text_content, :plain_text_description, :position, :preview_url, :previewable, :sound_url, :starts_at, :status, :subject, :subscribers, :subscription_url, :summary, :thumbnail_url, :title, :type, :updated_at, :uploads_count, :url, :vaults_count, :visible_to_clients, :width

      # @return [Array<Symbol>]
      def self.required_fields
        %i[content description].freeze
      end

      def initialize(data = {})
        @content = data["content"]
        @description = data["description"]
        @all_day = parse_boolean(data["all_day"])
        @app_download_url = data["app_download_url"]
        @app_url = data["app_url"]
        @archived_cards_count = parse_integer(data["archived_cards_count"])
        @attachments = parse_array(data["attachments"], "SearchResultAttachment")
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @bubble_up_url = data["bubble_up_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @byte_size = parse_integer(data["byte_size"])
        @cards_count = parse_integer(data["cards_count"])
        @cards_url = data["cards_url"]
        @category = parse_type(data["category"], "RecordingCategory")
        @color = data["color"]
        @comment_count = parse_integer(data["comment_count"])
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @completed = parse_boolean(data["completed"])
        @content_attachments = parse_array(data["content_attachments"], "RichTextAttachment")
        @content_type = data["content_type"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @documents_count = parse_integer(data["documents_count"])
        @download_url = data["download_url"]
        @ends_at = data["ends_at"]
        @filename = data["filename"]
        @height = parse_integer(data["height"])
        @id = parse_integer(data["id"])
        @image_url = data["image_url"]
        @inherits_status = parse_boolean(data["inherits_status"])
        @language = data["language"]
        @name = data["name"]
        @on_hold = parse_type(data["on_hold"], "CardColumnOnHold")
        @original = parse_type(data["original"], "CampfireLineOriginal")
        @original_id = parse_integer(data["original_id"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @plain_text_content = data["plain_text_content"]
        @plain_text_description = data["plain_text_description"]
        @position = parse_integer(data["position"])
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @sound_url = data["sound_url"]
        @starts_at = data["starts_at"]
        @status = data["status"]
        @subject = data["subject"]
        @subscribers = parse_array(data["subscribers"], "Person")
        @subscription_url = data["subscription_url"]
        @summary = data["summary"]
        @thumbnail_url = data["thumbnail_url"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @uploads_count = parse_integer(data["uploads_count"])
        @url = data["url"]
        @vaults_count = parse_integer(data["vaults_count"])
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "content" => @content,
          "description" => @description,
          "all_day" => @all_day,
          "app_download_url" => @app_download_url,
          "app_url" => @app_url,
          "archived_cards_count" => @archived_cards_count,
          "attachments" => @attachments,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "bubble_up_url" => @bubble_up_url,
          "bucket" => @bucket,
          "byte_size" => @byte_size,
          "cards_count" => @cards_count,
          "cards_url" => @cards_url,
          "category" => @category,
          "color" => @color,
          "comment_count" => @comment_count,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "completed" => @completed,
          "content_attachments" => @content_attachments,
          "content_type" => @content_type,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "documents_count" => @documents_count,
          "download_url" => @download_url,
          "ends_at" => @ends_at,
          "filename" => @filename,
          "height" => @height,
          "id" => @id,
          "image_url" => @image_url,
          "inherits_status" => @inherits_status,
          "language" => @language,
          "name" => @name,
          "on_hold" => @on_hold,
          "original" => @original,
          "original_id" => @original_id,
          "parent" => @parent,
          "plain_text_content" => @plain_text_content,
          "plain_text_description" => @plain_text_description,
          "position" => @position,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "sound_url" => @sound_url,
          "starts_at" => @starts_at,
          "status" => @status,
          "subject" => @subject,
          "subscribers" => @subscribers,
          "subscription_url" => @subscription_url,
          "summary" => @summary,
          "thumbnail_url" => @thumbnail_url,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "uploads_count" => @uploads_count,
          "url" => @url,
          "vaults_count" => @vaults_count,
          "visible_to_clients" => @visible_to_clients,
          "width" => @width,
        }.reject { |k, v| v.nil? && !["content", "description"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # SearchResultAttachment
    class SearchResultAttachment
      include TypeHelpers
      attr_accessor :byte_size, :content_type, :download_url, :filename, :caption, :height, :id, :preview_url, :previewable, :sgid, :thumbnail_url, :title, :url, :width

      # @return [Array<Symbol>]
      def self.required_fields
        %i[byte_size content_type download_url filename].freeze
      end

      def initialize(data = {})
        @byte_size = parse_integer(data["byte_size"])
        @content_type = data["content_type"]
        @download_url = data["download_url"]
        @filename = data["filename"]
        @caption = data["caption"]
        @height = parse_integer(data["height"])
        @id = parse_integer(data["id"])
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @sgid = data["sgid"]
        @thumbnail_url = data["thumbnail_url"]
        @title = data["title"]
        @url = data["url"]
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "byte_size" => @byte_size,
          "content_type" => @content_type,
          "download_url" => @download_url,
          "filename" => @filename,
          "caption" => @caption,
          "height" => @height,
          "id" => @id,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "sgid" => @sgid,
          "thumbnail_url" => @thumbnail_url,
          "title" => @title,
          "url" => @url,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # SearchType
    class SearchType
      include TypeHelpers
      attr_accessor :key, :value

      # @return [Array<Symbol>]
      def self.required_fields
        %i[key value].freeze
      end

      def initialize(data = {})
        @key = data["key"]
        @value = data["value"]
      end

      def to_h
        {
          "key" => @key,
          "value" => @value,
        }.reject { |k, v| v.nil? && !["key"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Subscription
    class Subscription
      include TypeHelpers
      attr_accessor :count, :subscribed, :url, :subscribers

      # @return [Array<Symbol>]
      def self.required_fields
        %i[count subscribed url].freeze
      end

      def initialize(data = {})
        @count = parse_integer(data["count"])
        @subscribed = parse_boolean(data["subscribed"])
        @url = data["url"]
        @subscribers = parse_array(data["subscribers"], "Person")
      end

      def to_h
        {
          "count" => @count,
          "subscribed" => @subscribed,
          "url" => @url,
          "subscribers" => @subscribers,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Subtask
    class Subtask
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] completed_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      #   @deprecated This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead
      # @!attribute [rw] completer
      #   @deprecated This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :assignees, :bookmark_url, :completed, :completed_at, :completer, :completion, :completion_url, :due_on, :position

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @assignees = parse_array(data["assignees"], "Person")
        @bookmark_url = data["bookmark_url"]
        @completed = parse_boolean(data["completed"])
        @completed_at = parse_datetime(data["completed_at"])
        @completer = parse_type(data["completer"], "Person")
        @completion = parse_type(data["completion"], "RecordingCompletion")
        @completion_url = data["completion_url"]
        @due_on = data["due_on"]
        @position = parse_integer(data["position"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "assignees" => @assignees,
          "bookmark_url" => @bookmark_url,
          "completed" => @completed,
          "completed_at" => @completed_at,
          "completer" => @completer,
          "completion" => @completion,
          "completion_url" => @completion_url,
          "due_on" => @due_on,
          "position" => @position,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Template
    class Template
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::ProjectStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :created_at, :id, :name, :updated_at, :app_url, :description, :dock, :status, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at id name updated_at].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @name = data["name"]
        @updated_at = parse_datetime(data["updated_at"])
        @app_url = data["app_url"]
        @description = data["description"]
        @dock = parse_array(data["dock"], "DockItem")
        @status = data["status"]
        @url = data["url"]
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "name" => @name,
          "updated_at" => @updated_at,
          "app_url" => @app_url,
          "description" => @description,
          "dock" => @dock,
          "status" => @status,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TemplateLibraryCardTables
    class TemplateLibraryCardTables
      include TypeHelpers
      attr_accessor :bucket, :card_tables, :kanban_boardset

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket card_tables kanban_boardset].freeze
      end

      def initialize(data = {})
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @card_tables = parse_array(data["card_tables"], "Recording")
        @kanban_boardset = data["kanban_boardset"]
      end

      def to_h
        {
          "bucket" => @bucket,
          "card_tables" => @card_tables,
          "kanban_boardset" => @kanban_boardset,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TemplateLibraryConfirmationPerson
    class TemplateLibraryConfirmationPerson
      include TypeHelpers
      attr_accessor :avatar_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url id name].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TemplateLibraryCopy
    class TemplateLibraryCopy
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::FilingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :destination_parent_id, :id, :source_recording_id, :status, :url, :destination_card_table, :destination_todolist

      # @return [Array<Symbol>]
      def self.required_fields
        %i[destination_parent_id id source_recording_id status url].freeze
      end

      def initialize(data = {})
        @destination_parent_id = parse_integer(data["destination_parent_id"])
        @id = parse_integer(data["id"])
        @source_recording_id = parse_integer(data["source_recording_id"])
        @status = data["status"]
        @url = data["url"]
        @destination_card_table = parse_type(data["destination_card_table"], "CardTable")
        @destination_todolist = parse_type(data["destination_todolist"], "Todolist")
      end

      def to_h
        {
          "destination_parent_id" => @destination_parent_id,
          "id" => @id,
          "source_recording_id" => @source_recording_id,
          "status" => @status,
          "url" => @url,
          "destination_card_table" => @destination_card_table,
          "destination_todolist" => @destination_todolist,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TemplateLibraryTodolists
    class TemplateLibraryTodolists
      include TypeHelpers
      attr_accessor :bucket, :todolists, :todoset

      # @return [Array<Symbol>]
      def self.required_fields
        %i[bucket todolists todoset].freeze
      end

      def initialize(data = {})
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @todolists = parse_array(data["todolists"], "Todolist")
        @todoset = parse_type(data["todoset"], "RecordingParent")
      end

      def to_h
        {
          "bucket" => @bucket,
          "todolists" => @todolists,
          "todoset" => @todoset,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Templatification
    class Templatification
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::FilingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :id, :source_recording_id, :status, :url, :destination_card_table, :destination_todolist

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id source_recording_id status url].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @source_recording_id = parse_integer(data["source_recording_id"])
        @status = data["status"]
        @url = data["url"]
        @destination_card_table = parse_type(data["destination_card_table"], "CardTable")
        @destination_todolist = parse_type(data["destination_todolist"], "Todolist")
      end

      def to_h
        {
          "id" => @id,
          "source_recording_id" => @source_recording_id,
          "status" => @status,
          "url" => @url,
          "destination_card_table" => @destination_card_table,
          "destination_todolist" => @destination_todolist,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimeZoneSuggestion
    class TimeZoneSuggestion
      include TypeHelpers
      # @!attribute [rw] parts_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :current_time_zone_label, :time_zone_label, :time_zone_name, :difference, :parts_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[current_time_zone_label time_zone_label time_zone_name].freeze
      end

      def initialize(data = {})
        @current_time_zone_label = data["current_time_zone_label"]
        @time_zone_label = data["time_zone_label"]
        @time_zone_name = data["time_zone_name"]
        @difference = parse_integer(data["difference"])
        @parts_on = data["parts_on"]
      end

      def to_h
        {
          "current_time_zone_label" => @current_time_zone_label,
          "time_zone_label" => @time_zone_label,
          "time_zone_name" => @time_zone_name,
          "difference" => @difference,
          "parts_on" => @parts_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimelineAttachment
    class TimelineAttachment
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_download_url, :app_url, :attachable_sgid, :bookmark_url, :boosts_count, :boosts_url, :bucket, :byte_size, :caption, :comments_count, :comments_url, :content_type, :created_at, :creator, :description, :description_attachments, :download_url, :filename, :height, :id, :inherits_status, :key, :parent, :position, :preview_url, :previewable, :sgid, :status, :status_url, :subscription_url, :thumbnail_url, :title, :type, :updated_at, :url, :visible_to_clients, :width

      def initialize(data = {})
        @app_download_url = data["app_download_url"]
        @app_url = data["app_url"]
        @attachable_sgid = data["attachable_sgid"]
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @byte_size = parse_integer(data["byte_size"])
        @caption = data["caption"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content_type = data["content_type"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description = data["description"]
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @download_url = data["download_url"]
        @filename = data["filename"]
        @height = parse_integer(data["height"])
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @key = data["key"]
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @preview_url = data["preview_url"]
        @previewable = parse_boolean(data["previewable"])
        @sgid = data["sgid"]
        @status = data["status"]
        @status_url = data["status_url"]
        @subscription_url = data["subscription_url"]
        @thumbnail_url = data["thumbnail_url"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "app_download_url" => @app_download_url,
          "app_url" => @app_url,
          "attachable_sgid" => @attachable_sgid,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "bucket" => @bucket,
          "byte_size" => @byte_size,
          "caption" => @caption,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content_type" => @content_type,
          "created_at" => @created_at,
          "creator" => @creator,
          "description" => @description,
          "description_attachments" => @description_attachments,
          "download_url" => @download_url,
          "filename" => @filename,
          "height" => @height,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "key" => @key,
          "parent" => @parent,
          "position" => @position,
          "preview_url" => @preview_url,
          "previewable" => @previewable,
          "sgid" => @sgid,
          "status" => @status,
          "status_url" => @status_url,
          "subscription_url" => @subscription_url,
          "thumbnail_url" => @thumbnail_url,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimelineBucket
    class TimelineBucket
      include TypeHelpers
      attr_accessor :id, :name, :app_url, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
        @app_url = data["app_url"]
        @url = data["url"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
          "app_url" => @app_url,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimelineEvent
    class TimelineEvent
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :action, :app_url, :attachments, :avatars_sample, :bucket, :created_at, :creator, :data, :id, :kind, :parent_recording_id, :summary_excerpt, :target, :title, :url

      def initialize(data = {})
        @action = data["action"]
        @app_url = data["app_url"]
        @attachments = parse_array(data["attachments"], "TimelineAttachment")
        @avatars_sample = data["avatars_sample"]
        @bucket = parse_type(data["bucket"], "TimelineBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @data = parse_type(data["data"], "TimelineEventData")
        @id = parse_integer(data["id"])
        @kind = data["kind"]
        @parent_recording_id = parse_integer(data["parent_recording_id"])
        @summary_excerpt = data["summary_excerpt"]
        @target = data["target"]
        @title = data["title"]
        @url = data["url"]
      end

      def to_h
        {
          "action" => @action,
          "app_url" => @app_url,
          "attachments" => @attachments,
          "avatars_sample" => @avatars_sample,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "data" => @data,
          "id" => @id,
          "kind" => @kind,
          "parent_recording_id" => @parent_recording_id,
          "summary_excerpt" => @summary_excerpt,
          "target" => @target,
          "title" => @title,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimelineEventData
    class TimelineEventData
      include TypeHelpers
      # @!attribute [rw] ends_at
      #   @return [String, nil] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] starts_at
      #   @return [String, nil] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      attr_accessor :all_day, :ends_at, :starts_at

      # @return [Array<Symbol>]
      def self.required_fields
        %i[all_day ends_at starts_at].freeze
      end

      def initialize(data = {})
        @all_day = parse_boolean(data["all_day"])
        @ends_at = data["ends_at"]
        @starts_at = data["starts_at"]
      end

      def to_h
        {
          "all_day" => @all_day,
          "ends_at" => @ends_at,
          "starts_at" => @starts_at,
        }.reject { |k, v| v.nil? && !["ends_at", "starts_at"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TimesheetEntry
    class TimesheetEntry
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] date
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :date, :description, :hours, :person

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @date = data["date"]
        @description = data["description"]
        @hours = data["hours"]
        @person = parse_type(data["person"], "Person")
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "date" => @date,
          "description" => @description,
          "hours" => @hours,
          "person" => @person,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Todo
    class Todo
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] starts_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :bucket, :content, :created_at, :creator, :description_attachments, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :assignees, :bookmark_url, :boosts_count, :boosts_url, :can_archive_or_trash, :can_move, :can_share_publicly, :comments_count, :comments_url, :completed, :completion, :completion_subscribers, :completion_url, :description, :due_on, :position, :repetition_schedule, :starts_on, :steps, :subscription_url, :subtasks_completed_count, :subtasks_count, :subtasks_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket content created_at creator description_attachments id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @content = data["content"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "TodoParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @assignees = parse_array(data["assignees"], "Person")
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @can_archive_or_trash = parse_boolean(data["can_archive_or_trash"])
        @can_move = parse_boolean(data["can_move"])
        @can_share_publicly = parse_boolean(data["can_share_publicly"])
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @completed = parse_boolean(data["completed"])
        @completion = parse_type(data["completion"], "RecordingCompletion")
        @completion_subscribers = parse_array(data["completion_subscribers"], "Person")
        @completion_url = data["completion_url"]
        @description = data["description"]
        @due_on = data["due_on"]
        @position = parse_integer(data["position"])
        @repetition_schedule = parse_type(data["repetition_schedule"], "RecurrenceSchedule")
        @starts_on = data["starts_on"]
        @steps = parse_array(data["steps"], "Subtask")
        @subscription_url = data["subscription_url"]
        @subtasks_completed_count = parse_integer(data["subtasks_completed_count"])
        @subtasks_count = parse_integer(data["subtasks_count"])
        @subtasks_url = data["subtasks_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "content" => @content,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "assignees" => @assignees,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "can_archive_or_trash" => @can_archive_or_trash,
          "can_move" => @can_move,
          "can_share_publicly" => @can_share_publicly,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "completed" => @completed,
          "completion" => @completion,
          "completion_subscribers" => @completion_subscribers,
          "completion_url" => @completion_url,
          "description" => @description,
          "due_on" => @due_on,
          "position" => @position,
          "repetition_schedule" => @repetition_schedule,
          "starts_on" => @starts_on,
          "steps" => @steps,
          "subscription_url" => @subscription_url,
          "subtasks_completed_count" => @subtasks_completed_count,
          "subtasks_count" => @subtasks_count,
          "subtasks_url" => @subtasks_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TodoBucket
    class TodoBucket
      include TypeHelpers
      attr_accessor :id, :name, :type, :app_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name type].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
        @type = data["type"]
        @app_url = data["app_url"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
          "type" => @type,
          "app_url" => @app_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TodoParent
    class TodoParent
      include TypeHelpers
      # @!attribute [rw] type
      #   @return [String] one of Basecamp::Types::RecordingType::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :app_url, :id, :title, :type, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url id title type url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @id = parse_integer(data["id"])
        @title = data["title"]
        @type = data["type"]
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "id" => @id,
          "title" => @title,
          "type" => @type,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TodoRepetitionPattern
    class TodoRepetitionPattern
      include TypeHelpers
      # @!attribute [rw] frequency
      #   @return [String] one of Basecamp::Types::RecurrenceFrequency::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :frequency, :days, :month_interval, :week_instance, :week_interval

      # @return [Array<Symbol>]
      def self.required_fields
        %i[frequency].freeze
      end

      def initialize(data = {})
        @frequency = data["frequency"]
        @days = data["days"]
        @month_interval = parse_integer(data["month_interval"])
        @week_instance = parse_integer(data["week_instance"])
        @week_interval = parse_integer(data["week_interval"])
      end

      def to_h
        {
          "frequency" => @frequency,
          "days" => @days,
          "month_interval" => @month_interval,
          "week_instance" => @week_instance,
          "week_interval" => @week_interval,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TodoRepetitionScheduleAttributes
    class TodoRepetitionScheduleAttributes
      include TypeHelpers
      # @!attribute [rw] repeats_until
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :schedule, :repeats_until

      # @return [Array<Symbol>]
      def self.required_fields
        %i[schedule].freeze
      end

      def initialize(data = {})
        @schedule = parse_type(data["schedule"], "TodoRepetitionPattern")
        @repeats_until = data["repeats_until"]
      end

      def to_h
        {
          "schedule" => @schedule,
          "repeats_until" => @repeats_until,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Todolist
    class Todolist
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bubble_up_url, :bucket, :color, :comments_app_url, :created_at, :creator, :description, :description_attachments, :id, :inherits_status, :name, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :app_todos_url, :archived_groups_count, :archived_todos_count, :bookmark_url, :boosts_count, :boosts_url, :can_archive_or_trash, :can_move, :can_share_publicly, :comments_count, :comments_url, :completed, :completed_ratio, :group_position_url, :groups, :groups_url, :plain_text_description, :position, :recently_completed_todos, :remaining_todos, :subscription_url, :todos_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bubble_up_url bucket color comments_app_url created_at creator description description_attachments id inherits_status name parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bubble_up_url = data["bubble_up_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @color = data["color"]
        @comments_app_url = data["comments_app_url"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description = data["description"]
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @name = data["name"]
        @parent = parse_type(data["parent"], "TodoParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @app_todos_url = data["app_todos_url"]
        @archived_groups_count = parse_integer(data["archived_groups_count"])
        @archived_todos_count = parse_integer(data["archived_todos_count"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @can_archive_or_trash = parse_boolean(data["can_archive_or_trash"])
        @can_move = parse_boolean(data["can_move"])
        @can_share_publicly = parse_boolean(data["can_share_publicly"])
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @completed = parse_boolean(data["completed"])
        @completed_ratio = data["completed_ratio"]
        @group_position_url = data["group_position_url"]
        @groups = parse_array(data["groups"], "Todolist")
        @groups_url = data["groups_url"]
        @plain_text_description = data["plain_text_description"]
        @position = parse_integer(data["position"])
        @recently_completed_todos = parse_array(data["recently_completed_todos"], "Todo")
        @remaining_todos = parse_array(data["remaining_todos"], "Todo")
        @subscription_url = data["subscription_url"]
        @todos_url = data["todos_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bubble_up_url" => @bubble_up_url,
          "bucket" => @bucket,
          "color" => @color,
          "comments_app_url" => @comments_app_url,
          "created_at" => @created_at,
          "creator" => @creator,
          "description" => @description,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "name" => @name,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "app_todos_url" => @app_todos_url,
          "archived_groups_count" => @archived_groups_count,
          "archived_todos_count" => @archived_todos_count,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "can_archive_or_trash" => @can_archive_or_trash,
          "can_move" => @can_move,
          "can_share_publicly" => @can_share_publicly,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "completed" => @completed,
          "completed_ratio" => @completed_ratio,
          "group_position_url" => @group_position_url,
          "groups" => @groups,
          "groups_url" => @groups_url,
          "plain_text_description" => @plain_text_description,
          "position" => @position,
          "recently_completed_todos" => @recently_completed_todos,
          "remaining_todos" => @remaining_todos,
          "subscription_url" => @subscription_url,
          "todos_url" => @todos_url,
        }.reject { |k, v| v.nil? && !["color"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Todoset
    class Todoset
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] app_todolists_url
      #   @deprecated This shape is deprecated since 2026-12: Never sent by Basecamp, which spells the key app_todoslists_url; read that instead
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :name, :status, :title, :type, :updated_at, :url, :visible_to_clients, :app_todolists_url, :app_todos_url, :app_todoslists_url, :archived_todolists_count, :archived_todos_count, :bookmark_url, :can_move, :can_share_publicly, :completed, :completed_loose_todos_count, :completed_ratio, :hill_chart_url, :position, :todolists, :todolists_count, :todolists_url, :todos_count, :todos_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status name status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @name = data["name"]
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @app_todolists_url = data["app_todolists_url"]
        @app_todos_url = data["app_todos_url"]
        @app_todoslists_url = data["app_todoslists_url"]
        @archived_todolists_count = parse_integer(data["archived_todolists_count"])
        @archived_todos_count = parse_integer(data["archived_todos_count"])
        @bookmark_url = data["bookmark_url"]
        @can_move = parse_boolean(data["can_move"])
        @can_share_publicly = parse_boolean(data["can_share_publicly"])
        @completed = parse_boolean(data["completed"])
        @completed_loose_todos_count = parse_integer(data["completed_loose_todos_count"])
        @completed_ratio = data["completed_ratio"]
        @hill_chart_url = data["hill_chart_url"]
        @position = parse_integer(data["position"])
        @todolists = parse_array(data["todolists"], "TodosetTodolist")
        @todolists_count = parse_integer(data["todolists_count"])
        @todolists_url = data["todolists_url"]
        @todos_count = parse_integer(data["todos_count"])
        @todos_url = data["todos_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "name" => @name,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "app_todolists_url" => @app_todolists_url,
          "app_todos_url" => @app_todos_url,
          "app_todoslists_url" => @app_todoslists_url,
          "archived_todolists_count" => @archived_todolists_count,
          "archived_todos_count" => @archived_todos_count,
          "bookmark_url" => @bookmark_url,
          "can_move" => @can_move,
          "can_share_publicly" => @can_share_publicly,
          "completed" => @completed,
          "completed_loose_todos_count" => @completed_loose_todos_count,
          "completed_ratio" => @completed_ratio,
          "hill_chart_url" => @hill_chart_url,
          "position" => @position,
          "todolists" => @todolists,
          "todolists_count" => @todolists_count,
          "todolists_url" => @todolists_url,
          "todos_count" => @todos_count,
          "todos_url" => @todos_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # TodosetTodolist
    class TodosetTodolist
      include TypeHelpers
      attr_accessor :app_url, :completed, :completed_ratio, :description, :id, :title, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url completed completed_ratio description id title url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @completed = parse_boolean(data["completed"])
        @completed_ratio = data["completed_ratio"]
        @description = data["description"]
        @id = parse_integer(data["id"])
        @title = data["title"]
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "completed" => @completed,
          "completed_ratio" => @completed_ratio,
          "description" => @description,
          "id" => @id,
          "title" => @title,
          "url" => @url,
        }.reject { |k, v| v.nil? && !["description"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Tool
    class Tool
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String, nil] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :created_at, :creator, :id, :inherits_status, :title, :type, :updated_at, :visible_to_clients, :app_url, :bookmark_url, :bucket, :enabled, :name, :parent, :position, :status, :subscription_url, :url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at creator id inherits_status title type updated_at visible_to_clients].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @app_url = data["app_url"]
        @bookmark_url = data["bookmark_url"]
        @bucket = parse_type(data["bucket"], "RecordingBucket")
        @enabled = parse_boolean(data["enabled"])
        @name = data["name"]
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @status = data["status"]
        @subscription_url = data["subscription_url"]
        @url = data["url"]
      end

      def to_h
        {
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "visible_to_clients" => @visible_to_clients,
          "app_url" => @app_url,
          "bookmark_url" => @bookmark_url,
          "bucket" => @bucket,
          "enabled" => @enabled,
          "name" => @name,
          "parent" => @parent,
          "position" => @position,
          "status" => @status,
          "subscription_url" => @subscription_url,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Unread
    class Unread
      include TypeHelpers
      attr_accessor :identifier, :readable, :section

      # @return [Array<Symbol>]
      def self.required_fields
        %i[identifier readable section].freeze
      end

      def initialize(data = {})
        @identifier = data["identifier"]
        @readable = data["readable"]
        @section = data["section"]
      end

      def to_h
        {
          "identifier" => @identifier,
          "readable" => @readable,
          "section" => @section,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingAssignable
    class UpcomingAssignable
      include TypeHelpers
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] due_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      # @!attribute [rw] starts_on
      #   @return [String, nil] calendar date as sent, YYYY-MM-DD (format: date)
      attr_accessor :app_url, :assignees, :bucket, :comments_count, :completed, :completion_url, :content, :id, :parent, :repeating, :status, :type, :url, :visible_to_clients, :completion, :due_on, :starts_on

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url assignees bucket comments_count completed completion_url content id parent repeating status type url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @assignees = parse_array(data["assignees"], "UpcomingSchedulePerson")
        @bucket = parse_type(data["bucket"], "UpcomingScheduleBucket")
        @comments_count = parse_integer(data["comments_count"])
        @completed = parse_boolean(data["completed"])
        @completion_url = data["completion_url"]
        @content = data["content"]
        @id = parse_integer(data["id"])
        @parent = parse_type(data["parent"], "UpcomingAssignableParent")
        @repeating = parse_boolean(data["repeating"])
        @status = data["status"]
        @type = data["type"]
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @completion = parse_type(data["completion"], "UpcomingAssignableCompletion")
        @due_on = data["due_on"]
        @starts_on = data["starts_on"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "assignees" => @assignees,
          "bucket" => @bucket,
          "comments_count" => @comments_count,
          "completed" => @completed,
          "completion_url" => @completion_url,
          "content" => @content,
          "id" => @id,
          "parent" => @parent,
          "repeating" => @repeating,
          "status" => @status,
          "type" => @type,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "completion" => @completion,
          "due_on" => @due_on,
          "starts_on" => @starts_on,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingAssignableCompletion
    class UpcomingAssignableCompletion
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :creator

      # @return [Array<Symbol>]
      def self.required_fields
        %i[created_at creator].freeze
      end

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "UpcomingSchedulePerson")
      end

      def to_h
        {
          "created_at" => @created_at,
          "creator" => @creator,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingAssignableParent
    class UpcomingAssignableParent
      include TypeHelpers
      attr_accessor :id, :title

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id title].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @title = data["title"]
      end

      def to_h
        {
          "id" => @id,
          "title" => @title,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingScheduleBucket
    class UpcomingScheduleBucket
      include TypeHelpers
      attr_accessor :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[id name].freeze
      end

      def initialize(data = {})
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingScheduleEntry
    class UpcomingScheduleEntry
      include TypeHelpers
      # @!attribute [rw] ends_at
      #   @return [String] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] starts_at
      #   @return [String] YYYY-MM-DD for an all-day entry, else an RFC 3339 instant; kept verbatim
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      attr_accessor :all_day, :app_url, :bucket, :comments_count, :creator, :ends_at, :id, :parent, :participants, :recurring, :starts_at, :status, :summary, :type, :url, :visible_to_clients, :highlighted

      # @return [Array<Symbol>]
      def self.required_fields
        %i[all_day app_url bucket comments_count creator ends_at id parent participants recurring starts_at status summary type url visible_to_clients].freeze
      end

      def initialize(data = {})
        @all_day = parse_boolean(data["all_day"])
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "UpcomingScheduleBucket")
        @comments_count = parse_integer(data["comments_count"])
        @creator = parse_type(data["creator"], "UpcomingSchedulePerson")
        @ends_at = data["ends_at"]
        @id = parse_integer(data["id"])
        @parent = parse_type(data["parent"], "UpcomingAssignableParent")
        @participants = parse_array(data["participants"], "UpcomingSchedulePerson")
        @recurring = parse_boolean(data["recurring"])
        @starts_at = data["starts_at"]
        @status = data["status"]
        @summary = data["summary"]
        @type = data["type"]
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @highlighted = parse_boolean(data["highlighted"])
      end

      def to_h
        {
          "all_day" => @all_day,
          "app_url" => @app_url,
          "bucket" => @bucket,
          "comments_count" => @comments_count,
          "creator" => @creator,
          "ends_at" => @ends_at,
          "id" => @id,
          "parent" => @parent,
          "participants" => @participants,
          "recurring" => @recurring,
          "starts_at" => @starts_at,
          "status" => @status,
          "summary" => @summary,
          "type" => @type,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "highlighted" => @highlighted,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpcomingSchedulePerson
    class UpcomingSchedulePerson
      include TypeHelpers
      attr_accessor :avatar_url, :id, :name

      # @return [Array<Symbol>]
      def self.required_fields
        %i[avatar_url id name].freeze
      end

      def initialize(data = {})
        @avatar_url = data["avatar_url"]
        @id = parse_integer(data["id"])
        @name = data["name"]
      end

      def to_h
        {
          "avatar_url" => @avatar_url,
          "id" => @id,
          "name" => @name,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UpdateDoorPayload
    class UpdateDoorPayload
      include TypeHelpers
      attr_accessor :description, :service, :title, :url

      def initialize(data = {})
        @description = data["description"]
        @service = data["service"]
        @title = data["title"]
        @url = data["url"]
      end

      def to_h
        {
          "description" => @description,
          "service" => @service,
          "title" => @title,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Upload
    class Upload
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :description_attachments, :id, :inherits_status, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :boosts_count, :boosts_url, :byte_size, :color, :comments_count, :comments_url, :content_type, :description, :download_url, :filename, :height, :position, :subscription_url, :width

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator description_attachments id inherits_status parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @description_attachments = parse_array(data["description_attachments"], "RichTextAttachment")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @byte_size = parse_integer(data["byte_size"])
        @color = data["color"]
        @comments_count = parse_integer(data["comments_count"])
        @comments_url = data["comments_url"]
        @content_type = data["content_type"]
        @description = data["description"]
        @download_url = data["download_url"]
        @filename = data["filename"]
        @height = parse_integer(data["height"])
        @position = parse_integer(data["position"])
        @subscription_url = data["subscription_url"]
        @width = parse_integer(data["width"])
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "description_attachments" => @description_attachments,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "byte_size" => @byte_size,
          "color" => @color,
          "comments_count" => @comments_count,
          "comments_url" => @comments_url,
          "content_type" => @content_type,
          "description" => @description,
          "download_url" => @download_url,
          "filename" => @filename,
          "height" => @height,
          "position" => @position,
          "subscription_url" => @subscription_url,
          "width" => @width,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UploadVersion
    class UploadVersion
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :action, :created_at, :creator, :id, :recording_id, :boosts_count, :boosts_url, :details, :upload

      # @return [Array<Symbol>]
      def self.required_fields
        %i[action created_at creator id recording_id].freeze
      end

      def initialize(data = {})
        @action = data["action"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @recording_id = parse_integer(data["recording_id"])
        @boosts_count = parse_integer(data["boosts_count"])
        @boosts_url = data["boosts_url"]
        @details = parse_type(data["details"], "EventDetails")
        @upload = parse_type(data["upload"], "UploadVersionFile")
      end

      def to_h
        {
          "action" => @action,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "recording_id" => @recording_id,
          "boosts_count" => @boosts_count,
          "boosts_url" => @boosts_url,
          "details" => @details,
          "upload" => @upload,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # UploadVersionFile
    class UploadVersionFile
      include TypeHelpers
      attr_accessor :app_download_url, :current, :download_url, :filename, :byte_size, :content_type

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_download_url current download_url filename].freeze
      end

      def initialize(data = {})
        @app_download_url = data["app_download_url"]
        @current = parse_boolean(data["current"])
        @download_url = data["download_url"]
        @filename = data["filename"]
        @byte_size = parse_integer(data["byte_size"])
        @content_type = data["content_type"]
      end

      def to_h
        {
          "app_download_url" => @app_download_url,
          "current" => @current,
          "download_url" => @download_url,
          "filename" => @filename,
          "byte_size" => @byte_size,
          "content_type" => @content_type,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Vault
    class Vault
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :created_at, :creator, :id, :inherits_status, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url, :color, :documents_count, :documents_url, :parent, :position, :uploads_count, :uploads_url, :vaults_count, :vaults_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket created_at creator id inherits_status status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
        @color = data["color"]
        @documents_count = parse_integer(data["documents_count"])
        @documents_url = data["documents_url"]
        @parent = parse_type(data["parent"], "RecordingParent")
        @position = parse_integer(data["position"])
        @uploads_count = parse_integer(data["uploads_count"])
        @uploads_url = data["uploads_url"]
        @vaults_count = parse_integer(data["vaults_count"])
        @vaults_url = data["vaults_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "created_at" => @created_at,
          "creator" => @creator,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
          "color" => @color,
          "documents_count" => @documents_count,
          "documents_url" => @documents_url,
          "parent" => @parent,
          "position" => @position,
          "uploads_count" => @uploads_count,
          "uploads_url" => @uploads_url,
          "vaults_count" => @vaults_count,
          "vaults_url" => @vaults_url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Webhook
    class Webhook
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :created_at, :id, :payload_url, :updated_at, :url, :active, :recent_deliveries, :types

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url created_at id payload_url updated_at url].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @payload_url = data["payload_url"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @active = parse_boolean(data["active"])
        @recent_deliveries = parse_array(data["recent_deliveries"], "WebhookDelivery")
        @types = data["types"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "created_at" => @created_at,
          "id" => @id,
          "payload_url" => @payload_url,
          "updated_at" => @updated_at,
          "url" => @url,
          "active" => @active,
          "recent_deliveries" => @recent_deliveries,
          "types" => @types,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookCopy
    class WebhookCopy
      include TypeHelpers
      attr_accessor :app_url, :bucket, :id, :url

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "WebhookCopyBucket")
        @id = parse_integer(data["id"])
        @url = data["url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "id" => @id,
          "url" => @url,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookCopyBucket
    class WebhookCopyBucket
      include TypeHelpers
      attr_accessor :id

      def initialize(data = {})
        @id = parse_integer(data["id"])
      end

      def to_h
        {
          "id" => @id,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookDelivery
    class WebhookDelivery
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :created_at, :id, :request, :response

      def initialize(data = {})
        @created_at = parse_datetime(data["created_at"])
        @id = parse_integer(data["id"])
        @request = parse_type(data["request"], "WebhookDeliveryRequest")
        @response = parse_type(data["response"], "WebhookDeliveryResponse")
      end

      def to_h
        {
          "created_at" => @created_at,
          "id" => @id,
          "request" => @request,
          "response" => @response,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookDeliveryRequest
    class WebhookDeliveryRequest
      include TypeHelpers
      attr_accessor :body, :headers

      def initialize(data = {})
        @body = parse_type(data["body"], "WebhookEvent")
        @headers = parse_type(data["headers"], "WebhookHeadersMap")
      end

      def to_h
        {
          "body" => @body,
          "headers" => @headers,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookDeliveryResponse
    class WebhookDeliveryResponse
      include TypeHelpers
      attr_accessor :code, :headers, :message

      def initialize(data = {})
        @code = parse_integer(data["code"])
        @headers = parse_type(data["headers"], "WebhookHeadersMap")
        @message = data["message"]
      end

      def to_h
        {
          "code" => @code,
          "headers" => @headers,
          "message" => @message,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # WebhookEvent
    class WebhookEvent
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time, nil] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :copy, :created_at, :creator, :details, :id, :kind, :performed_by, :recording

      def initialize(data = {})
        @copy = parse_type(data["copy"], "WebhookCopy")
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @details = data["details"]
        @id = parse_integer(data["id"])
        @kind = data["kind"]
        @performed_by = parse_type(data["performed_by"], "Person")
        @recording = parse_type(data["recording"], "Recording")
      end

      def to_h
        {
          "copy" => @copy,
          "created_at" => @created_at,
          "creator" => @creator,
          "details" => @details,
          "id" => @id,
          "kind" => @kind,
          "performed_by" => @performed_by,
          "recording" => @recording,
        }.compact
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # Wormhole
    class Wormhole
      include TypeHelpers
      # @!attribute [rw] created_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      # @!attribute [rw] status
      #   @return [String] one of Basecamp::Types::RecordingStatus::ALL, or a value BC3 added since (open enum: kept as sent)
      # @!attribute [rw] updated_at
      #   @return [Time] instant (format: date-time, RFC 3339 on the wire)
      attr_accessor :app_url, :bucket, :color, :created_at, :creator, :destination_url, :id, :inherits_status, :linked, :parent, :status, :title, :type, :updated_at, :url, :visible_to_clients, :bookmark_url

      # @return [Array<Symbol>]
      def self.required_fields
        %i[app_url bucket color created_at creator destination_url id inherits_status linked parent status title type updated_at url visible_to_clients].freeze
      end

      def initialize(data = {})
        @app_url = data["app_url"]
        @bucket = parse_type(data["bucket"], "TodoBucket")
        @color = data["color"]
        @created_at = parse_datetime(data["created_at"])
        @creator = parse_type(data["creator"], "Person")
        @destination_url = data["destination_url"]
        @id = parse_integer(data["id"])
        @inherits_status = parse_boolean(data["inherits_status"])
        @linked = parse_boolean(data["linked"])
        @parent = parse_type(data["parent"], "RecordingParent")
        @status = data["status"]
        @title = data["title"]
        @type = data["type"]
        @updated_at = parse_datetime(data["updated_at"])
        @url = data["url"]
        @visible_to_clients = parse_boolean(data["visible_to_clients"])
        @bookmark_url = data["bookmark_url"]
      end

      def to_h
        {
          "app_url" => @app_url,
          "bucket" => @bucket,
          "color" => @color,
          "created_at" => @created_at,
          "creator" => @creator,
          "destination_url" => @destination_url,
          "id" => @id,
          "inherits_status" => @inherits_status,
          "linked" => @linked,
          "parent" => @parent,
          "status" => @status,
          "title" => @title,
          "type" => @type,
          "updated_at" => @updated_at,
          "url" => @url,
          "visible_to_clients" => @visible_to_clients,
          "bookmark_url" => @bookmark_url,
        }.reject { |k, v| v.nil? && !["color", "destination_url"].include?(k) }
      end

      def to_json(*args)
        to_h.to_json(*args)
      end
    end

    # CardStep
    # @deprecated renamed to Subtask, the same Kanban::Step record.
    CardStep = Subtask
  end
end

module Basecamp
  # Server-provided link values, one class per link kind (SPEC.md section 24).
  # Generated from the link kinds in openapi.json; see Basecamp::LinkValue.
  module Links
    # Bookmark link: its path ends with my/bookmarks/*.
    class BookmarkLink < Basecamp::LinkValue
      KIND = "Bookmark"
      PATH_SUFFIX = "my/bookmarks/*"
    end

    # BubbleUp link: its path ends with bubble_up.
    class BubbleUpLink < Basecamp::LinkValue
      KIND = "BubbleUp"
      PATH_SUFFIX = "bubble_up"
    end

    # Star link: its path ends with stars.
    class StarLink < Basecamp::LinkValue
      KIND = "Star"
      PATH_SUFFIX = "stars"
    end

    # Subscription link: its path ends with subscription.
    class SubscriptionLink < Basecamp::LinkValue
      KIND = "Subscription"
      PATH_SUFFIX = "subscription"
    end

    # SubtaskCompletion link: its path ends with subtasks/*/completion.
    class SubtaskCompletionLink < Basecamp::LinkValue
      KIND = "SubtaskCompletion"
      PATH_SUFFIX = "subtasks/*/completion"
    end

    # TodoCompletion link: its path ends with todos/*/completion.
    class TodoCompletionLink < Basecamp::LinkValue
      KIND = "TodoCompletion"
      PATH_SUFFIX = "todos/*/completion"
    end

    # Unread link: its path ends with my/unreads/*.
    class UnreadLink < Basecamp::LinkValue
      KIND = "Unread"
      PATH_SUFFIX = "my/unreads/*"
    end

    # Every link class, keyed by kind.
    BY_KIND = {
      "Bookmark" => BookmarkLink,
      "BubbleUp" => BubbleUpLink,
      "Star" => StarLink,
      "Subscription" => SubscriptionLink,
      "SubtaskCompletion" => SubtaskCompletionLink,
      "TodoCompletion" => TodoCompletionLink,
      "Unread" => UnreadLink,
    }.freeze
  end
end
