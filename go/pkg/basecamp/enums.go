package basecamp

// Open enums (SPEC.md §10 "Open Enums").
//
// Each type below is an alias of the generated string type, so a value from
// any surface (wrapper struct, generated struct, or a caller's literal) is the
// same type. They are open: a value the SDK does not list decodes without
// error, keeps its raw string, and re-encodes unchanged. Compare against the
// constants, use Valid() to ask whether a value is one this SDK knows, and
// always keep a default branch when switching on one.
//
// typed_values_test.go holds this file to the spec: every x-basecamp-open-enum
// schema in openapi.json must have an alias here, and every value must have a
// constant here equal to the generated one.

import "github.com/basecamp/basecamp-sdk/go/pkg/generated"

// AdmissionsPolicy is who may join a project (CreateProjectRequest.Admissions).
type AdmissionsPolicy = generated.AdmissionsPolicy

// AdmissionsPolicy values.
const (
	AdmissionsPolicyEmployee AdmissionsPolicy = generated.AdmissionsPolicyEmployee
	AdmissionsPolicyInvite   AdmissionsPolicy = generated.AdmissionsPolicyInvite
	AdmissionsPolicyTeam     AdmissionsPolicy = generated.AdmissionsPolicyTeam
)

// DevicePlatform is the push service a registered device's token belongs to
// (Device.Platform, CreateDeviceRequest.Platform).
type DevicePlatform = generated.DevicePlatform

// DevicePlatform values.
const (
	DevicePlatformAndroid DevicePlatform = generated.DevicePlatformAndroid
	DevicePlatformIos     DevicePlatform = generated.DevicePlatformIos
)

// EmbedStatus is the state of an embed's link preview.
type EmbedStatus = generated.EmbedStatus

// EmbedStatus values.
const (
	EmbedStatusActive   EmbedStatus = generated.EmbedStatusActive
	EmbedStatusNotFound EmbedStatus = generated.EmbedStatusNotFound
	EmbedStatusPending  EmbedStatus = generated.EmbedStatusPending
)

// FilingStatus is the state of a move or copy. A filing is pending or
// processing while the work runs, and ends completed or failed.
type FilingStatus = generated.FilingStatus

// FilingStatus values.
const (
	FilingStatusCompleted  FilingStatus = generated.FilingStatusCompleted
	FilingStatusFailed     FilingStatus = generated.FilingStatusFailed
	FilingStatusPending    FilingStatus = generated.FilingStatusPending
	FilingStatusProcessing FilingStatus = generated.FilingStatusProcessing
)

// The FilingStatus spellings v0.40.0 shipped, before every enum constant took
// its type's name as a prefix. legacy_enum_constants_test.go names each one.
const (
	// Deprecated: use FilingStatusCompleted.
	FilingCompleted = FilingStatusCompleted
	// Deprecated: use FilingStatusFailed.
	FilingFailed = FilingStatusFailed
	// Deprecated: use FilingStatusPending.
	FilingPending = FilingStatusPending
	// Deprecated: use FilingStatusProcessing.
	FilingProcessing = FilingStatusProcessing
)

// FirstWeekDay is the first day of the week on a person's profile.
type FirstWeekDay = generated.FirstWeekDay

// FirstWeekDay values.
const (
	FirstWeekDayFriday    FirstWeekDay = generated.FirstWeekDayFriday
	FirstWeekDayMonday    FirstWeekDay = generated.FirstWeekDayMonday
	FirstWeekDaySaturday  FirstWeekDay = generated.FirstWeekDaySaturday
	FirstWeekDaySunday    FirstWeekDay = generated.FirstWeekDaySunday
	FirstWeekDayThursday  FirstWeekDay = generated.FirstWeekDayThursday
	FirstWeekDayTuesday   FirstWeekDay = generated.FirstWeekDayTuesday
	FirstWeekDayWednesday FirstWeekDay = generated.FirstWeekDayWednesday
)

// GoogleDocumentType is the kind of Google document a GoogleDocument links to.
type GoogleDocumentType = generated.GoogleDocumentType

// GoogleDocumentType values.
const (
	GoogleDocumentTypeDoc   GoogleDocumentType = generated.GoogleDocumentTypeDoc
	GoogleDocumentTypeOther GoogleDocumentType = generated.GoogleDocumentTypeOther
	GoogleDocumentTypeSheet GoogleDocumentType = generated.GoogleDocumentTypeSheet
	GoogleDocumentTypeSlide GoogleDocumentType = generated.GoogleDocumentTypeSlide
)

// NotificationSettingsState is whether a person's notifications are on, and if
// not, why (NotificationSettings.State).
type NotificationSettingsState = generated.NotificationSettingsState

// NotificationSettingsState values.
const (
	NotificationSettingsStateOffByChoice   NotificationSettingsState = generated.NotificationSettingsStateOffByChoice
	NotificationSettingsStateOffBySchedule NotificationSettingsState = generated.NotificationSettingsStateOffBySchedule
	NotificationSettingsStateOffDeFacto    NotificationSettingsState = generated.NotificationSettingsStateOffDeFacto
	NotificationSettingsStateOn            NotificationSettingsState = generated.NotificationSettingsStateOn
	NotificationSettingsStateSnoozed       NotificationSettingsState = generated.NotificationSettingsStateSnoozed
)

// ProjectConstructionStatus is the state of a project being built from a template.
type ProjectConstructionStatus = generated.ProjectConstructionStatus

// ProjectConstructionStatus values.
const (
	ProjectConstructionStatusCompleted  ProjectConstructionStatus = generated.ProjectConstructionStatusCompleted
	ProjectConstructionStatusFailed     ProjectConstructionStatus = generated.ProjectConstructionStatusFailed
	ProjectConstructionStatusPending    ProjectConstructionStatus = generated.ProjectConstructionStatusPending
	ProjectConstructionStatusProcessing ProjectConstructionStatus = generated.ProjectConstructionStatusProcessing
)

// ProjectPurpose is what kind of project it is.
type ProjectPurpose = generated.ProjectPurpose

// ProjectPurpose values.
const (
	ProjectPurposeCompanyHq ProjectPurpose = generated.ProjectPurposeCompanyHq
	ProjectPurposeGuide     ProjectPurpose = generated.ProjectPurposeGuide
	ProjectPurposeTeam      ProjectPurpose = generated.ProjectPurposeTeam
	ProjectPurposeTopic     ProjectPurpose = generated.ProjectPurposeTopic
)

// ProjectStatus is a project's lifecycle status. ProjectListOptions.Status
// accepts only ProjectStatusActive, ProjectStatusArchived and
// ProjectStatusTrashed.
type ProjectStatus = generated.ProjectStatus

// ProjectStatus values.
const (
	ProjectStatusActive       ProjectStatus = generated.ProjectStatusActive
	ProjectStatusArchived     ProjectStatus = generated.ProjectStatusArchived
	ProjectStatusDeleted      ProjectStatus = generated.ProjectStatusDeleted
	ProjectStatusDrafted      ProjectStatus = generated.ProjectStatusDrafted
	ProjectStatusImporting    ProjectStatus = generated.ProjectStatusImporting
	ProjectStatusPlaygrounded ProjectStatus = generated.ProjectStatusPlaygrounded
	ProjectStatusTrashed      ProjectStatus = generated.ProjectStatusTrashed
)

// RecordingStatus is a recording's lifecycle status.
type RecordingStatus = generated.RecordingStatus

// RecordingStatus values.
const (
	RecordingStatusActive   RecordingStatus = generated.RecordingStatusActive
	RecordingStatusArchived RecordingStatus = generated.RecordingStatusArchived
	RecordingStatusCopying  RecordingStatus = generated.RecordingStatusCopying
	RecordingStatusDeleted  RecordingStatus = generated.RecordingStatusDeleted
	RecordingStatusDrafted  RecordingStatus = generated.RecordingStatusDrafted
	RecordingStatusTrashed  RecordingStatus = generated.RecordingStatusTrashed
)

// RecordingType is a recording's type as BC3 spells it, such as
// "Kanban::Card" or "Chat::Lines::Text". Recordings().List accepts only the
// types its endpoint documents.
type RecordingType = generated.RecordingType

// RecordingType values.
const (
	RecordingTypeAttachment                RecordingType = generated.RecordingTypeAttachment
	RecordingTypeAutolinkedImage           RecordingType = generated.RecordingTypeAutolinkedImage
	RecordingTypeChatLinesCode             RecordingType = generated.RecordingTypeChatLinesCode
	RecordingTypeChatLinesIntegration      RecordingType = generated.RecordingTypeChatLinesIntegration
	RecordingTypeChatLinesMembershipChange RecordingType = generated.RecordingTypeChatLinesMembershipChange
	RecordingTypeChatLinesPlay             RecordingType = generated.RecordingTypeChatLinesPlay
	RecordingTypeChatLinesReimaging        RecordingType = generated.RecordingTypeChatLinesReimaging
	RecordingTypeChatLinesRenaming         RecordingType = generated.RecordingTypeChatLinesRenaming
	RecordingTypeChatLinesRichText         RecordingType = generated.RecordingTypeChatLinesRichText
	RecordingTypeChatLinesText             RecordingType = generated.RecordingTypeChatLinesText
	RecordingTypeChatLinesUpload           RecordingType = generated.RecordingTypeChatLinesUpload
	RecordingTypeChatTranscript            RecordingType = generated.RecordingTypeChatTranscript
	RecordingTypeClientApproval            RecordingType = generated.RecordingTypeClientApproval
	RecordingTypeClientApprovalResponse    RecordingType = generated.RecordingTypeClientApprovalResponse
	RecordingTypeClientBoard               RecordingType = generated.RecordingTypeClientBoard
	RecordingTypeClientCorrespondence      RecordingType = generated.RecordingTypeClientCorrespondence
	RecordingTypeClientForward             RecordingType = generated.RecordingTypeClientForward
	RecordingTypeClientIntroduction        RecordingType = generated.RecordingTypeClientIntroduction
	RecordingTypeClientReply               RecordingType = generated.RecordingTypeClientReply
	RecordingTypeCloudFile                 RecordingType = generated.RecordingTypeCloudFile
	RecordingTypeComment                   RecordingType = generated.RecordingTypeComment
	RecordingTypeDock                      RecordingType = generated.RecordingTypeDock
	RecordingTypeDocument                  RecordingType = generated.RecordingTypeDocument
	RecordingTypeDoor                      RecordingType = generated.RecordingTypeDoor
	RecordingTypeEmbed                     RecordingType = generated.RecordingTypeEmbed
	RecordingTypeGallery                   RecordingType = generated.RecordingTypeGallery
	RecordingTypeGauge                     RecordingType = generated.RecordingTypeGauge
	RecordingTypeGaugeNeedle               RecordingType = generated.RecordingTypeGaugeNeedle
	RecordingTypeGoogleDocument            RecordingType = generated.RecordingTypeGoogleDocument
	RecordingTypeHillDot                   RecordingType = generated.RecordingTypeHillDot
	RecordingTypeHillVersion               RecordingType = generated.RecordingTypeHillVersion
	RecordingTypeInbox                     RecordingType = generated.RecordingTypeInbox
	RecordingTypeInboxForward              RecordingType = generated.RecordingTypeInboxForward
	RecordingTypeInboxReply                RecordingType = generated.RecordingTypeInboxReply
	RecordingTypeJournal                   RecordingType = generated.RecordingTypeJournal
	RecordingTypeJournalEntry              RecordingType = generated.RecordingTypeJournalEntry
	RecordingTypeKanbanBoard               RecordingType = generated.RecordingTypeKanbanBoard
	RecordingTypeKanbanBoardset            RecordingType = generated.RecordingTypeKanbanBoardset
	RecordingTypeKanbanCard                RecordingType = generated.RecordingTypeKanbanCard
	RecordingTypeKanbanColumn              RecordingType = generated.RecordingTypeKanbanColumn
	RecordingTypeKanbanDoneColumn          RecordingType = generated.RecordingTypeKanbanDoneColumn
	RecordingTypeKanbanNotNowColumn        RecordingType = generated.RecordingTypeKanbanNotNowColumn
	RecordingTypeKanbanOnHold              RecordingType = generated.RecordingTypeKanbanOnHold
	RecordingTypeKanbanStep                RecordingType = generated.RecordingTypeKanbanStep
	RecordingTypeKanbanTriage              RecordingType = generated.RecordingTypeKanbanTriage
	RecordingTypeKanbanWormhole            RecordingType = generated.RecordingTypeKanbanWormhole
	RecordingTypeMessage                   RecordingType = generated.RecordingTypeMessage
	RecordingTypeMessageBoard              RecordingType = generated.RecordingTypeMessageBoard
	RecordingTypeNotebookNote              RecordingType = generated.RecordingTypeNotebookNote
	RecordingTypePrintout                  RecordingType = generated.RecordingTypePrintout
	RecordingTypeQuestion                  RecordingType = generated.RecordingTypeQuestion
	RecordingTypeQuestionAnswer            RecordingType = generated.RecordingTypeQuestionAnswer
	RecordingTypeQuestionnaire             RecordingType = generated.RecordingTypeQuestionnaire
	RecordingTypeRelay                     RecordingType = generated.RecordingTypeRelay
	RecordingTypeSchedule                  RecordingType = generated.RecordingTypeSchedule
	RecordingTypeScheduleEntry             RecordingType = generated.RecordingTypeScheduleEntry
	RecordingTypeScheduleEntryOccurrence   RecordingType = generated.RecordingTypeScheduleEntryOccurrence
	RecordingTypeTimeline                  RecordingType = generated.RecordingTypeTimeline
	RecordingTypeTimesheet                 RecordingType = generated.RecordingTypeTimesheet
	RecordingTypeTimesheetEntry            RecordingType = generated.RecordingTypeTimesheetEntry
	RecordingTypeTodo                      RecordingType = generated.RecordingTypeTodo
	RecordingTypeTodolist                  RecordingType = generated.RecordingTypeTodolist
	RecordingTypeTodoset                   RecordingType = generated.RecordingTypeTodoset
	RecordingTypeUpload                    RecordingType = generated.RecordingTypeUpload
	RecordingTypeVault                     RecordingType = generated.RecordingTypeVault
)

// RecurrenceFrequency is how often a recurring schedule entry or repeating
// to-do repeats (ScheduleEntryRecurrence.Frequency,
// RecurrenceSchedule.Frequency, TodoRepetitionPattern.Frequency).
type RecurrenceFrequency = generated.RecurrenceFrequency

// RecurrenceFrequency values.
const (
	RecurrenceFrequencyCustomMonth     RecurrenceFrequency = generated.RecurrenceFrequencyCustomMonth
	RecurrenceFrequencyCustomWeek      RecurrenceFrequency = generated.RecurrenceFrequencyCustomWeek
	RecurrenceFrequencyEveryDay        RecurrenceFrequency = generated.RecurrenceFrequencyEveryDay
	RecurrenceFrequencyEveryDayOfMonth RecurrenceFrequency = generated.RecurrenceFrequencyEveryDayOfMonth
	RecurrenceFrequencyEveryMonth      RecurrenceFrequency = generated.RecurrenceFrequencyEveryMonth
	RecurrenceFrequencyEveryOtherWeek  RecurrenceFrequency = generated.RecurrenceFrequencyEveryOtherWeek
	RecurrenceFrequencyEveryWeek       RecurrenceFrequency = generated.RecurrenceFrequencyEveryWeek
	RecurrenceFrequencyEveryWeekday    RecurrenceFrequency = generated.RecurrenceFrequencyEveryWeekday
	RecurrenceFrequencyEveryYear       RecurrenceFrequency = generated.RecurrenceFrequencyEveryYear
)

// TemplateAnchorKind is what a template's dates count from.
type TemplateAnchorKind = generated.TemplateAnchorKind

// TemplateAnchorKind values.
const (
	TemplateAnchorKindDeadline TemplateAnchorKind = generated.TemplateAnchorKindDeadline
	TemplateAnchorKindMoving   TemplateAnchorKind = generated.TemplateAnchorKindMoving
	TemplateAnchorKindStart    TemplateAnchorKind = generated.TemplateAnchorKindStart
)
