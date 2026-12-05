// swift-tools-version: 6.0
import PackageDescription

// @generated basecamp-targets begin — written by `make swift-generate`; do not edit
// Each library target: its sources under swift/Sources/Basecamp, and the targets it
// depends on. See swift/Sources/BasecampGenerator/TargetPlan.swift.
let basecampTargets: [(name: String, sources: [String], dependencies: [String])] = [
    (
        "BasecampCore",
        [
            "AccountClient.swift", "AuthStrategy.swift", "BasecampClient.swift", "BasecampConfig.swift",
            "BasecampError.swift", "BasecampFake.swift", "BasecampHooks.swift", "CachePolicy.swift",
            "Download.swift", "FlexibleInt.swift", "Generated/Links.swift", "Generated/Metadata.swift",
            "Generated/Models/AdmissionsPolicy.swift", "Generated/Models/Card.swift",
            "Generated/Models/CardColumn.swift", "Generated/Models/CardColumnOnHold.swift",
            "Generated/Models/CardStep.swift", "Generated/Models/CardTable.swift",
            "Generated/Models/ClientCompany.swift", "Generated/Models/ClientSide.swift",
            "Generated/Models/DockItem.swift", "Generated/Models/DoorService.swift",
            "Generated/Models/EventDetails.swift", "Generated/Models/FilingStatus.swift",
            "Generated/Models/GetPersonProgressResponseContent.swift", "Generated/Models/MessageType.swift",
            "Generated/Models/Person.swift", "Generated/Models/PersonCompany.swift",
            "Generated/Models/Project.swift", "Generated/Models/ProjectLogo.swift",
            "Generated/Models/ProjectPurpose.swift", "Generated/Models/ProjectStatus.swift",
            "Generated/Models/ProjectWallpaper.swift", "Generated/Models/Recording.swift",
            "Generated/Models/RecordingBucket.swift", "Generated/Models/RecordingCategory.swift",
            "Generated/Models/RecordingCompletion.swift", "Generated/Models/RecordingParent.swift",
            "Generated/Models/RecordingStatus.swift", "Generated/Models/RecordingType.swift",
            "Generated/Models/RichTextAttachment.swift", "Generated/Models/Subtask.swift",
            "Generated/Models/TemplateLibraryConfirmationPerson.swift",
            "Generated/Models/TimelineAttachment.swift", "Generated/Models/TimelineEvent.swift",
            "Generated/Models/TimelineEventData.swift", "Generated/Models/Todo.swift",
            "Generated/Models/TodoBucket.swift", "Generated/Models/TodoParent.swift",
            "Generated/Models/Todolist.swift", "Generated/Models/Wormhole.swift",
            "Generated/QueryString.swift", "HTTP/ETagCache.swift", "HTTP/HTTPClient.swift",
            "HTTP/PreparedRequest.swift", "HTTP/RequestExecutor.swift", "HTTP/Transport.swift",
            "JSONValue.swift", "Pagination.swift", "PersonList.swift", "RequestOptions.swift",
            "ServerLinks.swift", "Services/BaseService.swift", "TokenProvider.swift", "WireDates.swift",
        ],
        []
    ),
    (
        "BasecampAccount",
        [
            "Generated/Accessors/AccountClient+Account.swift", "Generated/Models/Account.swift",
            "Generated/Models/AccountLimits.swift", "Generated/Models/AccountLogo.swift",
            "Generated/Models/AccountSettings.swift", "Generated/Models/AccountSubscription.swift",
            "Generated/Models/UpdateAccountNameRequest.swift", "Generated/Services/AccountService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampAttachments",
        [
            "AttachmentsServiceExtensions.swift", "Generated/Accessors/AccountClient+Attachments.swift",
            "Generated/Models/CreateAttachmentResponseContent.swift",
            "Generated/Models/CreateDirectUploadRequest.swift",
            "Generated/Models/CreateDirectUploadResponseContent.swift",
            "Generated/Models/DirectUploadBlob.swift", "Generated/Models/DirectUploadHeaders.swift",
            "Generated/Models/DirectUploadTarget.swift", "Generated/Services/AttachmentsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampBookmarks",
        [
            "Generated/Accessors/AccountClient+Bookmarks.swift", "Generated/Models/Bookmark.swift",
            "Generated/Models/BookmarkStatus.swift", "Generated/Services/BookmarksService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampBoosts",
        [
            "Generated/Accessors/AccountClient+Boosts.swift", "Generated/Models/Boost.swift",
            "Generated/Models/CreateEventBoostRequest.swift",
            "Generated/Models/CreateRecordingBoostRequest.swift",
            "Generated/Models/UpdateBoostRequest.swift", "Generated/Services/BoostsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampBubbleUps",
        [
            "Generated/Accessors/AccountClient+BubbleUps.swift",
            "Generated/Models/CreateBubbleUpRequest.swift", "Generated/Services/BubbleUpsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCalendars",
        [
            "Generated/Accessors/AccountClient+Calendars.swift", "Generated/Models/BasecampCalendar.swift",
            "Generated/Models/CalendarAttributes.swift", "Generated/Models/UpdateCalendarRequest.swift",
            "Generated/Services/CalendarsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCampfires",
        [
            "Generated/Accessors/AccountClient+Campfires.swift", "Generated/Models/Campfire.swift",
            "Generated/Models/CampfireLine.swift", "Generated/Models/CampfireLineAttachment.swift",
            "Generated/Models/Chatbot.swift", "Generated/Models/CreateCampfireLineRequest.swift",
            "Generated/Models/CreateChatbotRequest.swift",
            "Generated/Models/UpdateCampfireLineRequest.swift",
            "Generated/Models/UpdateChatbotRequest.swift", "Generated/Services/CampfiresService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCardColumns",
        [
            "Generated/Accessors/AccountClient+CardColumns.swift",
            "Generated/Models/CreateCardColumnRequest.swift", "Generated/Models/MoveCardColumnRequest.swift",
            "Generated/Models/SetCardColumnColorRequest.swift",
            "Generated/Models/UpdateCardColumnRequest.swift", "Generated/Services/CardColumnsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCardSteps",
        [
            "Generated/Accessors/AccountClient+CardSteps.swift",
            "Generated/Models/CreateCardStepRequest.swift",
            "Generated/Models/RepositionCardStepRequest.swift",
            "Generated/Models/SetCardStepCompletionRequest.swift",
            "Generated/Models/UpdateCardStepRequest.swift", "Generated/Services/CardStepsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCardTables",
        [
            "Generated/Accessors/AccountClient+CardTables.swift",
            "Generated/Services/CardTablesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCards",
        [
            "CardsServiceExtensions.swift", "Generated/Accessors/AccountClient+Cards.swift",
            "Generated/Models/CreateCardRequest.swift", "Generated/Models/MoveCardRequest.swift",
            "Generated/Models/UpdateCardRequest.swift", "Generated/Services/CardsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCheckins",
        [
            "Generated/Accessors/AccountClient+Checkins.swift", "Generated/Models/Answer.swift",
            "Generated/Models/CreateQuestionRequest.swift",
            "Generated/Models/PauseQuestionResponseContent.swift", "Generated/Models/Question.swift",
            "Generated/Models/QuestionAnswerPayload.swift",
            "Generated/Models/QuestionAnswerUpdatePayload.swift", "Generated/Models/QuestionReminder.swift",
            "Generated/Models/QuestionSchedule.swift", "Generated/Models/QuestionScheduleInput.swift",
            "Generated/Models/Questionnaire.swift", "Generated/Models/ResumeQuestionResponseContent.swift",
            "Generated/Models/UpdateQuestionNotificationSettingsRequest.swift",
            "Generated/Models/UpdateQuestionNotificationSettingsResponseContent.swift",
            "Generated/Models/UpdateQuestionRequest.swift", "Generated/Services/CheckinsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampClientApprovals",
        [
            "Generated/Accessors/AccountClient+ClientApprovals.swift",
            "Generated/Models/ClientApproval.swift", "Generated/Models/ClientApprovalResponse.swift",
            "Generated/Services/ClientApprovalsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampClientCorrespondences",
        [
            "Generated/Accessors/AccountClient+ClientCorrespondences.swift",
            "Generated/Models/ClientCorrespondence.swift",
            "Generated/Services/ClientCorrespondencesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampClientReplies",
        [
            "Generated/Accessors/AccountClient+ClientReplies.swift", "Generated/Models/ClientReply.swift",
            "Generated/Services/ClientRepliesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampClientVisibility",
        [
            "Generated/Accessors/AccountClient+ClientVisibility.swift",
            "Generated/Models/SetClientVisibilityRequest.swift",
            "Generated/Services/ClientVisibilityService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampCloudFiles",
        [
            "Generated/Accessors/AccountClient+CloudFiles.swift", "Generated/Models/CloudFile.swift",
            "Generated/Models/CloudFileService.swift", "Generated/Models/CreateCloudFileRequest.swift",
            "Generated/Models/UpdateCloudFileRequest.swift", "Generated/Services/CloudFilesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampComments",
        [
            "Generated/Accessors/AccountClient+Comments.swift", "Generated/Models/Comment.swift",
            "Generated/Models/CreateCommentRequest.swift", "Generated/Models/UpdateCommentRequest.swift",
            "Generated/Services/CommentsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampDocuments",
        [
            "DocumentsServiceExtensions.swift", "Generated/Accessors/AccountClient+Documents.swift",
            "Generated/Models/CreateDocumentRequest.swift", "Generated/Models/Document.swift",
            "Generated/Models/ReplaceDocumentRequest.swift", "Generated/Services/DocumentsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampDoors",
        [
            "Generated/Accessors/AccountClient+Doors.swift", "Generated/Models/CreateDoorPayload.swift",
            "Generated/Models/CreateDoorRequest.swift", "Generated/Models/Door.swift",
            "Generated/Models/UpdateDoorPayload.swift", "Generated/Models/UpdateDoorRequest.swift",
            "Generated/Services/DoorsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampDrafts",
        [
            "Generated/Accessors/AccountClient+Drafts.swift", "Generated/Models/Draft.swift",
            "Generated/Models/DraftBucket.swift", "Generated/Models/DraftParent.swift",
            "Generated/Services/DraftsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampEmbeds",
        [
            "Generated/Accessors/AccountClient+Embeds.swift", "Generated/Models/CreateEmbedRequest.swift",
            "Generated/Models/Embed.swift", "Generated/Models/EmbedStatus.swift",
            "Generated/Services/EmbedsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampEventFeed",
        [
            "Generated/Accessors/AccountClient+EventFeed.swift",
            "Generated/Models/CreateStreamTicketResponseContent.swift", "Generated/Models/FeedEvent.swift",
            "Generated/Models/InboxItem.swift", "Generated/Models/PollEventsResponseContent.swift",
            "Generated/Models/PollInboxResponseContent.swift", "Generated/Services/EventFeedService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampEvents",
        [
            "Generated/Accessors/AccountClient+Events.swift", "Generated/Models/Event.swift",
            "Generated/Services/EventsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampEverything",
        [
            "Generated/Accessors/AccountClient+Everything.swift", "Generated/Models/BucketCardsGroup.swift",
            "Generated/Models/BucketTodosGroup.swift", "Generated/Models/EverythingFile.swift",
            "Generated/Services/EverythingService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampFolders",
        [
            "Generated/Accessors/AccountClient+Folders.swift", "Generated/Models/CreateFolderRequest.swift",
            "Generated/Models/Folder.swift", "Generated/Models/FolderWithProjects.swift",
            "Generated/Models/UpdateFolderRequest.swift", "Generated/Services/FoldersService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampForwards",
        [
            "Generated/Accessors/AccountClient+Forwards.swift", "Generated/Models/Forward.swift",
            "Generated/Models/ForwardReply.swift", "Generated/Models/Inbox.swift",
            "Generated/Services/ForwardsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampGauges",
        [
            "Generated/Accessors/AccountClient+Gauges.swift",
            "Generated/Models/CreateGaugeNeedleRequest.swift", "Generated/Models/Gauge.swift",
            "Generated/Models/GaugeNeedle.swift", "Generated/Models/GaugeNeedlePayload.swift",
            "Generated/Models/GaugeNeedleUpdatePayload.swift", "Generated/Models/GaugeTogglePayload.swift",
            "Generated/Models/ToggleGaugeRequest.swift", "Generated/Models/UpdateGaugeNeedleRequest.swift",
            "Generated/Services/GaugesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampGoogleDocuments",
        [
            "Generated/Accessors/AccountClient+GoogleDocuments.swift",
            "Generated/Models/CreateGoogleDocumentRequest.swift", "Generated/Models/GoogleDocument.swift",
            "Generated/Models/GoogleDocumentType.swift",
            "Generated/Models/UpdateGoogleDocumentRequest.swift",
            "Generated/Services/GoogleDocumentsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampHillCharts",
        [
            "Generated/Accessors/AccountClient+HillCharts.swift",
            "Generated/Models/CreateHillChartVersionRequest.swift", "Generated/Models/HillChart.swift",
            "Generated/Models/HillChartDot.swift", "Generated/Models/HillChartDotPosition.swift",
            "Generated/Models/HillChartVersion.swift", "Generated/Models/HillChartVersionDot.swift",
            "Generated/Models/UpdateHillChartSettingsRequest.swift",
            "Generated/Services/HillChartsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMyAssignments",
        [
            "Generated/Accessors/AccountClient+MyAssignments.swift",
            "Generated/Models/GetMyAssignmentsResponseContent.swift", "Generated/Models/MyAssignment.swift",
            "Generated/Models/MyAssignmentAssignee.swift", "Generated/Models/MyAssignmentBucket.swift",
            "Generated/Models/MyAssignmentParent.swift",
            "Generated/Models/PrioritizeAssignmentRequest.swift",
            "Generated/Models/ReorderUpNextRequest.swift", "Generated/Services/MyAssignmentsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampPings",
        [
            "Generated/Accessors/AccountClient+Pings.swift", "Generated/Models/CreatePingRequest.swift",
            "Generated/Models/Ping.swift", "Generated/Models/PingAutocompletable.swift",
            "Generated/Models/PingAutocompletableMentionable.swift",
            "Generated/Models/PingAutocompletableOutOfOffice.swift", "Generated/Models/PingLinks.swift",
            "Generated/Services/PingsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampInternal",
        [
            "Generated/Accessors/AccountClient+Internal.swift",
            "Generated/Models/GetNavigationAssignmentsResponseContent.swift",
            "Generated/Models/GetNavigationPingsResponseContent.swift",
            "Generated/Models/NavigationPingRecent.swift", "Generated/Models/NavigationPingUnread.swift",
            "Generated/Services/InternalService.swift",
        ],
        [
            "BasecampCore", "BasecampMyAssignments", "BasecampPings",
        ]
    ),
    (
        "BasecampLineup",
        [
            "Generated/Accessors/AccountClient+Lineup.swift",
            "Generated/Models/CreateLineupMarkerRequest.swift", "Generated/Models/LineupMarker.swift",
            "Generated/Models/UpdateLineupMarkerRequest.swift", "Generated/Services/LineupService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMessageBoards",
        [
            "Generated/Accessors/AccountClient+MessageBoards.swift", "Generated/Models/MessageBoard.swift",
            "Generated/Services/MessageBoardsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMessageTypes",
        [
            "Generated/Accessors/AccountClient+MessageTypes.swift",
            "Generated/Models/CreateMessageTypeRequest.swift",
            "Generated/Models/UpdateMessageTypeRequest.swift",
            "Generated/Services/MessageTypesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMessages",
        [
            "Generated/Accessors/AccountClient+Messages.swift",
            "Generated/Models/CreateMessageRequest.swift", "Generated/Models/Message.swift",
            "Generated/Models/UpdateMessageRequest.swift", "Generated/Services/MessagesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMyNotes",
        [
            "Generated/Accessors/AccountClient+MyNotes.swift", "Generated/Models/MyNote.swift",
            "Generated/Models/MyNoteAttributes.swift", "Generated/Models/UpdateMyNoteRequest.swift",
            "Generated/Services/MyNotesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMyNotifications",
        [
            "Generated/Accessors/AccountClient+MyNotifications.swift",
            "Generated/Models/BasecampNotification.swift",
            "Generated/Models/GetMyNotificationsResponseContent.swift",
            "Generated/Models/MarkAsReadRequest.swift", "Generated/Models/PreviewableAttachment.swift",
            "Generated/Services/MyNotificationsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampPeople",
        [
            "Generated/Accessors/AccountClient+People.swift", "Generated/Models/CreateClientRequest.swift",
            "Generated/Models/CreatePersonRequest.swift", "Generated/Models/EnableOutOfOfficeRequest.swift",
            "Generated/Models/FirstWeekDay.swift", "Generated/Models/OutOfOffice.swift",
            "Generated/Models/OutOfOfficePayload.swift", "Generated/Models/OutOfOfficePerson.swift",
            "Generated/Models/Preferences.swift", "Generated/Models/PreferencesPayload.swift",
            "Generated/Models/ProjectAccessResult.swift", "Generated/Models/ProjectClientEnablement.swift",
            "Generated/Models/UpdateMyPreferencesRequest.swift",
            "Generated/Models/UpdateMyProfileRequest.swift",
            "Generated/Models/UpdateProjectAccessRequest.swift",
            "Generated/Models/UpdateProjectClientAccessRequest.swift",
            "Generated/Services/PeopleService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampProjects",
        [
            "Generated/Accessors/AccountClient+Projects.swift",
            "Generated/Models/CreateProjectRequest.swift", "Generated/Models/GetHomeResponseContent.swift",
            "Generated/Models/ProjectDirectoryEntry.swift", "Generated/Models/ScheduleAttributes.swift",
            "Generated/Models/UpdateProjectRequest.swift", "Generated/Services/ProjectsService.swift",
        ],
        [
            "BasecampCore", "BasecampFolders",
        ]
    ),
    (
        "BasecampRecordings",
        [
            "Generated/Accessors/AccountClient+Recordings.swift",
            "Generated/Models/CopyRecordingRequest.swift", "Generated/Models/Filing.swift",
            "Generated/Models/FilingDestinationRecording.swift",
            "Generated/Models/MoveRecordingRequest.swift",
            "Generated/Models/MoveRecordingToVaultRequest.swift",
            "Generated/Services/RecordingsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampReports",
        [
            "Generated/Accessors/AccountClient+Reports.swift",
            "Generated/Models/GetAssignedTodosResponseContent.swift",
            "Generated/Models/GetMyUpcomingScheduleResponseContent.swift",
            "Generated/Models/GetOverdueTodosResponseContent.swift",
            "Generated/Models/GetUpcomingScheduleResponseContent.swift",
            "Generated/Models/UpcomingAssignable.swift",
            "Generated/Models/UpcomingAssignableCompletion.swift",
            "Generated/Models/UpcomingAssignableParent.swift",
            "Generated/Models/UpcomingScheduleBucket.swift", "Generated/Models/UpcomingScheduleEntry.swift",
            "Generated/Models/UpcomingSchedulePerson.swift", "Generated/Services/ReportsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampSchedules",
        [
            "Generated/Accessors/AccountClient+Schedules.swift",
            "Generated/Models/CreateScheduleEntryRequest.swift",
            "Generated/Models/ReplaceScheduleEntryRequest.swift", "Generated/Models/Schedule.swift",
            "Generated/Models/ScheduleEntry.swift", "Generated/Models/UpdateScheduleSettingsRequest.swift",
            "Generated/Services/SchedulesService.swift", "SchedulesServiceExtensions.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampSearch",
        [
            "Generated/Accessors/AccountClient+Search.swift", "Generated/Models/SearchMetadata.swift",
            "Generated/Models/SearchResult.swift", "Generated/Models/SearchResultAttachment.swift",
            "Generated/Models/SearchType.swift", "Generated/Services/SearchService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampSubscriptions",
        [
            "Generated/Accessors/AccountClient+Subscriptions.swift", "Generated/Models/Subscription.swift",
            "Generated/Models/UpdateSubscriptionRequest.swift",
            "Generated/Services/SubscriptionsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampSubtasks",
        [
            "Generated/Accessors/AccountClient+Subtasks.swift",
            "Generated/Models/CreateSubtaskRequest.swift", "Generated/Models/RepositionSubtaskRequest.swift",
            "Generated/Models/UpdateSubtaskRequest.swift", "Generated/Services/SubtasksService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTemplates",
        [
            "Generated/Accessors/AccountClient+Templates.swift",
            "Generated/Models/CreateProjectFromTemplateRequest.swift",
            "Generated/Models/CreateTemplateLibraryCardTableRequest.swift",
            "Generated/Models/CreateTemplateLibraryCopyRequest.swift",
            "Generated/Models/CreateTemplateLibraryTodolistRequest.swift",
            "Generated/Models/CreateTemplateRequest.swift",
            "Generated/Models/CreateTemplatificationRequest.swift",
            "Generated/Models/ProjectConstruction.swift",
            "Generated/Models/ProjectConstructionAttributes.swift",
            "Generated/Models/ProjectConstructionStatus.swift", "Generated/Models/Template.swift",
            "Generated/Models/TemplateLibraryCardTables.swift", "Generated/Models/TemplateLibraryCopy.swift",
            "Generated/Models/TemplateLibraryTodolists.swift", "Generated/Models/Templatification.swift",
            "Generated/Models/UpdateTemplateRequest.swift", "Generated/Services/TemplatesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTimeline",
        [
            "Generated/Accessors/AccountClient+Timeline.swift", "Generated/Services/TimelineService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTimesheets",
        [
            "Generated/Accessors/AccountClient+Timesheets.swift",
            "Generated/Models/CreateTimesheetEntryRequest.swift", "Generated/Models/TimesheetEntry.swift",
            "Generated/Models/UpdateTimesheetEntryRequest.swift",
            "Generated/Services/TimesheetsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTodolistGroups",
        [
            "Generated/Accessors/AccountClient+TodolistGroups.swift",
            "Generated/Models/CreateTodolistGroupRequest.swift",
            "Generated/Models/RepositionTodolistGroupRequest.swift",
            "Generated/Services/TodolistGroupsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTodolists",
        [
            "Generated/Accessors/AccountClient+Todolists.swift",
            "Generated/Models/CreateTodolistRequest.swift",
            "Generated/Models/RepositionTodolistRequest.swift",
            "Generated/Models/UpdateTodolistOrGroupRequest.swift",
            "Generated/Services/TodolistsService.swift", "TodolistsServiceExtensions.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTodos",
        [
            "Generated/Accessors/AccountClient+Todos.swift", "Generated/Models/CreateTodoRequest.swift",
            "Generated/Models/CreateTodosetTodoRequest.swift", "Generated/Models/ReplaceTodoRequest.swift",
            "Generated/Models/RepositionTodoRequest.swift", "Generated/Services/TodosService.swift",
            "TodosServiceExtensions.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTodosets",
        [
            "Generated/Accessors/AccountClient+Todosets.swift", "Generated/Models/Todoset.swift",
            "Generated/Models/TodosetTodolist.swift", "Generated/Services/TodosetsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampTools",
        [
            "Generated/Accessors/AccountClient+Tools.swift", "Generated/Models/CreateToolRequest.swift",
            "Generated/Models/RepositionToolRequest.swift", "Generated/Models/Tool.swift",
            "Generated/Models/UpdateToolRequest.swift", "Generated/Services/ToolsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampUploads",
        [
            "Generated/Accessors/AccountClient+Uploads.swift", "Generated/Models/CreateUploadRequest.swift",
            "Generated/Models/CreateUploadVersionRequest.swift",
            "Generated/Models/UpdateUploadRequest.swift", "Generated/Models/Upload.swift",
            "Generated/Models/UploadVersion.swift", "Generated/Models/UploadVersionFile.swift",
            "Generated/Services/UploadsService.swift", "UploadsServiceExtensions.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampVaults",
        [
            "Generated/Accessors/AccountClient+Vaults.swift", "Generated/Models/CreateVaultRequest.swift",
            "Generated/Models/UpdateVaultRequest.swift", "Generated/Models/Vault.swift",
            "Generated/Services/VaultsService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampWebhooks",
        [
            "Generated/Accessors/AccountClient+Webhooks.swift",
            "Generated/Models/CreateWebhookRequest.swift", "Generated/Models/UpdateWebhookRequest.swift",
            "Generated/Models/Webhook.swift", "Generated/Models/WebhookCopy.swift",
            "Generated/Models/WebhookCopyBucket.swift", "Generated/Models/WebhookDelivery.swift",
            "Generated/Models/WebhookDeliveryRequest.swift",
            "Generated/Models/WebhookDeliveryResponse.swift", "Generated/Models/WebhookEvent.swift",
            "Generated/Models/WebhookHeadersMap.swift", "Generated/Services/WebhooksService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampWormholes",
        [
            "Generated/Accessors/AccountClient+Wormholes.swift",
            "Generated/Models/CreateWormholeRequest.swift", "Generated/Models/UpdateWormholeRequest.swift",
            "Generated/Services/WormholesService.swift",
        ],
        [
            "BasecampCore",
        ]
    ),
    (
        "BasecampMentions",
        [
            "CommentsServiceExtensions.swift", "Mentions.swift", "RubyMarshal.swift",
        ],
        [
            "BasecampCore", "BasecampComments", "BasecampPeople",
        ]
    ),
    (
        "BasecampRecordingSummaries",
        [
            "CampfireIndex.swift", "RecordingsServiceExtensions.swift",
        ],
        [
            "BasecampCore", "BasecampCampfires", "BasecampCardColumns", "BasecampCardSteps",
            "BasecampCardTables", "BasecampCards", "BasecampCheckins", "BasecampClientApprovals",
            "BasecampClientCorrespondences", "BasecampCloudFiles", "BasecampComments", "BasecampDocuments",
            "BasecampForwards", "BasecampGoogleDocuments", "BasecampMentions", "BasecampMessageBoards",
            "BasecampMessages", "BasecampPings", "BasecampProjects", "BasecampRecordings",
            "BasecampSchedules", "BasecampTodolists", "BasecampTodos", "BasecampTodosets", "BasecampUploads",
            "BasecampVaults",
        ]
    ),
    (
        "Basecamp",
        [
            "Generated/Exports.swift", "Umbrella.swift",
        ],
        [
            "BasecampCore", "BasecampAccount", "BasecampAttachments", "BasecampBookmarks", "BasecampBoosts",
            "BasecampBubbleUps", "BasecampCalendars", "BasecampCampfires", "BasecampCardColumns",
            "BasecampCardSteps", "BasecampCardTables", "BasecampCards", "BasecampCheckins",
            "BasecampClientApprovals", "BasecampClientCorrespondences", "BasecampClientReplies",
            "BasecampClientVisibility", "BasecampCloudFiles", "BasecampComments", "BasecampDocuments",
            "BasecampDoors", "BasecampDrafts", "BasecampEmbeds", "BasecampEventFeed", "BasecampEvents",
            "BasecampEverything", "BasecampFolders", "BasecampForwards", "BasecampGauges",
            "BasecampGoogleDocuments", "BasecampHillCharts", "BasecampMyAssignments", "BasecampPings",
            "BasecampInternal", "BasecampLineup", "BasecampMessageBoards", "BasecampMessageTypes",
            "BasecampMessages", "BasecampMyNotes", "BasecampMyNotifications", "BasecampPeople",
            "BasecampProjects", "BasecampRecordings", "BasecampReports", "BasecampSchedules",
            "BasecampSearch", "BasecampSubscriptions", "BasecampSubtasks", "BasecampTemplates",
            "BasecampTimeline", "BasecampTimesheets", "BasecampTodolistGroups", "BasecampTodolists",
            "BasecampTodos", "BasecampTodosets", "BasecampTools", "BasecampUploads", "BasecampVaults",
            "BasecampWebhooks", "BasecampWormholes", "BasecampMentions", "BasecampRecordingSummaries",
        ]
    ),
]
// @generated basecamp-targets end

// Everything below builds from the table above.
//
// The SDK is one target per service over a shared core, because an app links
// whole Swift modules: Swift keeps every public declaration of a module it
// links, so a single Basecamp module cost every app all 58 services' code and
// models. Import the per-service products to link only what you use; the
// `Basecamp` product re-exports all of them.
let basecampSourceRoot = "Sources/Basecamp"
let basecampAllSources = Set(basecampTargets.flatMap(\.sources))

let basecampLibraryTargets: [Target] = basecampTargets.map { target in
    .target(
        name: target.name,
        dependencies: target.dependencies.map { .target(name: $0) },
        path: basecampSourceRoot,
        // The targets share one directory; each claims its own files and
        // excludes everyone else's.
        exclude: basecampAllSources.subtracting(target.sources).sorted(),
        sources: target.sources,
        swiftSettings: [.swiftLanguageMode(.v6)]
    )
}

let basecampLibraryProducts: [Product] = basecampTargets.map { .library(name: $0.name, targets: [$0.name]) } + [
    // One copy of the whole SDK, linked dynamically: for an app whose
    // extensions use the SDK too, so the app and each extension share it
    // instead of each carrying their own.
    .library(name: "BasecampDynamic", type: .dynamic, targets: ["Basecamp"]),
]

let package = Package(
    name: "Basecamp",
    platforms: [
        .iOS(.v16),
        .macOS(.v12),
    ],
    products: basecampLibraryProducts + [
        .library(name: "BasecampExecutorConformance", targets: ["BasecampExecutorConformance"]),
    ],
    targets: basecampLibraryTargets + [
        // Models a customer: depends on the `Basecamp` target and imports it
        // plainly, so only the public surface is visible (#735). Deliberately a
        // non-test target — `swift build` compiles it, which is broader cover
        // than `swift test`, and it is deliberately absent from `products` so it
        // is never built by a package that depends on this one. Its sources must
        // never use `@testable`; PublicInitCoverageTests enforces both properties.
        .target(
            name: "BasecampPublicAPIConsumer",
            dependencies: ["Basecamp"],
            path: "Sources/BasecampPublicAPIConsumer",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        // The executor conformance suite (SPEC §13): public, test-framework-free,
        // and built on the public surface only, so an app runs it against its
        // own RequestExecutor without this repository.
        .target(
            name: "BasecampExecutorConformance",
            dependencies: ["BasecampCore", "BasecampProjects"],
            path: "Sources/BasecampExecutorConformance",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        // Model a customer of one composite product each: the target depends
        // on that composite alone and its sources import only that module, so
        // the module must re-export what its API is spelled in (BasecampCore,
        // the service it extends). Like BasecampPublicAPIConsumer, non-test
        // targets `swift build` compiles and no product builds;
        // PublicInitCoverageTests holds those rules.
        .target(
            name: "BasecampMentionsConsumer",
            dependencies: ["BasecampMentions"],
            path: "Sources/BasecampMentionsConsumer",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .target(
            name: "BasecampRecordingSummariesConsumer",
            dependencies: ["BasecampRecordingSummaries"],
            path: "Sources/BasecampRecordingSummariesConsumer",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .executableTarget(
            name: "BasecampGenerator",
            path: "Sources/BasecampGenerator",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "BasecampTests",
            dependencies: basecampTargets.map { .target(name: $0.name) } + ["BasecampGenerator", "BasecampExecutorConformance"],
            path: "Tests/BasecampTests",
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)
